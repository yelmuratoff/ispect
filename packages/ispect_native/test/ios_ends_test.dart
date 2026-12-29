import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect_native/ispect_native.dart';
import 'package:ispectify/ispectify.dart';

import 'support/fake_platform.dart';

const _appleEpoch = 978307200000;

const _crashEnd = _appleEpoch + 820229484774;
const _memoryEnd = _appleEpoch + 820229996599;
const _watchdogEnd = _appleEpoch + 820230055174;

const _crashReport = '''
{"version":"2.0.0",
"timeRange":{"begin":820229484.774,"end":820229484.774},
"crashDiagnostic":{"terminationCategory":"badAccess","signal":11,
"terminationReason":"Namespace SIGNAL, Code 0xb",
"virtualMemoryRegionInfo":"virtualMemoryRegionInfo of Bundle"},
"environment":{"pid":8466}}''';

const _memoryReport =
    '{"version":"2.0.0",'
    '"timeRange":{"begin":820229996.599,"end":820229996.599},'
    '"memoryExceptionDiagnostic":{},"environment":{"pid":8538}}';

const _watchdogReport =
    '{"version":"2.0.0",'
    '"timeRange":{"begin":820230055.174,"end":820230055.174},'
    '"crashDiagnostic":{"terminationCategory":"watchdog","signal":9,'
    '"terminationReason":"<RBSTerminateContext| domain:10 code:0x8BADF00D '
    'explanation:scene-update watchdog transgression: '
    'app<dev.ispect.spikeHost>:8544 exhausted real (wall clock) time '
    'allowance of 10.00 seconds>"},"environment":{"pid":8544}}';

const _payload = '''
{"timeStampBegin":"2026-12-29 14:30:27",
"timeStampEnd":"2026-12-29 14:30:27",
"crashDiagnostics":[{"version":"1.0.0","diagnosticMetaData":{"signal":11,
"pid":8459,"terminationReason":"Namespace SIGNAL, Code 0xb"}}]}''';

const _emptyPayload = '''
{"timeStampBegin":"2026-12-29 14:41:56",
"timeStampEnd":"2026-12-29 14:41:56"}''';

final _payloadEnd = DateTime(2026, 12, 29, 14, 30, 27).millisecondsSinceEpoch;

void main() {
  late FakePlatform platform;
  late List<String> calls;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    platform = FakePlatform();
    calls = [];
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    channel.setMethodCallHandler(null);
  });

  Future<void> deliver(Object? report) {
    final handled = Completer<void>();
    unawaited(
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            channel.name,
            channel.codec.encodeMethodCall(MethodCall('report', report)),
            (_) => handled.complete(),
          ),
    );
    return handled.future;
  }

  void respond({required int pid, void Function(String method)? during}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          during?.call(call.method);
          return call.method == 'open'
              ? <String, Object?>{'directory': platform.directory, 'pid': pid}
              : null;
        });
  }

  Future<(ISpectNative, ISpectLogger)> launch({
    required int pid,
    required int at,
    ILogHistory? history,
  }) async {
    respond(pid: pid);
    final logger = platform.newLogger(history: history);
    final native = platform.nativeAt(at);
    await native.start(logger);
    return (native, logger);
  }

  Future<(ISpectNative, ISpectLogger)> launchAfter({
    required int pid,
    required int end,
  }) async {
    await launch(pid: pid, at: end - 60000);
    return launch(pid: 1, at: end + 10000);
  }

  group('reports', () {
    final cases = <String, (String, int, int, LaunchEndKind, String?)>{
      'a native crash': (
        _crashReport,
        8466,
        _crashEnd,
        LaunchEndKind.nativeCrash,
        'signal 11 (SIGSEGV)',
      ),
      'a memory kill': (
        _memoryReport,
        8538,
        _memoryEnd,
        LaunchEndKind.lowMemory,
        null,
      ),
      'a watchdog kill': (
        _watchdogReport,
        8544,
        _watchdogEnd,
        LaunchEndKind.watchdog,
        'scene-update',
      ),
      'a native crash of an older payload': (
        _payload,
        8459,
        _payloadEnd,
        LaunchEndKind.nativeCrash,
        'signal 11 (SIGSEGV)',
      ),
      'a watchdog code without a category': (
        '''
{"timeStampEnd":"2026-12-29 14:30:27","crashDiagnostics":
[{"diagnosticMetaData":{"signal":9,"pid":8459,
"terminationReason":"Namespace FRONTBOARD, Code 0x8badf00d"}}]}''',
        8459,
        _payloadEnd,
        LaunchEndKind.watchdog,
        null,
      ),
      'a bus error': (
        '{"timeRange":{"end":820229484.774},"crashDiagnostic":{"signal":10},'
            '"environment":{"pid":8466}}',
        8466,
        _crashEnd,
        LaunchEndKind.nativeCrash,
        'signal 10 (SIGBUS)',
      ),
    };

    for (final MapEntry(key: name, value: (report, pid, endedAt, kind, detail))
        in cases.entries) {
      test(name, () async {
        final (native, logger) = await launchAfter(pid: pid, end: endedAt);

        await deliver(report);

        final end = (await native.lastLaunch())!;
        expect(end.kind, kind);
        expect(end.detail, detail);
        expect(end.endedAt.millisecondsSinceEpoch, endedAt);
        expect(end.startedAt?.millisecondsSinceEpoch, endedAt - 60000);
        expect(ends(logger), hasLength(1));
        expect(errors(logger), isEmpty);
        expect(
          '${platform.journal.readAsStringSync()} ${ends(logger).single.message}',
          allOf(
            isNot(contains('Bundle')),
            isNot(contains('spikeHost')),
            isNot(contains('virtualMemoryRegionInfo')),
          ),
        );
      });
    }
  });

  test('subscribes after the launch is opened', () async {
    await launch(pid: 8466, at: _crashEnd);

    expect(calls, ['open', 'listen']);
  });

  group('stays quiet about', () {
    final cases = <String, String>{
      'an empty payload': _emptyPayload,
      'a hang': '{"timeRange":{"end":820229484.774},"hangDiagnostic":{}}',
      'disk writes': '''
{"timeStampEnd":"2026-12-29 14:30:27",
"diskWriteExceptionDiagnostics":[{}]}''',
    };

    for (final MapEntry(key: name, value: report) in cases.entries) {
      test(name, () async {
        final (native, logger) = await launchAfter(pid: 8466, end: _crashEnd);

        await deliver(report);

        expect(await native.load(), isEmpty);
        expect(logger.history, isEmpty);
      });
    }
  });

  test('leaves out a watchdog word that is not a plain word', () async {
    final (native, _) = await launchAfter(pid: 8544, end: _watchdogEnd);

    await deliver(
      _watchdogReport.replaceFirst('scene-update', 'com.example.secret'),
    );

    final end = (await native.lastLaunch())!;
    expect(end.kind, LaunchEndKind.watchdog);
    expect(end.detail, isNull);
  });

  test('matches a crash in the first second of a launch', () async {
    await launch(pid: 8459, at: _payloadEnd + 500);
    final (native, _) = await launch(pid: 1, at: _payloadEnd + 10000);

    await deliver(_payload);

    expect(
      (await native.lastLaunch())?.startedAt?.millisecondsSinceEpoch,
      _payloadEnd + 500,
    );
  });

  test('keeps a report without a pid apart from the launches', () async {
    final (native, logger) = await launchAfter(pid: 8466, end: _crashEnd);

    await deliver(_crashReport.replaceFirst('"pid":8466', '"other":1'));

    final end = (await native.lastLaunch())!;
    expect(end.launchId, isNull);
    expect(end.startedAt, isNull);
    expect(ends(logger), hasLength(1));

    final (next, _) = await launch(pid: 2, at: _crashEnd + 20000);
    expect(await next.lastLaunch(), isNull);
    expect(await next.load(), hasLength(1));
  });

  group('stores a repeated report once', () {
    final cases = <String, String>{
      'of a launch': _crashReport,
      'without a launch': _memoryReport,
    };

    for (final MapEntry(key: name, value: report) in cases.entries) {
      test(name, () async {
        final (native, logger) = await launchAfter(pid: 8466, end: _crashEnd);

        await deliver(report);
        await deliver(report);

        expect(await native.load(), hasLength(1));
        expect(ends(logger), hasLength(1));

        final (next, nextLogger) = await launch(pid: 2, at: _memoryEnd + 1);
        await deliver(report);

        expect(await next.load(), hasLength(1));
        expect(nextLogger.history, isEmpty);
      });
    }
  });

  for (final method in ['open', 'listen']) {
    test('takes a report that arrives during $method', () async {
      await launch(pid: 8466, at: _crashEnd - 60000);
      Future<void>? handled;
      respond(
        pid: 1,
        during: (called) {
          if (called == method) handled = deliver(_crashReport);
        },
      );
      final native = platform.nativeAt(_crashEnd + 10000);
      final logger = platform.newLogger();

      await native.start(logger);
      await handled;

      expect((await native.lastLaunch())?.kind, LaunchEndKind.nativeCrash);
      expect(ends(logger), hasLength(1));
      expect(platform.storedJournal['launches'], hasLength(2));
      expect(platform.storedJournal['ends'], hasLength(1));
    });
  }

  test('forgets cleared ends', () async {
    final (native, _) = await launchAfter(pid: 8466, end: _crashEnd);
    await deliver(_memoryReport);

    await native.clear();

    expect(await native.load(), isEmpty);
    expect(await native.lastLaunch(), isNull);
    expect(platform.storedJournal['ends'], isEmpty);
  });

  group('drops and handles once', () {
    final cases = <String, Object>{
      'a report that is not JSON': '{"virtualMemoryRegionInfo": secret',
      'a report over 1 MB': '"${'a' * (1024 * 1024)}"',
      'a report that is not a string': 1,
    };

    for (final MapEntry(key: name, value: report) in cases.entries) {
      test(name, () async {
        final (native, logger) = await launchAfter(pid: 8466, end: _crashEnd);

        await deliver(report);
        await deliver(report);

        expect(await native.load(), isEmpty);
        expect(errors(logger), hasLength(1));
        final error = errors(logger).single;
        expect(
          '${error.textMessage} ${error.exception}',
          isNot(contains('secret')),
        );
      });
    }
  });

  test('handles a failing open without waiting for reports', () async {
    platform.fail();
    final logger = platform.newLogger();
    final native = platform.nativeAt(_crashEnd);

    await native.start(logger);
    await deliver(_crashReport);

    expect(await native.load(), isEmpty);
    expect(errors(logger), hasLength(1));
    expect(Directory(platform.directory).existsSync(), isFalse);
  });

  test('does not listen without MetricKit', () async {
    respond(pid: 8466);
    final native = ISpectNative.testing(
      clock: () => DateTime.fromMillisecondsSinceEpoch(_crashEnd),
      useMetricKit: false,
    );

    await native.start(platform.newLogger());

    expect(calls, ['open']);
    expect(platform.storedJournal['launches'], hasLength(1));
  });
}
