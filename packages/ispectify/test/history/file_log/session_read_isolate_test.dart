import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

import '../../helpers/private_temp_directory.dart';

final class _MarkingStrategy implements RedactionStrategy {
  const _MarkingStrategy(this.onRedact);

  final String Function() onRedact;

  @override
  Object? tryRedact(
    Object? node, {
    required RedactionContext context,
    String? keyName,
  }) =>
      keyName == 'marked' ? onRedact() : null;
}

String _isolateName() => Isolate.current.debugName ?? '';

void main() {
  const recordCount = 1500;
  final day = DateTime(2026, 7, 10, 9);
  late Directory root;

  RollingFileLogHistory open() => RollingFileLogHistory.testing(
        ISpectLoggerOptions(useConsoleLogs: false, maxHistoryItems: 5000),
        directoryProvider: () async => root.path,
        options: const FileLogHistoryOptions(enableAutoSave: false),
      );

  Future<void> store(int count) async {
    final writer = open();
    for (var index = 0; index < count; index++) {
      writer.add(
        ISpectLogData(
          'x' * 300,
          time: day.add(Duration(milliseconds: index)),
          additionalData: const {'marked': 'as stored'},
        ),
      );
    }
    await writer.saveToDailyFile();
  }

  Future<List<Object?>> readMarks(String Function() onRedact) async {
    ISpectRedaction.configure(
      service: RedactionService(strategy: _MarkingStrategy(onRedact)),
    );
    return [
      for (final log in await open().getLogsByDate(day))
        log.additionalData?['marked'],
    ];
  }

  setUp(() async {
    root = await createPrivateTempDirectory('ispect-history-');
    addTearDown(() => root.delete(recursive: true));
    addTearDown(ISpectRedaction.reset);
  });

  test('a large day is decoded and redacted in another isolate', () async {
    await store(recordCount);

    final marks = await readMarks(_isolateName);

    expect(marks, hasLength(recordCount));
    expect(marks.toSet(), {'ISpect session read'});
  });

  test('a small day is decoded in the calling isolate', () async {
    await store(3);

    expect(await readMarks(_isolateName), List.filled(3, _isolateName()));
  });

  test('a redactor bound to this isolate still applies without blocking it',
      () async {
    await store(recordCount);
    final port = ReceivePort();
    addTearDown(port.close);
    var turn = 0;
    final turns = <int>{};
    final timer = Timer.periodic(Duration.zero, (_) => turn++);
    addTearDown(timer.cancel);

    final marks = await readMarks(() {
      turns.add(turn);
      return 'masked on ${port.hashCode}';
    });

    expect(marks, List.filled(recordCount, 'masked on ${port.hashCode}'));
    expect(turns.length, greaterThan(1));
  });

  test('turning redaction off during a read does not affect that read',
      () async {
    await store(recordCount);
    final port = ReceivePort();
    addTearDown(port.close);

    final marks = await readMarks(() {
      ISpectRedaction.enabled = false;
      return 'masked on ${port.hashCode}';
    });

    expect(marks, List.filled(recordCount, 'masked on ${port.hashCode}'));
  });
}
