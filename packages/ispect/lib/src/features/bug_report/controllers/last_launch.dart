import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/bug_report/services/report_error_code.dart';

/// The logs that are still stored of a launch.
typedef BugReportLaunchLogs =
    Future<List<ISpectLogData>> Function(LaunchEnd end);

/// What a report about an earlier launch is written from. `lastLogAt` is null
/// when its logs were not stored any more.
typedef LaunchSource = ({
  List<ISpectLogData> logs,
  DateTime until,
  SessionStep? about,
  String? errorCode,
  DateTime? lastLogAt,
});

/// Finds out how the launch before this one crashed or hung, and loads its
/// logs when the draft is made about it.
final class LastLaunch {
  LastLaunch({required VoidCallback onChanged, BugReportLaunchLogs? launchLogs})
    : _onChanged = onChanged,
      _launchLogs = launchLogs ?? _storedLogsOf;

  final VoidCallback _onChanged;
  final BugReportLaunchLogs _launchLogs;

  LaunchEndSource? _ends;
  LaunchEnd? _crash;
  LaunchSource? _source;
  bool _isSeen = false;
  bool _isLoading = false;
  int _load = 0;

  /// How the launch crashed or hung, until it is reported.
  LaunchEnd? get crash => _crash;

  /// Whether [markSeen] was not called yet since [crash] is known.
  bool get hasNewCrash => _crash != null && !_isSeen;

  /// What the draft is written from when it is about that launch.
  LaunchSource? get source => _source;
  bool get isLoading => _isLoading;

  /// Asks [ends] once how the last launch ended.
  Future<void> check(LaunchEndSource? ends) async {
    if (identical(ends, _ends)) return;
    _ends = ends;
    LaunchEnd? end;
    try {
      end = await ends?.lastLaunch();
    } on Object catch (error, stackTrace) {
      ISpect.loggerIfInitialized?.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'Failed to load how the last launch ended',
      );
    }
    if (!identical(ends, _ends) || _source != null) return;
    _crash = switch (end?.kind) {
      LaunchEndKind.notResponding ||
      LaunchEndKind.watchdog ||
      LaunchEndKind.crash ||
      LaunchEndKind.nativeCrash => end,
      LaunchEndKind.lowMemory || LaunchEndKind.killed || null => null,
    };
    _onChanged();
  }

  /// Loads [source] for a draft about this launch. Returns null when there is
  /// nothing to load or [cancelLoad] was called meanwhile.
  Future<LaunchSource?> load() async {
    final end = _crash;
    if (_isLoading || end == null) return null;
    _isLoading = true;
    final load = ++_load;
    _onChanged();
    var logs = const <ISpectLogData>[];
    try {
      logs = await _launchLogs(end);
    } on Object catch (error, stackTrace) {
      ISpect.loggerIfInitialized?.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'Failed to load the logs of the last launch',
      );
    }
    if (load != _load) return null;
    _isLoading = false;
    return _source = _sourceOf(end, logs);
  }

  void cancelLoad() {
    _load++;
    _isLoading = false;
  }

  void markSeen() => _isSeen = true;

  /// Takes the draft back to the running launch.
  void leave() => _source = null;

  /// Forgets [crash] when the draft that was sent is about it.
  void finish() {
    if (_source != null) _crash = null;
    _source = null;
  }

  static LaunchSource _sourceOf(LaunchEnd end, List<ISpectLogData> logs) {
    final crash = ISpectLogData(
      end.summary,
      key: ISpectLogType.launchEnd.key,
      time: end.endedAt,
      logLevel: ISpectLogType.launchEnd.level,
    );
    final last = logs.lastOrNull?.time;
    return (
      logs: insertLogByTime(logs, crash),
      until: last != null && last.isAfter(end.endedAt) ? last : end.endedAt,
      about: SessionSteps.of([crash]).firstOrNull,
      errorCode: reportErrorCode(crash),
      lastLogAt: last,
    );
  }

  static Future<List<ISpectLogData>> _storedLogsOf(LaunchEnd end) async =>
      await ISpect.loggerIfInitialized?.fileLogHistory?.logsOfLaunch(end) ??
      const [];
}

/// A copy of [logs], oldest first, with [log] in its place.
List<ISpectLogData> insertLogByTime(
  List<ISpectLogData> logs,
  ISpectLogData log,
) {
  final later = logs.indexWhere((other) => other.time.isAfter(log.time));
  return [...logs]..insert(later < 0 ? logs.length : later, log);
}
