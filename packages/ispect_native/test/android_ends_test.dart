import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect_native/ispect_native.dart';
import 'package:ispectify/ispectify.dart';

import 'support/fake_platform.dart';

const _start = anrTime - 60000;
const _end = anrTime;
const _next = anrTime + 10000;

final class _UuidHistory extends DefaultISpectLoggerHistory
    implements FileLogHistory, LaunchIdentified {
  _UuidHistory(super.settings);

  @override
  String get launchId => '3f2b8c1e-9d4a-4f6b-8a2e-1c5d7e9f0a3b';

  @override
  Future<void> saveToDailyFile() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakePlatform platform;

  setUp(() => platform = FakePlatform());

  Future<LaunchEnd?> endAfter(
    Map<String, Object?> exit, {
    bool lowMemoryReported = false,
  }) async {
    await platform.launch(pid: 9027, at: _start);
    final (native, _) = await platform.launch(
      pid: 9100,
      at: _next,
      exits: [exit],
      lowMemoryReported: lowMemoryReported,
    );
    return native.lastLaunch();
  }

  test('reports the ANR of the last launch', () async {
    await platform.launch(pid: 9027, at: _start);

    final (native, logger) = await platform.launch(
      pid: 9100,
      at: _next,
      exits: [anrExit],
    );

    final end = (await native.lastLaunch())!;
    expect(end.kind, LaunchEndKind.notResponding);
    expect(end.endedAt.millisecondsSinceEpoch, anrTime);
    expect(end.startedAt?.millisecondsSinceEpoch, _start);
    expect(end.detail, 'Input dispatching timed out');
    expect(
      ends(logger).single.message,
      'Last launch stopped responding (ANR): Input dispatching timed out',
    );
    expect(platform.journal.readAsStringSync(), isNot(contains('Activity')));
    expect(errors(logger), isEmpty);
  });

  test('cuts the ANR detail before an intent', () async {
    final end = await endAfter(
      exitOf(
        reason: 6,
        pid: 9027,
        timestamp: _end,
        description:
            'user request after error: Broadcast of Intent '
            '{ act=secret.ACTION dat=https://example.com/token }',
      ),
    );

    expect(end?.detail, 'Broadcast of Intent');
  });

  group('keeps only a known phrase of the ANR message', () {
    final cases = <String, (String, String?)>{
      'for a service': (
        'executing service com.example.secret/.SyncService',
        'executing service',
      ),
      'for an unknown reason': (
        'upload to https://example.com/secret of /data/secret/token stalled',
        null,
      ),
    };

    for (final MapEntry(key: name, value: (description, detail))
        in cases.entries) {
      test(name, () async {
        await platform.launch(pid: 9027, at: _start);

        final (native, logger) = await platform.launch(
          pid: 9100,
          at: _next,
          exits: [
            exitOf(
              reason: 6,
              pid: 9027,
              timestamp: _end,
              description: 'user request after error: $description',
            ),
          ],
        );

        final end = (await native.lastLaunch())!;
        expect(end.kind, LaunchEndKind.notResponding);
        expect(end.detail, detail);
        expect(platform.journal.readAsStringSync(), isNot(contains('secret')));
        expect(ends(logger).single.message, isNot(contains('secret')));
      });
    }
  });

  group('reports', () {
    final cases = <String, (Map<String, Object?>, LaunchEndKind, String?)>{
      'a native crash': (
        exitOf(reason: 5, status: 11, pid: 9027, timestamp: _end),
        LaunchEndKind.nativeCrash,
        'signal 11 (SIGSEGV)',
      ),
      'a native crash with a bus error': (
        exitOf(reason: 5, status: 7, pid: 9027, timestamp: _end),
        LaunchEndKind.nativeCrash,
        'signal 7 (SIGBUS)',
      ),
      'a native crash with another signal': (
        exitOf(reason: 5, status: 31, pid: 9027, timestamp: _end),
        LaunchEndKind.nativeCrash,
        'signal 31',
      ),
      'a crash': (
        exitOf(reason: 4, pid: 9027, timestamp: _end, description: 'crash'),
        LaunchEndKind.crash,
        null,
      ),
      'a foreground low-memory kill': (
        exitOf(reason: 3, pid: 9027, timestamp: _end, importance: 200),
        LaunchEndKind.lowMemory,
        null,
      ),
      'a kill where low memory is not reported': (
        exitOf(reason: 2, status: 9, pid: 9027, timestamp: _end),
        LaunchEndKind.killed,
        null,
      ),
    };

    for (final MapEntry(key: name, value: (exit, kind, detail))
        in cases.entries) {
      test(name, () async {
        final end = await endAfter(exit);

        expect(end?.kind, kind);
        expect(end?.detail, detail);
      });
    }
  });

  group('stays quiet about', () {
    final cases = <String, (Map<String, Object?>, bool)>{
      'a background low-memory kill': (
        exitOf(reason: 3, pid: 9027, timestamp: _end, importance: 400),
        true,
      ),
      'a background kill': (
        exitOf(
          reason: 2,
          status: 9,
          pid: 9027,
          timestamp: _end,
          importance: 400,
        ),
        false,
      ),
      'a kill when low memory has its own reason': (
        exitOf(reason: 2, status: 9, pid: 9027, timestamp: _end),
        true,
      ),
      'another signal': (
        exitOf(reason: 2, status: 15, pid: 9027, timestamp: _end),
        false,
      ),
      'exit()': (exitOf(reason: 1, pid: 9027, timestamp: _end), false),
      'a stop by the user': (
        exitOf(reason: 10, pid: 9027, timestamp: _end),
        false,
      ),
    };

    for (final MapEntry(key: name, value: (exit, lowMemoryReported))
        in cases.entries) {
      test(name, () async {
        expect(
          await endAfter(exit, lowMemoryReported: lowMemoryReported),
          isNull,
        );
      });
    }
  });

  test(
    'picks the newest launch of a pid that started before the end',
    () async {
      await platform.launch(pid: 9027, at: _start - 1000);
      await platform.launch(pid: 9027, at: _start);
      await platform.launch(pid: 9027, at: _next);

      final (native, _) = await platform.launch(
        pid: 9100,
        at: _next + 1,
        exits: [anrExit],
      );

      final end = (await native.load()).single;
      expect(end.startedAt?.millisecondsSinceEpoch, _start);
    },
  );

  test('ignores a process without a launch', () async {
    await platform.launch(pid: 1, at: _start);

    final (native, logger) = await platform.launch(
      pid: 9100,
      at: _next,
      exits: [anrExit],
    );

    expect(await native.load(), isEmpty);
    expect(logger.history, isEmpty);
  });

  test('logs an end once', () async {
    await platform.launch(pid: 9027, at: _start);
    await platform.launch(pid: 9100, at: _next, exits: [anrExit]);

    final (native, logger) = await platform.launch(
      pid: 9101,
      at: _next + 1,
      exits: [anrExit],
    );

    expect(logger.history, isEmpty);
    expect(await native.load(), hasLength(1));
  });

  test('a second start does nothing', () async {
    final (native, logger) = await platform.launch(pid: 9027, at: _start);

    final other = platform.newLogger();
    await native.start(other);
    platform.journal.deleteSync();
    Directory(platform.journal.path).createSync();
    await native.clear();

    expect(platform.calls, 1);
    expect(errors(logger), hasLength(1));
    expect(other.history, isEmpty);
  });

  test('load waits for a running start', () async {
    await platform.launch(pid: 9027, at: _start);
    platform.respond(pid: 9100, exits: [anrExit]);
    final native = platform.nativeAt(_next);

    final started = native.start(platform.newLogger());

    expect(await native.load(), hasLength(1));
    await started;
  });

  test('lists the ends newest first', () async {
    await platform.launch(pid: 1, at: _start);
    await platform.launch(
      pid: 2,
      at: _start + 2000,
      exits: [exitOf(reason: 4, pid: 1, timestamp: _start + 1000)],
    );

    final (native, _) = await platform.launch(
      pid: 3,
      at: _next,
      exits: [exitOf(reason: 5, status: 6, pid: 2, timestamp: _end)],
    );

    expect((await native.load()).map((end) => end.kind), [
      LaunchEndKind.nativeCrash,
      LaunchEndKind.crash,
    ]);
  });

  test('has no last launch when the one before ended normally', () async {
    await platform.launch(pid: 9027, at: _start);
    await platform.launch(pid: 9100, at: _next, exits: [anrExit]);

    final (native, _) = await platform.launch(
      pid: 9101,
      at: _next + 1,
      exits: [anrExit],
    );

    expect(await native.lastLaunch(), isNull);
    expect(await native.load(), hasLength(1));
  });

  test('keeps cleared ends away', () async {
    await platform.launch(pid: 9027, at: _start);
    final (cleared, _) = await platform.launch(
      pid: 9100,
      at: _next,
      exits: [anrExit],
    );

    await cleared.clear();
    final (native, logger) = await platform.launch(
      pid: 9101,
      at: _next + 1,
      exits: [anrExit],
    );

    expect(await cleared.load(), isEmpty);
    expect(await native.load(), isEmpty);
    expect(logger.history, isEmpty);
    expect(platform.storedJournal['launches'], hasLength(3));
  });

  test('takes the launch id from the file history', () async {
    final options = ISpectLoggerOptions(useConsoleLogs: false);
    final history = RollingFileLogHistory(
      options,
      directoryProvider: () async => '${platform.root.path}/logs',
      options: const FileLogHistoryOptions(enableAutoSave: false),
    );
    await platform.launch(pid: 9027, at: _start, history: history);

    final (native, _) = await platform.launch(
      pid: 9100,
      at: _next,
      exits: [anrExit],
    );

    expect((await native.lastLaunch())?.launchId, history.launchId);
  });

  test('drops a launch id that is not a ULID', () async {
    Future<(ISpectNative, ISpectLogger)> launch(
      int pid,
      int at, [
      List<Map<String, Object?>> exits = const [],
    ]) => platform.launch(
      pid: pid,
      at: at,
      exits: exits,
      history: _UuidHistory(ISpectLoggerOptions(useConsoleLogs: false)),
    );

    await launch(1, _start);
    final (_, second) = await launch(2, _start + 2000, [
      exitOf(reason: 4, pid: 1, timestamp: _start + 1000),
    ]);
    final (native, third) = await launch(3, _next, [
      exitOf(reason: 4, pid: 2, timestamp: _end),
    ]);

    expect(ends(second), hasLength(1));
    expect(ends(third), hasLength(1));
    expect(errors(second), isEmpty);
    expect(errors(third), isEmpty);
    expect((await native.load()).map((end) => end.launchId), [null, null]);
    expect(platform.storedJournal['launches'], hasLength(3));
  });

  test('logs the end without file history', () async {
    await platform.launch(pid: 9027, at: _start);

    final (native, logger) = await platform.launch(
      pid: 9100,
      at: _next,
      exits: [anrExit],
    );

    expect((await native.lastLaunch())?.launchId, isNull);
    expect(ends(logger), hasLength(1));
  });

  test('does nothing on a platform without the plugin', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final (native, logger) = await platform.launch(pid: 9027, at: _start);

    expect(platform.calls, 0);
    expect(await native.load(), isEmpty);
    expect(await native.lastLaunch(), isNull);
    await native.clear();
    expect(logger.history, isEmpty);
  });
}
