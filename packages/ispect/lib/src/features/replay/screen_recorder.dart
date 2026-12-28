import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:ispect/src/common/models/ispect_bug_report.dart';
import 'package:ispect/src/common/models/ispect_replay_frame.dart';
import 'package:ispect/src/common/models/ispect_report_image.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';
import 'package:ispect/src/ispect.dart';
import 'package:ispectify/ispectify.dart' show kISpectEnabled;

/// Keeps the newest masked pictures of the host screen in memory.
///
/// It never asks for a frame, so it costs nothing while the host does not draw.
final class ScreenRecorder {
  ScreenRecorder({
    required ScreenCapture capture,
    required bool Function() isHostVisible,
    required int maxBytes,
    DateTime Function()? clock,
  }) : _capture = capture,
       _isHostVisible = isHostVisible,
       _maxBytes = maxBytes,
       _clock = clock ?? DateTime.now;

  static const _pixelRatio = 0.5;
  static const _minInterval = Duration(seconds: 1);
  static const _costFactor = 100;
  static const _slowCapture = Duration(milliseconds: 32);
  static const _maxSlowCaptures = 2;

  final ScreenCapture _capture;
  final bool Function() _isHostVisible;
  final int _maxBytes;
  final DateTime Function() _clock;

  final Queue<ISpectReplayFrame> _frames = Queue();
  int _bytes = 0;
  Timer? _timer;
  Duration _interval = _minInterval;
  int _generation = 0;
  int _slowCaptures = 0;
  bool _isStarted = false;
  bool _isCapturing = false;

  /// Whether [start] was called without a later [stop].
  bool get isStarted => _isStarted;

  /// Whether the host may be pictured now.
  bool get canRecord {
    if (!_isStarted) return false;
    final state = SchedulerBinding.instance.lifecycleState;
    return (state == null || state == AppLifecycleState.resumed) &&
        _isHostVisible();
  }

  bool get _isTooSlow => _slowCaptures >= _maxSlowCaptures;

  /// Starts recording, unless this device already proved too slow for it.
  void start() {
    if (!kISpectEnabled || _isStarted) return;
    _isStarted = true;
    _schedule();
  }

  /// Stops recording and forgets every frame.
  void stop() {
    _isStarted = false;
    _generation++;
    _timer?.cancel();
    _frames.clear();
    _bytes = 0;
  }

  /// The frames taken between [from] and [to], both included.
  List<ISpectReplayFrame> framesBetween(DateTime? from, DateTime to) => [
    for (final frame in _frames)
      if ((from == null || !frame.time.isBefore(from)) &&
          !frame.time.isAfter(to))
        frame,
  ];

  void _schedule() {
    if (!_isStarted || _isCapturing || _isTooSlow) return;
    _timer?.cancel();
    _timer = Timer(_interval, () => unawaited(_captureNext()));
  }

  Future<void> _captureNext() async {
    if (!canRecord) return _schedule();
    final generation = _generation;
    DateTime? drawnAt;
    SchedulerBinding.instance.addPostFrameCallback((_) => drawnAt = _clock());
    _isCapturing = true;
    CapturedScreen? captured;
    try {
      captured = await _capture.take(
        pixelRatio: _pixelRatio,
        maxBytes: _maxBytes,
        requestFrame: false,
      );
    } on Object {
      captured = null;
    }
    _isCapturing = false;
    if (captured != null && generation == _generation) {
      _pace(captured.recordTime);
      if (canRecord) _store(captured.image, drawnAt ?? _clock());
    }
    _schedule();
  }

  void _pace(Duration cost) {
    final paced = cost * _costFactor;
    _interval = paced > _minInterval ? paced : _minInterval;
    _slowCaptures = cost > _slowCapture ? _slowCaptures + 1 : 0;
    if (!_isTooSlow) return;
    ISpect.loggerIfInitialized?.warning(
      'Screen replay stopped until the next launch: '
      'recording a frame takes too long on this device',
    );
  }

  void _store(ISpectReportImage image, DateTime time) {
    if (_frames.isNotEmpty && listEquals(_frames.last.image.png, image.png)) {
      return;
    }
    _frames.add(ISpectReplayFrame(time: time, image: image));
    _bytes += image.png.length;
    while (_frames.length > ISpectBugReport.maxFrames || _bytes > _maxBytes) {
      _bytes -= _frames.removeFirst().image.png.length;
    }
  }
}
