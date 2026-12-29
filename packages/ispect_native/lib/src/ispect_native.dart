import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ispect_native/src/exit_records.dart';
import 'package:ispect_native/src/launch_journal.dart';
import 'package:ispectify/ispectify.dart';

const _channel = MethodChannel('ispect_native');

/// Records each launch and reports how earlier launches ended.
///
/// Does nothing without `ISPECT_ENABLED`, on web and on platforms without the
/// plugin.
final class ISpectNative implements LaunchEndSource {
  ISpectNative({this.useMetricKit = true}) : _clock = DateTime.now;

  @visibleForTesting
  ISpectNative.testing({
    required DateTime Function() clock,
    this.useMetricKit = true,
  }) : _clock = clock;

  /// Whether iOS reports may be read through MetricKit. Android ignores it.
  final bool useMetricKit;

  final DateTime Function() _clock;

  Future<void>? _started;
  ISpectLogger? _logger;
  LaunchJournal? _journal;
  JournalLaunch? _current;

  /// Records this launch and logs the new bad ends to [logger].
  ///
  /// Call it once, after the Flutter binding is initialized, and do not await
  /// it before `runApp`. A second call does nothing. Errors go to
  /// [ISpectLogger.handle].
  Future<void> start(ISpectLogger logger) {
    if (!kISpectEnabled ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return Future<void>.value();
    }
    return _started ??= _open(_logger = logger);
  }

  @override
  Future<List<LaunchEnd>> load() async {
    if (!kISpectEnabled) return const [];
    await _started;
    return _journal?.ends ?? const [];
  }

  @override
  Future<LaunchEnd?> lastLaunch() async {
    if (!kISpectEnabled) return null;
    await _started;
    final current = _current;
    return current == null ? null : _journal?.endOfLaunchBefore(current);
  }

  @override
  Future<void> clear() async {
    if (!kISpectEnabled) return;
    await _started;
    try {
      await _journal?.clear();
    } catch (error, stackTrace) {
      if (_logger case final logger?) _report(logger, error, stackTrace);
    }
  }

  Future<void> _open(ISpectLogger logger) async {
    final startedAt = _clock();
    var reported = false;
    void report(Object error, StackTrace stackTrace) {
      if (reported) return;
      reported = true;
      _report(logger, error, stackTrace);
    }

    try {
      final launchId = switch (logger.fileLogHistory) {
        final LaunchIdentified history => history.launchId,
        _ => null,
      };
      final response = await _channel.invokeMapMethod<String, Object?>('open');
      if (response case {
        'directory': final String directory,
        'pid': final int pid,
        'lowMemoryReported': final bool lowMemoryReported,
        'exits': final List<Object?> exits,
      }) {
        final journal = LaunchJournal(directory);
        try {
          await journal.read();
        } catch (error, stackTrace) {
          report(error, stackTrace);
        }
        final current = JournalLaunch(
          id: launchId,
          pid: pid,
          startedAt: startedAt,
        );
        final found = journal.record(
          current,
          androidExits(exits, lowMemoryReported: lowMemoryReported),
        );
        _journal = journal;
        _current = current;
        try {
          await journal.save();
        } catch (error, stackTrace) {
          report(error, stackTrace);
        }
        found.forEach(logger.launchEnd);
      } else {
        throw const FormatException('Invalid ispect_native response');
      }
    } catch (error, stackTrace) {
      report(error, stackTrace);
    }
  }

  void _report(ISpectLogger logger, Object error, StackTrace stackTrace) {
    logger.handle(
      exception: error,
      stackTrace: stackTrace,
      message: 'ispect_native could not read or store how launches ended',
    );
  }
}
