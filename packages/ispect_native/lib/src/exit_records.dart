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

/// One process exit the platform knows about. A `null` [kind] is an ordinary
/// exit.
final class ExitRecord {
  const ExitRecord({
    required this.pid,
    required this.timestamp,
    this.kind,
    this.detail,
  });

  final int pid;
  final int timestamp;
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
            LaunchEndKind.nativeCrash => _signalDetail(status),
            LaunchEndKind.notResponding => _anrDetail(description),
            _ => null,
          },
        ),
      );
    }
  }
  return records..sort((a, b) => a.timestamp.compareTo(b.timestamp));
}

String _signalDetail(int signal) => switch (_signalNames[signal]) {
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
