import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispectify/ispectify.dart';

import 'support/fake_platform.dart';

void main() {
  late FakePlatform platform;

  setUp(() => platform = FakePlatform());

  void writeJournal(String contents) {
    Directory(platform.directory).createSync(recursive: true);
    platform.journal.writeAsStringSync(contents);
  }

  final broken = <String, String>{
    'that is not JSON': 'not json',
    'of another shape': '{"version":2}',
    'with a broken launch':
        '{"version":1,"seenUntil":0,"launches":[{}],"ends":[]}',
    'with a broken end':
        '{"version":1,"seenUntil":0,"launches":[],"ends":[{}]}',
    'over 256 KB': ' ' * (256 * 1024 + 1),
  };

  for (final MapEntry(key: name, value: contents) in broken.entries) {
    test('replaces a journal $name and reports it once', () async {
      writeJournal(contents);

      final (_, first) = await platform.launch(pid: 1, at: 1000);
      final (_, second) = await platform.launch(pid: 2, at: 2000);

      expect(errors(first), hasLength(1));
      expect(errors(second), isEmpty);
      expect(platform.storedJournal['launches'], hasLength(2));
    });
  }

  test(
    'reports a journal it cannot write once and still logs the end',
    () async {
      await platform.launch(pid: 9027, at: anrTime - 1000);
      Directory('${platform.journal.path}.tmp').createSync();

      final (native, logger) = await platform.launch(
        pid: 9100,
        at: anrTime + 1000,
        exits: [anrExit],
      );

      expect(errors(logger), hasLength(1));
      expect(ends(logger), hasLength(1));
      expect(await native.load(), hasLength(1));
    },
  );

  test('reports a failing channel once', () async {
    platform.fail();
    final logger = platform.newLogger();
    final native = platform.nativeAt(1000);

    await native.start(logger);
    await native.start(logger);

    expect(errors(logger), hasLength(1));
    expect(await native.load(), isEmpty);
    expect(await native.lastLaunch(), isNull);
    await native.clear();
  });

  test('reports a missing plugin once', () async {
    platform.unregister();
    final logger = platform.newLogger();
    final native = platform.nativeAt(1000);

    await native.start(logger);

    expect(errors(logger), hasLength(1));
    expect(await native.load(), isEmpty);
  });

  test('keeps the newest 64 launches', () async {
    for (var launch = 1; launch <= 65; launch++) {
      await platform.launch(pid: launch, at: launch * 1000);
    }

    final launches = platform.storedJournal['launches']! as List<Object?>;
    expect(launches, hasLength(64));
    expect((launches.first! as Map<String, Object?>)['pid'], 2);
  });

  test('keeps the newest 64 ends', () async {
    for (var launch = 1; launch <= 66; launch++) {
      await platform.launch(
        pid: launch,
        at: launch * 1000,
        exits: [
          if (launch > 1)
            exitOf(reason: 4, pid: launch - 1, timestamp: launch * 1000 - 500),
        ],
      );
    }
    final (native, _) = await platform.launch(pid: 67, at: 67000);

    final ends = await native.load();
    expect(ends, hasLength(64));
    expect(ends.every((end) => end.kind == LaunchEndKind.crash), isTrue);
  });
}
