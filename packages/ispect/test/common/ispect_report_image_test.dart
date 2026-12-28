import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';

Uint8List _header({
  int width = 10,
  int height = 20,
  int dataLength = 13,
  String type = 'IHDR',
}) {
  final bytes = Uint8List(33)
    ..setAll(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    ..setAll(12, type.codeUnits);
  ByteData.sublistView(bytes)
    ..setUint32(8, dataLength)
    ..setUint32(16, width)
    ..setUint32(20, height);
  return bytes;
}

void main() {
  group('ISpectReportImage.tryParse', skip: !kISpectEnabled, () {
    test('reads the size from the header', () {
      final bytes = _header();

      final image = ISpectReportImage.tryParse(bytes)!;

      expect(image.width, 10);
      expect(image.height, 20);
      expect(image.png, bytes);
    });

    test('accepts the largest picture', () {
      expect(
        ISpectReportImage.tryParse(_header(width: 4096, height: 4096)),
        isNotNull,
      );
    });

    final rejected = <String, Uint8List>{
      'an empty file': Uint8List(0),
      'a truncated file': _header().sublist(0, 20),
      'a JPEG': Uint8List(64)..setAll(0, [0xFF, 0xD8, 0xFF, 0xE0]),
      'another first chunk': _header(type: 'IDAT'),
      'a header of another length': _header(dataLength: 12),
      'a width of 0': _header(width: 0),
      'a height of 0': _header(height: 0),
      'a width of 4097': _header(width: 4097),
      'a height of 4097': _header(height: 4097),
      '4096 by 4097': _header(width: 4096, height: 4097),
    };
    for (final MapEntry(key: name, value: bytes) in rejected.entries) {
      test('rejects $name', () {
        expect(ISpectReportImage.tryParse(bytes), isNull);
      });
    }
  });
}
