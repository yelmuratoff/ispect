import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/observers/transition.dart';
import 'package:ispect/src/common/utils/debug_report.dart';
import 'package:ispect/src/features/steps/recorder/tap_target_resolver.dart';
import 'package:material_ui/material_ui.dart';

/// Records the taps and long presses of the host app around [child].
///
/// It stays mounted whatever [enabled] says, so switching it never remounts
/// [child], and it only watches: no gesture is claimed or delayed.
class UserActionRecorder extends StatefulWidget {
  const UserActionRecorder({
    required this.enabled,
    required this.child,
    super.key,
  });

  final bool enabled;
  final Widget child;

  @override
  State<UserActionRecorder> createState() => _UserActionRecorderState();
}

enum _Source { pointer, semantics }

final class _Press {
  _Press({required this.origin, required this.route, required this.target})
    : startedAt = DateTime.now() {
    _longTimer = Timer(kLongPressTimeout, () => isLong = true);
    _deadlineTimer = Timer(
      kLongPressTimeout - _deadlineLead,
      () => mayHaveFired = true,
    );
  }

  /// The host's long-press timer starts before this one and can cancel the
  /// pointer first, so a cancelled press has to count as long a little earlier.
  static const _deadlineLead = Duration(milliseconds: 20);

  final Offset origin;
  final DateTime startedAt;
  late final Timer _longTimer;
  late final Timer _deadlineTimer;
  bool isLong = false;
  bool mayHaveFired = false;

  /// Read on pointer down: the host may move on while the finger is still down.
  final TapTarget? target;
  final String? route;

  bool hasLeftSlop(PointerEvent event) =>
      (event.position - origin).distance > computeHitSlop(event.kind, null);

  void dispose() {
    _longTimer.cancel();
    _deadlineTimer.cancel();
  }
}

class _UserActionRecorderState extends State<UserActionRecorder> {
  static const _hostTag = SemanticsTag('ispect-host');
  static const _echoWindow = Duration(milliseconds: 500);
  static const _resolver = TapTargetResolver();
  static bool _hasReportedFailure = false;

  final Map<int, _Press> _presses = {};
  ({_Source source, String signature, DateTime at})? _lastRecord;
  bool _isListening = false;

  bool get _isActive => kISpectEnabled && widget.enabled;

  bool get _canRecord =>
      _isActive && (ISpect.loggerIfInitialized?.isEnabled ?? false);

  @override
  void initState() {
    super.initState();
    _syncListening();
  }

  @override
  void didUpdateWidget(covariant UserActionRecorder oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncListening();
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }

  void _syncListening() {
    if (!_isActive) return _stopListening();
    if (_isListening) return;
    _guard(() {
      SemanticsBinding.instance.addSemanticsActionListener(_onSemanticsAction);
      _isListening = true;
    });
  }

  void _stopListening() {
    for (final press in _presses.values) {
      press.dispose();
    }
    _presses.clear();
    if (!_isListening) return;
    SemanticsBinding.instance.removeSemanticsActionListener(_onSemanticsAction);
    _isListening = false;
  }

  @override
  Widget build(BuildContext context) {
    if (!kISpectEnabled) return widget.child;

    final isActive = widget.enabled;
    return Listener(
      onPointerDown: isActive ? _onPointerDown : null,
      onPointerMove: isActive ? _onPointerMove : null,
      onPointerUp: isActive ? _onPointerUp : null,
      onPointerCancel: isActive ? _onPointerCancel : null,
      child: Semantics(tagForChildren: _hostTag, child: widget.child),
    );
  }

  void _onPointerDown(PointerDownEvent event) => _guard(() {
    _presses.remove(event.pointer)?.dispose();
    if (event.buttons != kPrimaryButton || !_canRecord) return;
    final hit = _resolver.hitTest(context, event.position);
    if (hit == null) return;
    _presses[event.pointer] = _Press(
      origin: event.position,
      route: _currentRoute(),
      target: _resolver.describe(context, hit),
    );
  });

  void _onPointerMove(PointerMoveEvent event) => _guard(() {
    final press = _presses[event.pointer];
    if (press == null || !press.hasLeftSlop(event)) return;
    _presses.remove(event.pointer)?.dispose();
  });

  /// A navigation cancels the pointers that are down, so a long press that opens
  /// a page or a dialog ends here instead of on pointer up.
  void _onPointerCancel(PointerCancelEvent event) => _guard(() {
    final press = _presses.remove(event.pointer);
    if (press == null) return;
    press.dispose();
    if (press.mayHaveFired) _recordPress(press, gesture: 'long-press');
  });

  void _onPointerUp(PointerUpEvent event) => _guard(() {
    final press = _presses.remove(event.pointer);
    if (press == null) return;
    press.dispose();
    if (press.hasLeftSlop(event)) return;
    _recordPress(press, gesture: press.isLong ? 'long-press' : 'tap');
  });

  void _recordPress(_Press press, {required String gesture}) {
    if (!_canRecord) return;
    _record(
      press.target,
      route: press.route,
      source: _Source.pointer,
      gesture: gesture,
      time: press.startedAt,
    );
  }

  void _onSemanticsAction(SemanticsActionEvent event) => _guard(() {
    final String gesture;
    if (event.type == SemanticsAction.tap) {
      gesture = 'tap';
    } else if (event.type == SemanticsAction.longPress) {
      gesture = 'long-press';
    } else {
      return;
    }
    if (!mounted || !_canRecord) return;
    if (View.of(context).viewId != event.viewId) return;
    final owner = context.findRenderObject()?.owner?.semanticsOwner;
    if (!_isFromHost(owner?.getSemanticsNode(event.nodeId))) return;
    final rect = SemanticsBinding.instance
        .getRectOfSemanticsNodeInViewCoordinates(event.viewId, event.nodeId);
    if (rect == null) return;
    _record(
      _resolver.resolve(context, rect.center),
      route: _currentRoute(),
      source: _Source.semantics,
      gesture: gesture,
      time: DateTime.now(),
    );
  });

  bool _isFromHost(SemanticsNode? node) {
    for (var current = node; current != null; current = current.parent) {
      if (current.isTagged(_hostTag)) return true;
    }
    return false;
  }

  void _record(
    TapTarget? target, {
    required String? route,
    required _Source source,
    required String gesture,
    required DateTime time,
  }) {
    if (target == null) return;
    final signature = '$gesture ${target.widget} ${target.elementId}';
    if (_isEcho(source, signature)) return;
    ISpect.loggerIfInitialized?.userAction(
      widget: target.widget,
      elementId: target.elementId,
      route: route,
      gesture: gesture,
      enabled: target.enabled,
      time: time,
    );
  }

  /// Whether the other path has already recorded this same activation.
  bool _isEcho(_Source source, String signature) {
    final now = DateTime.now();
    final last = _lastRecord;
    if (last != null &&
        last.source != source &&
        last.signature == signature &&
        now.difference(last.at) < _echoWindow) {
      _lastRecord = null;
      return true;
    }
    _lastRecord = (source: source, signature: signature, at: now);
    return false;
  }

  String? _currentRoute() {
    final transitions = ISpectNavigatorObserver.current?.transitions;
    for (final transition in transitions?.reversed ?? <RouteTransition>[]) {
      switch (transition.type) {
        case TransitionType.push ||
            TransitionType.pop ||
            TransitionType.replace:
          return transition.to?.name;
        case TransitionType.remove ||
            TransitionType.startUserGesture ||
            TransitionType.stopUserGesture:
          continue;
      }
    }
    return null;
  }

  void _guard(VoidCallback action) {
    try {
      action();
    } on Object catch (error) {
      if (_hasReportedFailure) return;
      _hasReportedFailure = true;
      debugReportFailure('ISpect user action recorder', error.runtimeType);
    }
  }
}
