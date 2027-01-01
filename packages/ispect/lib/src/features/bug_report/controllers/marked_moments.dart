import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/utils/resource_limits.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';

/// A moment that was marked for the next bug report.
@immutable
final class MarkedMoment {
  const MarkedMoment({
    required this.logId,
    required this.time,
    required this.label,
    this.frame,
  });

  final String logId;
  final DateTime time;

  /// The note, or the screen that was open. Empty when neither is known.
  final String label;

  /// The masked picture of the screen, once it is taken.
  final ISpectReplayFrame? frame;
}

/// Keeps the newest moments until a report carries them.
final class MarkedMoments extends ChangeNotifier {
  MarkedMoments({ScreenCapture? capture}) : _capture = capture;

  static const maxMoments = 10;
  static const _pixelRatio = 1.0;
  static const _pictureBudgetShare = 80;

  final ScreenCapture? _capture;
  final _removedIds = <String>{};
  List<MarkedMoment> _moments = const [];
  bool _isDisposed = false;

  /// The moments, oldest first.
  List<MarkedMoment> get moments => _moments;

  /// Whether the entry with [logId] was a moment that is gone by now.
  bool isRemoved(String logId) => _removedIds.contains(logId);

  /// Logs the moment and takes a masked picture of the screen. Returns false
  /// when nothing was logged.
  bool mark({String? note}) {
    final logger = ISpect.loggerIfInitialized;
    if (!kISpectEnabled || logger == null) return false;
    final screen = logger.history.reversed
        .map(routeEntryOf)
        .nonNulls
        .firstOrNull
        ?.to;
    final entry = logger.mark(note: note, screen: screen);
    if (entry == null) return false;
    final text = note?.trim() ?? '';
    final moment = MarkedMoment(
      logId: entry.id,
      time: entry.time,
      label: text.isEmpty ? screen ?? '' : text,
    );
    final excess = _moments.length + 1 - maxMoments;
    _moments = List.unmodifiable([
      ..._moments.skip(excess > 0 ? excess : 0),
      moment,
    ]);
    notifyListeners();
    unawaited(_takePicture(moment));
    return true;
  }

  void remove(Iterable<String> logIds) {
    final ids = logIds.toSet();
    final kept = [
      for (final moment in _moments)
        if (!ids.contains(moment.logId)) moment,
    ];
    if (kept.length == _moments.length) return;
    _removedIds.addAll(
      _moments.map((moment) => moment.logId).where(ids.contains),
    );
    _moments = List.unmodifiable(kept);
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  Future<void> _takePicture(MarkedMoment moment) async {
    CapturedScreen? captured;
    try {
      captured = await _capture?.take(
        pixelRatio: _pixelRatio,
        maxBytes:
            ISpectResourceLimits.current.maxExportDocumentBytes ~/
            _pictureBudgetShare,
      );
    } on Object {
      captured = null;
    }
    final index = _moments.indexOf(moment);
    if (_isDisposed || captured == null || index < 0) return;
    _moments = List.unmodifiable(
      [..._moments]
        ..[index] = MarkedMoment(
          logId: moment.logId,
          time: moment.time,
          label: moment.label,
          frame: ISpectReplayFrame(time: moment.time, image: captured.image),
        ),
    );
    notifyListeners();
  }
}
