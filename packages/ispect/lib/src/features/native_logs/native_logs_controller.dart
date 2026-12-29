import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';

/// Controls a [NativeLogSource] for the Tools screen.
class NativeLogsController extends ChangeNotifier {
  NativeLogsController(this.source) {
    if (!kISpectEnabled) return;
    _changes = source.logCaptureChanges.listen(_onCaptureChanged);
  }

  final NativeLogSource source;

  StreamSubscription<bool>? _changes;
  bool _hasCaptureFailed = false;
  bool _isReading = false;
  bool _hasReadFailed = false;
  int? _readCount;
  bool _isDisposed = false;

  bool get isCapturing => kISpectEnabled && source.isCapturingLogs;

  bool get canReadSystemLog => kISpectEnabled && source.canReadSystemLog;

  /// Whether capture could not be turned on.
  bool get hasCaptureFailed => _hasCaptureFailed;

  bool get isReading => _isReading;

  bool get hasReadFailed => _hasReadFailed;

  /// How many entries the last read added.
  int? get readCount => _readCount;

  Future<void> setCapture({required bool enabled}) async {
    if (!kISpectEnabled) return;
    _hasCaptureFailed = false;
    _notify();
    try {
      await source.setLogCapture(enabled: enabled);
    } on Object catch (error, stackTrace) {
      _report('switch native logs', error, stackTrace);
      _hasCaptureFailed = enabled;
    }
    _notify();
  }

  Future<void> readSystemLog() async {
    if (!kISpectEnabled || _isReading) return;
    _isReading = true;
    _hasReadFailed = false;
    _readCount = null;
    _notify();
    try {
      _readCount = await source.readSystemLog();
    } on Object catch (error, stackTrace) {
      _report('read the system log', error, stackTrace);
      _hasReadFailed = true;
    }
    _isReading = false;
    _notify();
  }

  void _onCaptureChanged(bool isCapturing) {
    if (isCapturing) _hasCaptureFailed = false;
    _notify();
  }

  void _report(String action, Object error, StackTrace stackTrace) {
    ISpect.loggerIfInitialized?.handle(
      exception: StateError('ISpect could not $action (${error.runtimeType})'),
      stackTrace: stackTrace,
    );
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(_changes?.cancel());
    super.dispose();
  }
}
