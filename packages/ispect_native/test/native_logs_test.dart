import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect_native/ispect_native.dart';
import 'package:ispectify/ispectify.dart';

import 'support/fake_platform.dart';

const _micros = 1798535519396123;

List<Object> _entry(
  String message, {
  String level = 'info',
  String source = 'Tag',
}) => [_micros, level, source, message];

List<ISpectLogData> _nativeLogs(ISpectLogger logger) => logger.history
    .where((entry) => entry.key == ISpectLogType.nativeLog.key)
    .toList();

List<ISpectLogData> _others(ISpectLogger logger) => logger.history
    .where((entry) => entry.key != ISpectLogType.nativeLog.key)
    .toList();

void main() {
  group('native logs', () {
    late FakePlatform platform;
    late ISpectNative native;
    late ISpectLogger logger;
    late List<bool> changes;

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      platform = FakePlatform()..respond(pid: 1);
      native = platform.nativeAt(anrTime);
      logger = platform.newLogger();
      changes = [];
      final subscription = native.logCaptureChanges.listen(changes.add);
      addTearDown(subscription.cancel);
    });

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    Future<void> turnOn() async {
      await native.start(logger);
      await native.setLogCapture(enabled: true);
    }

    test('every level becomes an entry', () async {
      await turnOn();
      const levels = [
        'verbose',
        'debug',
        'info',
        'warning',
        'error',
        'critical',
      ];

      await platform.sendLogEntries([
        for (final level in levels) _entry(level, level: level),
      ]);

      expect(
        {
          for (final entry in _nativeLogs(logger))
            entry.message: entry.logLevel?.name,
        },
        {for (final level in levels) level: level},
      );
    });

    test('an entry keeps its time and source', () async {
      await turnOn();

      await platform.sendLogEntries([_entry('first\nsecond', source: 'a:b')]);

      final entry = _nativeLogs(logger).single;
      expect(entry.message, 'first\nsecond');
      expect(entry.time, DateTime.fromMicrosecondsSinceEpoch(_micros));
      expect((entry.additionalData![TraceKeys.meta] as Map)['source'], 'a:b');
    });

    test('start carries a new session each time', () async {
      await turnOn();
      final first = platform.logSession;
      await native.setLogCapture(enabled: false);
      await native.setLogCapture(enabled: true);

      expect(first, isNotEmpty);
      expect(platform.logSession, isNot(first));
      expect(platform.logCalls.last.arguments, {
        'session': platform.logSession,
      });
    });

    test('on, on, off, off switches once each way', () async {
      await turnOn();
      await native.setLogCapture(enabled: true);
      expect(native.isCapturingLogs, isTrue);
      await native.setLogCapture(enabled: false);
      await native.setLogCapture(enabled: false);
      await pumpEventQueue();

      expect(native.isCapturingLogs, isFalse);
      expect(platform.logMethods, ['stop', 'start', 'stop']);
      expect(changes, [true, false]);
    });

    test('on, off, on before the first answer ends with capture on', () async {
      final gate = Completer<void>();
      platform.answerLogs(
        (call) => call.method == 'start' ? gate.future : Future.value(),
      );
      await native.start(logger);

      final calls = [
        native.setLogCapture(enabled: true),
        native.setLogCapture(enabled: false),
        native.setLogCapture(enabled: true),
      ];
      await pumpEventQueue();
      expect(platform.logMethods, ['stop', 'start']);
      gate.complete();
      await Future.wait(calls);

      expect(platform.logMethods, ['stop', 'start', 'stop', 'start']);
      expect(native.isCapturingLogs, isTrue);
    });

    test('a failed start reaches the caller', () async {
      await native.start(logger);
      platform.answerLogs((call) async {
        if (call.method == 'start') {
          throw PlatformException(code: 'unavailable');
        }
        return null;
      });

      await expectLater(
        native.setLogCapture(enabled: true),
        throwsA(isA<PlatformException>()),
      );
      expect(native.isCapturingLogs, isFalse);

      platform.answerLogs();
      await native.setLogCapture(enabled: true);
      expect(native.isCapturingLogs, isTrue);
    });

    test('stopped of this session turns capture off', () async {
      await turnOn();

      await platform.sendLogsStopped();
      await platform.sendLogEntries([_entry('late')]);
      await pumpEventQueue();

      expect(native.isCapturingLogs, isFalse);
      expect(changes, [true, false]);
      expect(_nativeLogs(logger), isEmpty);
    });

    test('the last batch is logged before capture turns off', () async {
      await turnOn();

      await platform.sendLogEntries([_entry('last')], dropped: 2);

      expect(native.isCapturingLogs, isTrue);
      expect(_nativeLogs(logger).single.message, 'last');
      expect(
        _others(logger).single.message,
        'ispect_native lost 2 native log entries',
      );

      await platform.sendLogsStopped();

      expect(native.isCapturingLogs, isFalse);
      expect(logger.history, hasLength(2));
    });

    test('stopped of another session changes nothing', () async {
      await turnOn();

      await platform.sendLogsStopped(session: 'earlier');

      expect(native.isCapturingLogs, isTrue);
    });

    test('entries of another session are answered and ignored', () async {
      await turnOn();

      final reply = await platform.sendLogEntries(
        [_entry('old')],
        dropped: 2,
        session: 'earlier',
      );

      expect(reply, isNotNull);
      expect(logger.history, isEmpty);
    });

    test('dropped entries are reported', () async {
      await turnOn();

      await platform.sendLogEntries([_entry('kept')], dropped: 3);

      expect(_nativeLogs(logger), hasLength(1));
      expect(
        _others(logger).single.message,
        'ispect_native lost 3 native log entries',
      );
    });

    test('a malformed entry is handled once without its content', () async {
      await turnOn();

      await platform.sendLogEntries([
        _entry('before'),
        ['malformed-content'],
        _entry('unknown-level-content', level: 'loud'),
        _entry('after'),
      ]);

      expect(_nativeLogs(logger).map((entry) => entry.message), [
        'before',
        'after',
      ]);
      final error = _others(logger).single;
      expect(
        '${error.message} ${error.exception} ${error.additionalData}',
        isNot(contains('content')),
      );
    });

    test('a token in a message is masked', () async {
      await turnOn();

      await platform.sendLogEntries([
        _entry('Authorization: Bearer synthetic-secret-token'),
      ]);

      expect(
        _nativeLogs(logger).single.message,
        isNot(contains('synthetic-secret-token')),
      );
    });

    test('capture and reading need start', () async {
      await expectLater(native.setLogCapture(enabled: true), throwsStateError);
      await expectLater(native.readSystemLog(), throwsStateError);
      expect(platform.logCalls, isEmpty);
    });

    test('start stops an earlier capture and starts none', () async {
      await native.start(logger);
      await native.start(logger);
      await pumpEventQueue();

      expect(platform.logMethods, ['stop']);
      expect(native.isCapturingLogs, isFalse);
    });

    test('a missing logs plugin still reports launch ends', () async {
      await platform.launch(pid: 9027, at: anrTime - 1000);
      platform.unregisterLogs();

      final (next, nextLogger) = await platform.launch(
        pid: 9100,
        at: anrTime + 1000,
        exits: [anrExit],
      );
      await pumpEventQueue();

      expect(ends(nextLogger), hasLength(1));
      expect(errors(nextLogger), isEmpty);
      await expectLater(
        next.setLogCapture(enabled: true),
        throwsA(isA<MissingPluginException>()),
      );
    });

    test('only iOS can read the system log', () {
      expect(native.canReadSystemLog, isFalse);
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(native.canReadSystemLog, isTrue);
    });

    test('Android never reads the system log', () async {
      await native.start(logger);

      expect(await native.readSystemLog(), 0);
      await pumpEventQueue();

      expect(platform.logMethods, ['stop']);
    });

    Future<void> startOnIos(List<Object> entries, {int dropped = 0}) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      platform.answerLogs(
        (call) async => call.method == 'read'
            ? <String, Object?>{'entries': entries, 'dropped': dropped}
            : null,
      );
      await native.start(logger);
    }

    test('reading logs the entries and returns their number', () async {
      await startOnIos([
        _entry('first', level: 'debug', source: 'dev.sdk/net'),
        _entry('second', level: 'critical'),
      ]);

      expect(await native.readSystemLog(), 2);

      expect(platform.logMethods, ['stop', 'read']);
      expect(_nativeLogs(logger).map((entry) => entry.message), [
        'first',
        'second',
      ]);
      expect(native.isCapturingLogs, isFalse);
    });

    test('reading nothing returns 0', () async {
      await startOnIos([]);

      expect(await native.readSystemLog(), 0);
      expect(logger.history, isEmpty);
    });

    test('entries lost by a read are reported', () async {
      await startOnIos([_entry('kept')], dropped: 4);

      expect(await native.readSystemLog(), 1);
      expect(
        _others(logger).single.message,
        'ispect_native lost 4 native log entries',
      );
    });

    test('a failed read reaches the caller', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await native.start(logger);
      platform.answerLogs((call) async {
        if (call.method == 'read') {
          throw PlatformException(code: 'unavailable');
        }
        return null;
      });

      await expectLater(
        native.readSystemLog(),
        throwsA(isA<PlatformException>()),
      );
    });
  }, skip: kISpectEnabled ? false : 'Needs ISPECT_ENABLED.');
}
