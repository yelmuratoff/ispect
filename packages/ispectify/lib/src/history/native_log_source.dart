/// Captures what native code of the app writes to its log.
abstract interface class NativeLogSource {
  /// Whether capture is on.
  bool get isCapturingLogs;

  /// Emits when capture turns on or off, also when it ends by itself.
  Stream<bool> get logCaptureChanges;

  /// Turns capture on or off.
  Future<void> setLogCapture({required bool enabled});

  /// Whether [readSystemLog] is available.
  bool get canReadSystemLog;

  /// Logs the new entries of the system log and returns how many there were.
  Future<int> readSystemLog();
}
