import 'dart:convert';

import 'package:ispectify/ispectify.dart';

const _maxForegroundImportance = 200;
const _anrPrefix = 'user request after error: ';
const _anrPhrases = [
  'Input dispatching timed out',
  'Broadcast of Intent',
  'executing service',
  'ContentProvider not responding',
  'Context.startForegroundService() did not then call Service.startForeground()',
];
const _signalNames = {
  4: 'SIGILL',
  5: 'SIGTRAP',
  6: 'SIGABRT',
  7: 'SIGBUS',
  8: 'SIGFPE',
  11: 'SIGSEGV',
};

const _appleEpoch = 978307200000;
const _appleSignalNames = {
  4: 'SIGILL',
  5: 'SIGTRAP',
  6: 'SIGABRT',
  8: 'SIGFPE',
  10: 'SIGBUS',
  11: 'SIGSEGV',
};
const _watchdogCode = '0x8badf00d';
final _watchdogWord = RegExp('explanation:([A-Za-z0-9-]{1,40}) watchdog');

/// One process exit the platform knows about. A `null` [kind] is an ordinary
/// exit.
final class ExitRecord {
  const ExitRecord({
    required this.pid,
    required this.timestamp,
    this.precision = 0,
    this.kind,
    this.detail,
  });

  final int? pid;
  final int timestamp;

  /// How many milliseconds later than [timestamp] the exit may have happened.
  final int precision;
  final LaunchEndKind? kind;
  final String? detail;
}

/// Reads the Android `ApplicationExitInfo` records, oldest first.
List<ExitRecord> androidExits(
  List<Object?> exits, {
  required bool lowMemoryReported,
}) {
  final records = <ExitRecord>[];
  for (final exit in exits) {
    if (exit case {
      'reason': final int reason,
      'status': final int status,
      'timestamp': final int timestamp,
      'pid': final int pid,
      'importance': final int importance,
      'description': final Object? description,
    }) {
      final foreground = importance <= _maxForegroundImportance;
      final kind = switch (reason) {
        6 => LaunchEndKind.notResponding,
        5 => LaunchEndKind.nativeCrash,
        4 => LaunchEndKind.crash,
        3 when foreground => LaunchEndKind.lowMemory,
        2 when status == 9 && foreground && !lowMemoryReported =>
          LaunchEndKind.killed,
        _ => null,
      };
      records.add(
        ExitRecord(
          pid: pid,
          timestamp: timestamp,
          kind: kind,
          detail: switch (kind) {
            LaunchEndKind.nativeCrash => _signalDetail(status, _signalNames),
            LaunchEndKind.notResponding => _anrDetail(description),
            _ => null,
          },
        ),
      );
    }
  }
  return records..sort((a, b) => a.timestamp.compareTo(b.timestamp));
}

/// Reads the bad ends of one MetricKit diagnostic report. Throws a
/// [FormatException] without the report text when it is not JSON.
List<ExitRecord> iosReport(String json) {
  final Object? report;
  try {
    report = jsonDecode(json);
  } on FormatException {
    throw const FormatException('A MetricKit report is not valid JSON');
  }
  if (report is! Map<Object?, Object?>) return const [];
  return switch (report) {
    {'timeRange': {'end': final num end}} => _metricReport(
      report,
      _appleEpoch + (end * 1000).round(),
    ),
    {
      'timeStampEnd': final String end,
      'crashDiagnostics': final List<Object?> crashes,
    } =>
      _payload(end, crashes),
    _ => const [],
  };
}

List<ExitRecord> _metricReport(Map<Object?, Object?> report, int timestamp) {
  final pid = switch (report) {
    {'environment': {'pid': final int pid}} => pid,
    _ => null,
  };
  return [
    if (report.containsKey('memoryExceptionDiagnostic'))
      ExitRecord(pid: pid, timestamp: timestamp, kind: LaunchEndKind.lowMemory),
    if (report['crashDiagnostic'] case final Map<Object?, Object?> crash)
      _appleCrash(crash, pid: pid, timestamp: timestamp),
  ];
}

List<ExitRecord> _payload(String end, List<Object?> crashes) {
  final time = DateTime.tryParse(end);
  if (time == null) return const [];
  return [
    for (final crash in crashes)
      if (crash case {
        'diagnosticMetaData': final Map<Object?, Object?> metadata,
      })
        _appleCrash(
          metadata,
          pid: switch (metadata['pid']) {
            final int pid => pid,
            _ => null,
          },
          timestamp: time.millisecondsSinceEpoch,
          precision: 999,
        ),
  ];
}

ExitRecord _appleCrash(
  Map<Object?, Object?> crash, {
  required int? pid,
  required int timestamp,
  int precision = 0,
}) {
  final reason = switch (crash['terminationReason']) {
    final String reason => reason,
    _ => '',
  };
  final watchdog =
      crash['terminationCategory'] == 'watchdog' ||
      reason.toLowerCase().contains(_watchdogCode);
  return ExitRecord(
    pid: pid,
    timestamp: timestamp,
    precision: precision,
    kind: watchdog ? LaunchEndKind.watchdog : LaunchEndKind.nativeCrash,
    detail: watchdog
        ? _watchdogWord.firstMatch(reason)?.group(1)
        : switch (crash['signal']) {
            final int signal => _signalDetail(signal, _appleSignalNames),
            _ => null,
          },
  );
}

String _signalDetail(int signal, Map<int, String> names) =>
    switch (names[signal]) {
      final name? => 'signal $signal ($name)',
      null => 'signal $signal',
    };

String? _anrDetail(Object? description) {
  if (description is! String) return null;
  final text = description.startsWith(_anrPrefix)
      ? description.substring(_anrPrefix.length)
      : description;
  for (final phrase in _anrPhrases) {
    if (text.startsWith(phrase)) return phrase;
  }
  return null;
}
