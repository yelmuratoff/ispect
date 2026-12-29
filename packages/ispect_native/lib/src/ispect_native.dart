import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ispect_native/src/exit_records.dart';
import 'package:ispect_native/src/launch_journal.dart';
import 'package:ispect_native/src/native_logs.dart';
import 'package:ispect_native/src/native_requests.dart';
import 'package:ispect_native/src/request_settings.dart';
import 'package:ispectify/ispectify.dart';

const _channel = MethodChannel('ispect_native');
const _maxReportLength = 1024 * 1024;

/// Records each launch, reports how earlier launches ended, logs the requests
/// of native clients and captures the native log when asked to.
///
/// Does nothing without `ISPECT_ENABLED`, on web and on platforms without the
/// plugin.
final class ISpectNative implements LaunchEndSource, NativeLogSource {
  ISpectNative({
    this.useMetricKit = true,
    this.requests = const ISpectNativeRequestSettings(),
  }) : _clock = DateTime.now;

  @visibleForTesting
  ISpectNative.testing({
    required DateTime Function() clock,
    this.useMetricKit = true,
    this.requests = const ISpectNativeRequestSettings(),
  }) : _clock = clock;

  /// Whether iOS reports may be read through MetricKit. Android ignores it.
  final bool useMetricKit;

  /// How the requests of hooked native clients are logged.
  final ISpectNativeRequestSettings requests;

  final DateTime Function() _clock;
  final _logs = NativeLogs();

  Future<void>? _started;
  ISpectLogger? _logger;
  LaunchJournal? _journal;
  JournalLaunch? _current;

  /// Records this launch and logs the new bad ends to [logger], then the
  /// requests of hooked native clients as they arrive.
  ///
  /// Call it once, after the Flutter binding is initialized, and do not await
  /// it before `runApp`. A second call does nothing. Errors go to
  /// [ISpectLogger.handle]. iOS delivers its reports later, and they are logged
  /// as they arrive. It turns off a log capture left on before a hot restart.
  Future<void> start(ISpectLogger logger) {
    if (!_isSupported) return Future<void>.value();
    return _started ??= _begin(_logger = logger, defaultTargetPlatform);
  }

  @override
  bool get isCapturingLogs => _logs.isCapturing;

  @override
  Stream<bool> get logCaptureChanges => _logs.changes;

  /// Turns capture of the native log of this process on or off.
  ///
  /// Throws a [StateError] before [start], and a [PlatformException] or
  /// [MissingPluginException] when the platform cannot switch it.
  @override
  Future<void> setLogCapture({required bool enabled}) async {
    if (!_isSupported) return;
    _requireStarted();
    await _logs.setCapture(enabled: enabled);
  }

  @override
  bool get canReadSystemLog =>
      _isSupported && defaultTargetPlatform == TargetPlatform.iOS;

  /// Logs what `Logger` and `os_log` wrote on iOS since the launch or the last
  /// read, and returns how many entries that was. Android returns 0.
  ///
  /// Throws a [StateError] before [start], and a [PlatformException] or
  /// [MissingPluginException] when the platform cannot read it.
  @override
  Future<int> readSystemLog() async {
    if (!_isSupported) return 0;
    _requireStarted();
    if (!canReadSystemLog) return 0;
    return _logs.read();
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
    return current == null ? null : _journal?.lastEnd(current);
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

  bool get _isSupported =>
      kISpectEnabled &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  void _requireStarted() {
    if (_started == null) {
      throw StateError('Call ISpectNative.start first');
    }
  }

  Future<void> _begin(ISpectLogger logger, TargetPlatform platform) async {
    unawaited(_logs.attach(logger));
    await Future.wait<void>([_open(logger, platform), _listen(logger)]);
  }

  Future<void> _listen(ISpectLogger logger) async {
    if (!requests.enabled) return;
    try {
      await NativeRequests(logger, requests).listen();
    } catch (error, stackTrace) {
      logger.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'ispect_native could not capture native requests',
      );
    }
  }

  Future<void> _open(ISpectLogger logger, TargetPlatform platform) async {
    final startedAt = _clock();
    var reported = false;
    void report(Object error, StackTrace stackTrace) {
      if (reported) return;
      reported = true;
      _report(logger, error, stackTrace);
    }

    final ready = Completer<LaunchJournal?>();
    try {
      final listens = platform == TargetPlatform.iOS && useMetricKit;
      if (listens) {
        _channel.setMethodCallHandler(
          (call) => _receive(call, ready.future, logger, report),
        );
      }
      final launchId = switch (logger.fileLogHistory) {
        final LaunchIdentified history => _storableId(history.launchId),
        _ => null,
      };
      final response = await _channel.invokeMapMethod<String, Object?>('open');
      if (response case {
        'directory': final String directory,
        'pid': final int pid,
      }) {
        final exits = platform == TargetPlatform.iOS
            ? const <ExitRecord>[]
            : _androidExits(response);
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
        final found = journal.record(current, exits);
        _journal = journal;
        _current = current;
        ready.complete(journal);
        try {
          await journal.save();
        } catch (error, stackTrace) {
          report(error, stackTrace);
        }
        found.forEach(logger.launchEnd);
        if (listens) await _channel.invokeMethod<void>('listen');
      } else {
        throw const FormatException('Invalid ispect_native response');
      }
    } catch (error, stackTrace) {
      report(error, stackTrace);
    } finally {
      if (!ready.isCompleted) ready.complete(null);
    }
  }

  String? _storableId(String id) => LaunchEnd.tryParse(
    LaunchEnd(
      kind: LaunchEndKind.crash,
      endedAt: DateTime.fromMillisecondsSinceEpoch(0),
      launchId: id,
    ).toJson(),
  )?.launchId;

  List<ExitRecord> _androidExits(Map<String, Object?>? response) =>
      switch (response) {
        {
          'lowMemoryReported': final bool lowMemoryReported,
          'exits': final List<Object?> exits,
        } =>
          androidExits(exits, lowMemoryReported: lowMemoryReported),
        _ => throw const FormatException('Invalid ispect_native response'),
      };

  Future<void> _receive(
    MethodCall call,
    Future<LaunchJournal?> ready,
    ISpectLogger logger,
    void Function(Object error, StackTrace stackTrace) report,
  ) async {
    if (call.method != 'report') return;
    final journal = await ready;
    if (journal == null) return;
    try {
      final Object? json = call.arguments;
      if (json is! String || json.length > _maxReportLength) {
        throw const FormatException('A MetricKit report is too large');
      }
      final found = journal.report(iosReport(json));
      if (found.isEmpty) return;
      try {
        await journal.save();
      } catch (error, stackTrace) {
        report(error, stackTrace);
      }
      found.forEach(logger.launchEnd);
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
