import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';

const _service = LogsJsonService();

SessionStep _step(int index, {String? text}) => SessionStep(
  logId: 'step-$index',
  time: DateTime(2026, 1, 1, 12, 0, index % 60),
  kind: SessionStepKind.action,
  text: text ?? 'Tapped button $index',
);

ISpectBugReport _report({
  String whatHappened = 'The cart stayed empty',
  String expected = 'One item in the cart',
  List<SessionStep> steps = const [],
}) => ISpectBugReport(
  whatHappened: whatHappened,
  expected: expected,
  createdAt: DateTime(2026, 1, 1, 12, 5),
  from: DateTime(2026, 1, 1, 12),
  steps: steps,
);

List<ISpectLogData> _logs(int count) => [
  for (var index = 0; index < count; index++)
    ISpectLogData('entry-$index ${'x' * 100}'),
];

Map<String, Object?> _decode(String json) =>
    jsonDecode(json) as Map<String, Object?>;

void main() {
  test('a report round-trips next to the logs', () async {
    const whatHappened = 'He said "no"\nthen **nothing** | `code` 🤯 لا يعمل';
    const expected = '# Title\n- [link](docs) \\ ✅';

    final json = await _service.exportToJson(
      _logs(2),
      report: _report(
        whatHappened: whatHappened,
        expected: expected,
        steps: [_step(1), _step(2)],
      ),
    );
    final report = _service.getReportFromJson(json)!;

    expect(_decode(json).keys, [
      'logs',
      ISpectMetadata.exportKey,
      ISpectBugReport.exportKey,
    ]);
    expect(_service.getMetadataFromJson(json)!['truncated'], isFalse);
    expect(report.whatHappened, whatHappened);
    expect(report.expected, expected);
    expect(report.createdAt, DateTime(2026, 1, 1, 12, 5));
    expect(report.from, DateTime(2026, 1, 1, 12));
    expect(
      [for (final step in report.steps) step.toJson()],
      [_step(1).toJson(), _step(2).toJson()],
    );
    expect(await _service.importFromJson(json), hasLength(2));
  });

  test('a report is written without metadata', () async {
    final json = await _service.exportToJson(
      _logs(1),
      includeMetadata: false,
      report: _report(),
    );

    expect(_decode(json).keys, ['logs', ISpectBugReport.exportKey]);
  });

  test('texts and steps are cut', () async {
    final json = await _service.exportToJson(
      const [],
      report: _report(
        whatHappened: 'word ' * 1000,
        steps: [for (var index = 0; index < 250; index++) _step(index)],
      ),
    );
    final report = _service.getReportFromJson(json)!;

    expect(report.whatHappened, hasLength(4000));
    expect(report.steps, hasLength(200));
    expect(report.steps.first.logId, 'step-50');
    expect(report.steps.last.logId, 'step-249');
  });

  test('secrets in the texts and steps are masked', () async {
    final json = await _service.exportToJson(
      const [],
      report: _report(
        whatHappened: 'I typed password=hunter2secret',
        steps: [_step(1, text: 'Opened /reset?token=abc123secretvalue')],
      ),
    );

    expect(json, isNot(contains('hunter2secret')));
    expect(json, isNot(contains('abc123secretvalue')));
    expect(_service.getReportFromJson(json)!.steps, hasLength(1));
  });

  for (final (name, padding, secret, fragments) in const [
    (
      'a JWT',
      1980,
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9'
          '.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIn0'
          '.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c',
      ['eyJhbGci', 'eyJzdWIi'],
    ),
    (
      'URL credentials',
      1988,
      'https://admin:s3cr3tpassw0rd@example.com',
      ['s3cr3t'],
    ),
  ]) {
    test('$name crossing the text cut is masked', () async {
      final text = '${'x ' * padding}$secret';

      final json = await _service.exportToJson(
        const [],
        report: _report(whatHappened: text, expected: text),
      );
      final report = _service.getReportFromJson(json)!;

      for (final fragment in fragments) {
        expect(json, isNot(contains(fragment)));
      }
      expect(report.whatHappened, startsWith('x x '));
      expect(report.whatHappened.length, lessThanOrEqualTo(4000));
      expect(report.expected.length, lessThanOrEqualTo(4000));
    });
  }

  for (final (name, limits) in const [
    (
      'byte',
      DiagnosticResourceLimits(
        maxCapturedValueBytes: 1024,
        maxLogRecordBytes: 4096,
        maxExportDocumentBytes: 4096,
      ),
    ),
    ('node', DiagnosticResourceLimits(maxExportNodes: 200)),
  ]) {
    test('a $name limit keeps the report and the newest logs', () async {
      final json = await LogsJsonService(
        resourceLimits: limits,
      ).exportToJson(_logs(100), report: _report(steps: [_step(1)]));
      final document = _decode(json);
      final messages = [
        for (final log in document['logs']! as List<Object?>)
          (log! as Map<String, Object?>)['message']! as String,
      ];
      final metadata =
          document[ISpectMetadata.exportKey]! as Map<String, Object?>;

      expect(messages, isNotEmpty);
      expect(messages.length, lessThan(100));
      expect(
        [for (final message in messages) message.split(' ').first],
        [
          for (var index = 100 - messages.length; index < 100; index++)
            'entry-$index',
        ],
      );
      expect(metadata['truncated'], isTrue);
      expect(metadata['exportedLogs'], messages.length);
      expect(_service.getReportFromJson(json)!.steps, hasLength(1));
      expect(
        utf8.encode(json).length,
        lessThanOrEqualTo(limits.maxExportDocumentBytes),
      );
    });
  }

  test('a tight limit drops the oldest steps first', () async {
    const limits = DiagnosticResourceLimits(
      maxCapturedValueBytes: 1024,
      maxLogRecordBytes: 2048,
      maxExportDocumentBytes: 4096,
    );

    final json = await const LogsJsonService(resourceLimits: limits)
        .exportToJson(
          const [],
          report: _report(
            steps: [for (var index = 0; index < 100; index++) _step(index)],
          ),
        );
    final steps = _service.getReportFromJson(json)!.steps;

    expect(steps, isNotEmpty);
    expect(steps.length, lessThan(100));
    expect(steps.last.logId, 'step-99');
    expect(_service.getMetadataFromJson(json)!['truncated'], isTrue);
  });

  test('texts replaced by the marker are reported as truncated', () async {
    const limits = DiagnosticResourceLimits(
      maxCapturedValueBytes: 4096,
      maxLogRecordBytes: 4096,
    );

    final json = await const LogsJsonService(resourceLimits: limits)
        .exportToJson(
          const [],
          report: _report(whatHappened: 'word ' * 500, expected: 'word ' * 500),
        );
    final report = _service.getReportFromJson(json)!;

    expect(report.whatHappened, LogExportOutput.truncatedMarker);
    expect(report.expected, LogExportOutput.truncatedMarker);
    expect(_service.getMetadataFromJson(json)!['truncated'], isTrue);
  });

  test('without a report there is no report field', () async {
    final json = await _service.exportToJson(_logs(1));

    expect(_decode(json).keys, ['logs', ISpectMetadata.exportKey]);
    expect(_service.getReportFromJson(json), isNull);
  });

  test('a malformed report is ignored and the logs are read', () async {
    final logs = _decode(await _service.exportToJson(_logs(2)))['logs'];
    final future = _report().toJson()..['version'] = 2;

    for (final block in <Object?>['text', <Object?>[], future]) {
      final json = jsonEncode({'logs': logs, 'report': block});

      expect(_service.getReportFromJson(json), isNull);
      expect(await _service.importFromJson(json), hasLength(2));
    }
  });

  test('a report before the logs is read', () async {
    final logs = _decode(await _service.exportToJson(_logs(2)))['logs'];
    final json = jsonEncode({'report': _report().toJson(), 'logs': logs});

    expect(_service.getReportFromJson(json), isNotNull);
    expect(await _service.importFromJson(json), hasLength(2));
  });
}
