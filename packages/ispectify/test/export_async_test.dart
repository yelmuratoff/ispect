import 'dart:async';

import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

typedef _Export = FutureOr<String> Function(
  List<ISpectLogData> logs, {
  RedactionService? redactionService,
  DiagnosticResourceLimits resourceLimits,
});

final class _Format {
  const _Format(this.name, this.export, this.exportAsync);

  final String name;
  final _Export export;
  final _Export exportAsync;
}

const _formats = [
  _Format('text', LogExporter.toText, LogExporter.toTextAsync),
  _Format('Markdown', LogExporter.toMarkdown, LogExporter.toMarkdownAsync),
  _Format('CSV', LogExporter.toCsv, LogExporter.toCsvAsync),
];

List<ISpectLogData> _logs(int count) => List.generate(
      count,
      (index) => ISpectLogData(
        'entry $index token=raw-secret-$index',
        key: 'info',
        logLevel: LogLevel.info,
        time: DateTime.utc(2026),
        additionalData: {'index': index, 'password': 'raw-secret-$index'},
      ),
    );

String _withoutGeneratedTime(String document) => document
    .split('\n')
    .where((line) => !line.contains('Generated: '))
    .join('\n');

void main() {
  tearDown(ISpectRedaction.reset);

  for (final format in _formats) {
    group('async ${format.name} export', () {
      test('matches the sync document', () async {
        final logs = _logs(30);

        final expected = await format.export(logs);
        final actual = await format.exportAsync(logs);

        expect(actual, contains('entry 29'));
        expect(actual, isNot(contains('raw-secret')));
        expect(_withoutGeneratedTime(actual), _withoutGeneratedTime(expected));
      });

      test('matches the sync document when limits cut it short', () async {
        final logs = _logs(30);
        const limits = DiagnosticResourceLimits(
          maxExportEntries: 20,
          maxExportDocumentBytes: 512,
          maxLogRecordBytes: 256,
          maxCapturedValueBytes: 256,
        );

        final expected = await format.export(logs, resourceLimits: limits);
        final actual = await format.exportAsync(logs, resourceLimits: limits);

        expect(actual, isNot(contains('entry 29')));
        expect(_withoutGeneratedTime(actual), _withoutGeneratedTime(expected));
      });

      test('lets other events run between slow records', () async {
        var turns = 0;
        var running = true;
        void turn() {
          if (!running) return;
          turns++;
          Timer.run(turn);
        }

        Timer.run(turn);
        await format.exportAsync(
          _logs(20),
          redactionService: _SlowRedactionService(),
        );
        running = false;

        expect(turns, greaterThanOrEqualTo(5));
      });

      test('ignores logs and redaction changes made after the call', () async {
        final logs = _logs(20);
        Timer.run(() {
          logs.add(ISpectLogData('late entry'));
          ISpectRedaction.enabled = false;
        });

        final document = await format.exportAsync(
          logs,
          redactionService: _SlowRedactionService(),
        );

        expect(ISpectRedaction.enabled, isFalse);
        expect(document, contains('entry 19'));
        expect(document, isNot(contains('late entry')));
        expect(document, isNot(contains('raw-secret')));
      });

      test('reports invalid limits through the future', () async {
        const limits = DiagnosticResourceLimits(maxExportEntries: 0);

        await expectLater(
          Future.sync(() => format.exportAsync([], resourceLimits: limits)),
          throwsArgumentError,
        );
      });
    });
  }
}

final class _SlowRedactionService extends RedactionService {
  @override
  Object? redactForExport(
    Object? data, {
    Set<String>? ignoredValues,
    Set<String>? ignoredKeys,
    DiagnosticResourceLimits resourceLimits = DiagnosticResourceLimits.balanced,
  }) {
    final watch = Stopwatch()..start();
    while (watch.elapsedMilliseconds < 5) {}
    return super.redactForExport(
      data,
      ignoredValues: ignoredValues,
      ignoredKeys: ignoredKeys,
      resourceLimits: resourceLimits,
    );
  }
}
