import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/bug_report/services/session_file_loader.dart';

Uint8List _png({int padding = 0}) {
  final bytes = Uint8List(33 + padding)
    ..setAll(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    ..setAll(12, 'IHDR'.codeUnits);
  ByteData.sublistView(bytes)
    ..setUint32(8, 13)
    ..setUint32(16, 10)
    ..setUint32(20, 20);
  return bytes;
}

Map<String, Object?> _frame(int index) => {
  'time': DateTime(2026, 1, 1, 12, 0, 0, index).toIso8601String(),
  'png': base64Encode(_png()),
};

String _session(Map<String, Object?> pictures) => jsonEncode({
  'logs': <Object?>[],
  'report': {
    'version': 1,
    'createdAt': '2026-01-01T12:00:00.000',
    'from': null,
    'whatHappened': 'a',
    'expected': 'b',
    'steps': <Object?>[],
    ...pictures,
  },
});

void main() {
  group('loadSessionReport', skip: !kISpectEnabled, () {
    final large = _session({
      'screenshot': {'png': base64Encode(_png(padding: 512 * 1024))},
      'frames': [_frame(1)],
    });

    test('lets the app go on while it reads a large file', () async {
      var wentOn = false;
      Timer.run(() => wentOn = true);

      final report = await loadSessionReport(large);

      expect(wentOn, isTrue);
      expect(report!.screenshot!.png, _png(padding: 512 * 1024));
      expect(report.frames, hasLength(1));
    });

    test('returns null for content without a report', () async {
      expect(await loadSessionReport('{"logs":[]}'), isNull);
      expect(await loadSessionReport('not json'), isNull);
      expect(await loadSessionReport('x' * 512 * 1024), isNull);
    });
  });

  group('loadSessionFile pictures', skip: !kISpectEnabled, () {
    test('reads them', () async {
      final file = await loadSessionFile(
        _session({
          'screenshot': {'png': base64Encode(_png())},
          'frames': [_frame(1), _frame(2)],
        }),
      );

      expect(file.report!.screenshot!.png, _png());
      expect(file.report!.frames, hasLength(2));
      expect(file.skippedImages, 0);
    });

    final damaged = <String, Object?>{
      'not a string': 42,
      'not base64': '!!!',
      'not a PNG': base64Encode(List.filled(64, 1)),
      'longer than the budget': base64Encode(_png(padding: 6300000)),
    };
    for (final MapEntry(key: name, value: png) in damaged.entries) {
      test('leaves out a picture that is $name', () async {
        final file = await loadSessionFile(
          _session({
            'screenshot': {'png': png},
            'frames': [
              _frame(1),
              {..._frame(2), 'png': png},
            ],
          }),
        );

        expect(file.report!.whatHappened, 'a');
        expect(file.report!.screenshot, isNull);
        expect(file.report!.frames, hasLength(1));
        expect(file.skippedImages, 2);
      });
    }

    test('leaves out frames without a readable time or shape', () async {
      final file = await loadSessionFile(
        _session({
          'screenshot': 'text',
          'frames': [
            'text',
            {..._frame(1), 'time': 'yesterday'},
            _frame(2),
          ],
        }),
      );

      expect(file.report!.frames, hasLength(1));
      expect(file.skippedImages, 3);
    });

    test('reads the newest 300 frames', () async {
      final file = await loadSessionFile(
        _session({
          'frames': [for (var index = 0; index < 301; index++) _frame(index)],
        }),
      );

      expect(file.report!.frames, hasLength(300));
      expect(file.report!.frames.first.time, DateTime(2026, 1, 1, 12, 0, 0, 1));
      expect(file.skippedImages, 1);
    });

    test('keeps the report when frames is a string', () async {
      final file = await loadSessionFile(_session({'frames': 'text'}));

      expect(file.report!.whatHappened, 'a');
      expect(file.report!.frames, isEmpty);
      expect(file.skippedImages, 1);
    });
  });
}
