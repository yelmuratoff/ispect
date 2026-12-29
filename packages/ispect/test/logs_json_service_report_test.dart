import 'dart:convert';
import 'dart:typed_data';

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

ISpectReportImage _image({List<int> body = const []}) {
  final bytes = Uint8List(33 + body.length)
    ..setAll(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    ..setAll(12, 'IHDR'.codeUnits)
    ..setAll(33, body);
  ByteData.sublistView(bytes)
    ..setUint32(8, 13)
    ..setUint32(16, 10)
    ..setUint32(20, 20);
  return ISpectReportImage.tryParse(bytes)!;
}

List<ISpectReplayFrame> _frames(int count, {int size = 300}) => [
  for (var index = 0; index < count; index++)
    ISpectReplayFrame(
      time: DateTime(2026, 1, 1, 12, 0, 0, index),
      image: _image(body: List.filled(size, index % 256)),
    ),
];

ISpectBugReport _pictureReport({
  ISpectReportImage? screenshot,
  List<ISpectReplayFrame> frames = const [],
  String whatHappened = 'The cart stayed empty',
}) => ISpectBugReport(
  whatHappened: whatHappened,
  expected: 'One item in the cart',
  createdAt: DateTime(2026, 1, 1, 12, 5),
  steps: [_step(1)],
  screenshot: screenshot,
  frames: frames,
);

void main() {
  test('pictures round-trip with their times', () async {
    final screenshot = _image(body: [1, 2, 3]);
    final frames = _frames(3);

    final json = await _service.exportToJson(
      _logs(1),
      report: _pictureReport(screenshot: screenshot, frames: frames),
    );
    final report = _service.getReportFromJson(json)!;

    expect(report.screenshot!.png, screenshot.png);
    expect(
      [for (final frame in report.frames) frame.time],
      [for (final frame in frames) frame.time],
    );
    expect(
      [for (final frame in report.frames) frame.image.png],
      [for (final frame in frames) frame.image.png],
    );
    expect(_service.getMetadataFromJson(json)!['truncated'], isFalse);
  });

  test('a report without pictures has the same bytes as before', () async {
    final json = await _service.exportToJson(
      const [],
      includeMetadata: false,
      report: _report(steps: [_step(1)]),
    );

    expect(
      json,
      '{"logs":[],"report":{"version":1,'
      '"createdAt":"2026-01-01T12:05:00.000",'
      '"from":"2026-01-01T12:00:00.000",'
      '"whatHappened":"The cart stayed '
      'empty","expected":"One item in the '
      'cart","steps":[{"logId":"step-1","time":"2026-01-01T12:00:01.000",'
      '"kind":"action","text":"Tapped button 1","isFailure":false}]}}',
    );
  });

  test('a tight limit keeps texts, the screenshot and new frames', () async {
    const limits = DiagnosticResourceLimits(
      maxCapturedValueBytes: 1024,
      maxLogRecordBytes: 2048,
      maxExportDocumentBytes: 8192,
    );
    final frames = _frames(10);

    final json = await const LogsJsonService(resourceLimits: limits)
        .exportToJson(
          _logs(100),
          report: _pictureReport(
            screenshot: _image(body: List.filled(300, 7)),
            frames: frames,
          ),
        );
    final report = _service.getReportFromJson(json)!;

    expect(report.whatHappened, 'The cart stayed empty');
    expect(report.steps, hasLength(1));
    expect(report.screenshot, isNotNull);
    expect(report.frames, isNotEmpty);
    expect(report.frames.length, lessThan(10));
    expect(
      [for (final frame in report.frames) frame.time],
      [for (final frame in frames.skip(10 - report.frames.length)) frame.time],
    );
    expect(_service.getMetadataFromJson(json)!['truncated'], isTrue);
    expect(utf8.encode(json).length, lessThanOrEqualTo(8192));
  });

  test('the node limit cuts frames', () async {
    const limits = DiagnosticResourceLimits(maxExportNodes: 200);

    final json = await const LogsJsonService(
      resourceLimits: limits,
    ).exportToJson(const [], report: _pictureReport(frames: _frames(100)));

    expect(
      _service.getReportFromJson(json)!.frames.length,
      inExclusiveRange(0, 100),
    );
    expect(_service.getMetadataFromJson(json)!['truncated'], isTrue);
  });

  test('a base64 text that looks like a token is not masked', () async {
    const token = 'AKIAIOSFODNN7EXAMPLE';
    final screenshot = _image(body: base64Decode(token));

    final json = await _service.exportToJson(
      const [],
      report: _pictureReport(
        screenshot: screenshot,
        whatHappened: 'I typed password=hunter2secret',
      ),
    );

    expect(json, contains(token));
    expect(json, isNot(contains('hunter2secret')));
    expect(_service.getReportFromJson(json)!.screenshot!.png, screenshot.png);
  });

  test('301 frames are cut to the newest 300', () async {
    final frames = _frames(301, size: 1);

    final json = await _service.exportToJson(
      const [],
      report: _pictureReport(frames: frames),
    );
    final written = _service.getReportFromJson(json)!.frames;

    expect(written, hasLength(300));
    expect(written.first.time, frames[1].time);
    expect(_service.getMetadataFromJson(json)!['truncated'], isTrue);
  });

  test('the constrained limits keep a readable file', () async {
    const limits = DiagnosticResourceLimits.constrained;
    const service = LogsJsonService(resourceLimits: limits);

    final json = await service.exportToJson(
      _logs(10),
      report: _pictureReport(frames: _frames(300, size: 9000)),
    );
    final report = service.getReportFromJson(json)!;

    expect(report.frames.length, inExclusiveRange(0, 300));
    expect(
      utf8.encode(json).length,
      lessThanOrEqualTo(limits.maxExportDocumentBytes),
    );
    expect(await service.importFromJson(json), hasLength(10));
  });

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

  ISpectBugReport changed(List<String> changes, {String? whatHappened}) =>
      ISpectBugReport(
        whatHappened: whatHappened ?? 'The cart stayed empty',
        expected: '',
        createdAt: DateTime(2026, 1, 1, 12, 5),
        steps: [_step(1)],
        activeChanges: changes,
      );

  test('active changes round-trip before the steps', () async {
    final json = await _service.exportToJson(
      const [],
      report: changed(['Text size: 200%', 'Theme: dark']),
    );
    final block = _decode(json)['report']! as Map<String, Object?>;

    expect(block['version'], 1);
    expect(block.keys.toList().sublist(block.length - 2), [
      'activeChanges',
      'steps',
    ]);
    expect(block['activeChanges'], ['Text size: 200%', 'Theme: dark']);
    expect(_service.getReportFromJson(json)!.activeChanges, [
      'Text size: 200%',
      'Theme: dark',
    ]);
  });

  test('a report without changes has no field for them', () async {
    final json = await _service.exportToJson(const [], report: changed([]));
    final block = _decode(json)['report']! as Map<String, Object?>;

    expect(block, isNot(contains('activeChanges')));
    expect(_service.getReportFromJson(json)!.activeChanges, isEmpty);
  });

  test('the first 50 changes are written, each cut at 200', () async {
    final json = await _service.exportToJson(
      const [],
      report: changed([
        'word ' * 100,
        for (var index = 1; index < 60; index++) 'Change $index',
      ]),
    );
    final changes = _service.getReportFromJson(json)!.activeChanges;

    expect(changes, hasLength(50));
    expect(changes.first, hasLength(200));
    expect(changes.last, 'Change 49');
  });

  test('changes are redacted before they are cut', () async {
    final json = await _service.exportToJson(
      const [],
      report: changed([
        'Login password=hunter2secret',
        '${'x ' * 90}https://admin:s3cr3tpassw0rd@example.com',
      ]),
    );

    expect(json, isNot(contains('hunter2secret')));
    expect(json, isNot(contains('s3cr3t')));
    expect(_service.getReportFromJson(json)!.activeChanges, hasLength(2));
  });

  test('a tight limit keeps the texts over the changes', () async {
    const limits = DiagnosticResourceLimits(
      maxCapturedValueBytes: 1024,
      maxLogRecordBytes: 2048,
      maxExportDocumentBytes: 8192,
    );

    final json = await const LogsJsonService(
      resourceLimits: limits,
    ).exportToJson(const [], report: changed(List.filled(50, 'word ' * 40)));
    final report = _service.getReportFromJson(json)!;

    expect(report.whatHappened, 'The cart stayed empty');
    expect(report.steps, hasLength(1));
    expect(report.activeChanges, isEmpty);
    expect(_service.getMetadataFromJson(json)!['truncated'], isTrue);
  });

  test('changes that are not text are left out on import', () {
    final block = changed([]).toJson();

    ISpectBugReport parse(Object? changes) =>
        ISpectBugReport.tryParse({...block, 'activeChanges': changes})!;

    expect(parse(['Theme: dark', 1, null, <String, Object?>{}]).activeChanges, [
      'Theme: dark',
    ]);
    expect(parse('Theme: dark').activeChanges, isEmpty);
    expect(parse(['x' * 300]).activeChanges.single, hasLength(200));
  });

  test('a report before the logs is read', () async {
    final logs = _decode(await _service.exportToJson(_logs(2)))['logs'];
    final json = jsonEncode({'report': _report().toJson(), 'logs': logs});

    expect(_service.getReportFromJson(json), isNotNull);
    expect(await _service.importFromJson(json), hasLength(2));
  });
}
