import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/tools/controllers/active_changes.dart';

enum ControlFailure { read, write, run }

/// What ISpect knows about one control of the app.
final class ControlState {
  Object? _value;
  Object? _baseline;
  Object? _written;
  Future<void>? _pending;
  ControlFailure? _failure;

  /// What the app returned last. Null before the first successful read.
  Object? get value => _value;

  bool get isBusy => _pending != null;

  ControlFailure? get failure => _failure;

  bool get _isChanged =>
      _written != null && _value == _written && _written != _baseline;
}

/// The controls of the app, and what ISpect changed through them.
final class ControlsController extends ChangeNotifier
    implements ActiveChangesSource {
  final Map<String, ControlState> _states = {};
  final Set<String> _duplicates = {};
  List<ISpectControl> _controls = const [];
  int _screens = 0;
  bool _disposed = false;

  List<ISpectControl> get controls => _controls;

  set controls(List<ISpectControl> value) {
    if (!kISpectEnabled) return;
    final unique = <String, ISpectControl>{};
    for (final control in value) {
      if (unique.containsKey(control.id)) {
        _warnDuplicate(control.id);
      } else {
        unique[control.id] = control;
      }
    }
    final next = List<ISpectControl>.unmodifiable(unique.values);
    if (listEquals(next, _controls)) return;
    _controls = next;
    if (_screens > 0) {
      for (final control in next) {
        final state = stateOf(control.id);
        if (state.value == null && !state.isBusy) _read(control, state);
      }
    }
    _notify();
  }

  ControlState stateOf(String id) => _states.putIfAbsent(id, ControlState.new);

  /// Reads every value while a screen shows them.
  void open() {
    _screens++;
    refresh();
  }

  void close() => _screens--;

  void refresh() {
    if (!kISpectEnabled) return;
    for (final control in _controls) {
      final state = stateOf(control.id);
      if (!state.isBusy) _read(control, state);
    }
    _notify();
  }

  Future<void> write(String id, Object value) async {
    final control = _controlOf(id);
    if (!kISpectEnabled || control == null) return;
    final state = stateOf(id);
    if (state.isBusy) return;
    await _busy(state, () async {
      if (!_read(control, state)) return;
      final before = state._value!;
      if (before == value) return;
      state._baseline ??= before;
      await _apply(control, state, from: before, to: value);
    });
  }

  Future<void> run(String id) async {
    final control = _controlOf(id);
    if (!kISpectEnabled || control is! ISpectActionControl) return;
    final state = stateOf(id);
    if (state.isBusy) return;
    await _busy(state, () async {
      state._failure = null;
      try {
        await control.run();
      } on Object catch (error, stackTrace) {
        _fail(state, ControlFailure.run, id, error, stackTrace);
        return;
      }
      _log('ISpect ran ${control.label}');
    });
  }

  /// The text of [value] as the tester sees it.
  String valueText(ISpectControl control, Object value) {
    try {
      return switch (control) {
        ISpectChoiceControl() => control.labelOf(value),
        ISpectToggleControl() => value == true ? 'on' : 'off',
        ISpectNumberControl() || ISpectActionControl() => '$value',
      };
    } on Object catch (error, stackTrace) {
      _report('name a value of', control.id, error, stackTrace);
      return defaultPlaceholder;
    }
  }

  @override
  List<ActiveChange> get activeChanges => [
    for (final control in _controls)
      if (_states[control.id] case final state? when state._isChanged)
        _change(control, state._value!),
  ];

  @override
  Future<bool> resetChanges() async {
    if (!kISpectEnabled) return true;
    final results = await Future.wait([
      for (final control in _controls) _reset(control.id),
    ]);
    return !results.contains(false);
  }

  Future<bool> _reset(String id) async {
    final state = _states[id];
    if (state == null) return true;
    while (state._pending != null) {
      await state._pending;
    }
    final control = _controlOf(id);
    final written = state._written;
    final baseline = state._baseline;
    if (control == null || written == null || written == baseline) return true;
    var reset = true;
    await _busy(state, () async {
      if (!_read(control, state)) {
        reset = false;
        return;
      }
      if (state._value != written) return;
      await _apply(control, state, from: written, to: baseline!);
      reset = state._failure == null && state._value == baseline;
    });
    return reset;
  }

  Future<void> _busy(ControlState state, Future<void> Function() body) async {
    final done = Completer<void>();
    state._pending = done.future;
    _notify();
    try {
      await body();
    } finally {
      state._pending = null;
      done.complete();
      _notify();
    }
  }

  Future<void> _apply(
    ISpectControl control,
    ControlState state, {
    required Object from,
    required Object to,
  }) async {
    state._failure = null;
    try {
      switch (control) {
        case ISpectToggleControl():
          await control.write(to as bool);
        case ISpectChoiceControl():
          await control.writeChoice(to);
        case ISpectNumberControl():
          await control.write(to as num);
        case ISpectActionControl():
          return;
      }
    } on Object catch (error, stackTrace) {
      _read(control, state);
      _fail(state, ControlFailure.write, control.id, error, stackTrace);
      return;
    }
    final actual = _read(control, state) ? state._value! : to;
    state._value = actual;
    if (actual == from) return;
    state._written = actual;
    _log(
      'ISpect changed ${control.label}: '
      '${_masked(control, from)} → ${_masked(control, actual)}',
    );
  }

  bool _read(ISpectControl control, ControlState state) {
    try {
      final value = switch (control) {
        ISpectToggleControl() => control.read(),
        ISpectChoiceControl() => control.read(),
        ISpectNumberControl() => control.read(),
        ISpectActionControl() => null,
      };
      state._value = value;
      if (state._failure == ControlFailure.read) state._failure = null;
      return true;
    } on Object catch (error, stackTrace) {
      _fail(state, ControlFailure.read, control.id, error, stackTrace);
      return false;
    }
  }

  ActiveChange _change(ISpectControl control, Object value) {
    final masked = _masked(control, value);
    final unit = control is ISpectNumberControl ? control.unit : null;
    final text = unit == null ? masked : '$masked $unit';
    return ActiveChange(
      id: 'control:${control.id}',
      summary: '${_redacted(control.label)}: $text',
      label: (l10n) {
        final shown = control is ISpectToggleControl && value is bool
            ? _masked(
                control,
                value,
                text: value ? l10n.displayOn : l10n.displayOff,
              )
            : text;
        return '${control.label}: $shown';
      },
    );
  }

  String _masked(ISpectControl control, Object value, {String? text}) {
    final shown = text ?? valueText(control, value);
    try {
      final masked = ISpectRedaction.resolveService().redact(
        shown,
        keyName: control.id,
      );
      return masked is String ? masked : defaultPlaceholder;
    } on Object {
      return defaultPlaceholder;
    }
  }

  String _redacted(String text) {
    if (!ISpectRedaction.enabled) return text;
    try {
      final redacted = ISpectRedaction.resolveService().redactForExport(text);
      return redacted is String ? redacted : defaultPlaceholder;
    } on Object {
      return defaultPlaceholder;
    }
  }

  void _fail(
    ControlState state,
    ControlFailure failure,
    String id,
    Object error,
    StackTrace stackTrace,
  ) {
    state._failure = failure;
    _report(failure.name, id, error, stackTrace);
  }

  void _report(String action, String id, Object error, StackTrace stackTrace) {
    ISpect.loggerIfInitialized?.handle(
      exception: StateError(
        'ISpect could not $action the control "$id" (${error.runtimeType})',
      ),
      stackTrace: stackTrace,
    );
  }

  void _log(String message) => ISpect.loggerIfInitialized?.appChange(
    message,
    source: AppChangeSource.control,
  );

  ISpectControl? _controlOf(String id) {
    for (final control in _controls) {
      if (control.id == id) return control;
    }
    return null;
  }

  void _warnDuplicate(String id) {
    assert(() {
      if (_duplicates.add(id)) {
        debugPrint(
          '[ISpect] ⚠️ Two controls have the id "$id"; the first one is used.',
        );
      }
      return true;
    }());
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
