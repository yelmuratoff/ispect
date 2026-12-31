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

int _marksInIsolate = 0;

String _nextMark() => '${_marksInIsolate++}';

String _isolateName() => Isolate.current.debugName ?? '';

void main() {
  const recordCount = 1500;
  final day = DateTime(2026, 7, 10, 9);
  late Directory root;

  RollingFileLogHistory open({int maxImportEntries = 100000}) =>
      RollingFileLogHistory.testing(
        ISpectLoggerOptions(
          useConsoleLogs: false,
          maxHistoryItems: 5000,
          resourceLimits: DiagnosticResourceLimits(
            maxImportEntries: maxImportEntries,
          ),
        ),
        directoryProvider: () async => root.path,
        options: const FileLogHistoryOptions(enableAutoSave: false),
      );

  Future<void> store(int count, {String? message}) async {
    final writer = open();
    for (var index = 0; index < count; index++) {
      writer.add(
        ISpectLogData(
          message ?? 'x' * 300,
          id: 'log-$index',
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

  group('a day that is decoded in parts', () {
    setUp(() => store(recordCount, message: 'The cart opened. ' * 60));

    test('keeps every record in order', () async {
      final logs = await open().getLogsByDate(day);

      expect(
        [for (final log in logs) log.id],
        [for (var index = 0; index < recordCount; index++) 'log-$index'],
      );
    });

    test('keeps the newest records when there are too many', () async {
      const kept = recordCount - 100;

      final logs = await open(maxImportEntries: kept).getLogsByDate(day);

      expect(
        [for (final log in logs) log.id],
        [for (var index = 100; index < recordCount; index++) 'log-$index'],
      );
    });

    test(
      'uses several isolates',
      () async {
        final marks = await readMarks(_nextMark);

        expect(marks, hasLength(recordCount));
        expect(marks.where((mark) => mark == '0').length, greaterThan(1));
      },
      skip: Platform.numberOfProcessors < 4 ? 'needs 4 processors' : false,
    );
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
