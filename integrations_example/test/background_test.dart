import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:integrations_example/background.dart';
import 'package:ispect/ispect.dart';

Future<List<DateTime>> _sync(String directory) => Isolate.run(
  () => ISpectBackgroundLog.run('sync', (logger) async {
    logger
      ..info('first')
      ..info('second');
    return [
      for (final entry in logger.history)
        if (entry.message == 'first' || entry.message == 'second') entry.time,
    ];
  }, directory: directory),
);

Future<void> _fail(String directory) => Isolate.run(
  () => ISpectBackgroundLog.run<void>(
    'upload',
    (logger) async => throw StateError('upload broke'),
    directory: directory,
  ),
);

/// Makes the history refuse the date that looks for [name].
final class _Unreadable extends IOOverrides {
  _Unreadable(this.name);

  final String name;

  @override
  Future<FileSystemEntityType> fseGetType(String path, bool followLinks) =>
      path.endsWith(name)
      ? Future.value(FileSystemEntityType.directory)
      : super.fseGetType(path, followLinks);
}

void main() {
  late ISpectLogger logger;
  late Directory directory;

  setUp(() async {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    directory = await Directory.systemTemp.createTemp('ispect_background_test');
  });

  tearDown(() async {
    await logger.dispose();
    await directory.delete(recursive: true);
  });

  Future<void> collect({Duration staleAfter = const Duration(hours: 1)}) =>
      ISpectBackgroundLog.collect(
        logger,
        directory: directory.path,
        staleAfter: staleAfter,
      );

  test('collects the entries with their order and time', () async {
    final times = await _sync(directory.path);

    await collect();

    final entries = logger.history;
    expect(entries.map((entry) => entry.message), [
      'Background task started: sync',
      'first',
      'second',
      'Background task finished: sync',
    ]);
    expect(entries[1].time.isAtSameMomentAs(times[0]), isTrue);
    expect(entries[2].time.isAtSameMomentAs(times[1]), isTrue);
    expect(directory.listSync(), isEmpty);
  });

  test('logs the error of a failing task and rethrows it', () async {
    await expectLater(_fail(directory.path), throwsStateError);

    await collect();

    final text = logger.history
        .map(
          (entry) =>
              '${entry.message} ${entry.error} ${entry.exception} '
              '${entry.additionalData}',
        )
        .join('\n');
    expect(text, contains('Background task failed: upload'));
    expect(text, contains('upload broke'));
  });

  test('adds nothing twice', () async {
    await _sync(directory.path);

    await Future.wait([collect(), collect()]);
    await collect();

    expect(logger.history, hasLength(4));
  });

  test('a date that cannot be read logs nothing twice', () async {
    await _sync(directory.path);
    final first = directory.listSync().single as Directory;
    await _sync(directory.path);
    final second = directory.listSync().whereType<Directory>().singleWhere(
      (run) => run.path != first.path,
    );
    final day = Directory(
      '${second.path}/ispect_logs',
    ).listSync().whereType<Directory>().single;
    final tomorrow = DateTime.now()
        .add(const Duration(days: 1))
        .toIso8601String()
        .substring(0, 10);
    await day.rename('${first.path}/ispect_logs/$tomorrow');
    await second.delete(recursive: true);

    int started() => logger.history
        .where((entry) => entry.message == 'Background task started: sync')
        .length;

    await IOOverrides.runWithIOOverrides(() async {
      await collect();
      await collect();
    }, _Unreadable('logs_$tomorrow.json'));

    expect(started(), 0);

    await collect();
    await collect();

    expect(started(), 2);
    expect(directory.listSync(), isEmpty);
  });

  test('leaves a running task alone until it is stale', () async {
    await ISpectBackgroundLog.run('long', (_) async {
      await collect();
      expect(logger.history, isEmpty);
      expect(directory.listSync(), hasLength(1));
    }, directory: directory.path);

    final run = directory.listSync().single;
    await run.rename(run.path.replaceFirst('done-', 'running-'));
    await collect(staleAfter: Duration.zero);

    expect(logger.history, hasLength(2));
  });

  test('a missing directory is no error', () async {
    await ISpectBackgroundLog.collect(
      logger,
      directory: '${directory.path}/missing',
    );

    expect(logger.history, isEmpty);
  });
}
