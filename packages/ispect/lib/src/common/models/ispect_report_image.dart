import 'dart:typed_data';

import 'package:ispectify/ispectify.dart' show kISpectEnabled;

/// A PNG picture that belongs to a bug report.
final class ISpectReportImage {
  ISpectReportImage._(this.png, this.width, this.height);

  /// The longest side a picture may have, in pixels.
  static const maxDimension = 4096;

  /// The most pixels a picture may have.
  static const maxPixels = 16777216;

  static const _signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  static const _headerType = [0x49, 0x48, 0x44, 0x52];
  static const _headerDataLength = 13;
  static const _minLength = 33;

  /// The encoded file.
  final Uint8List png;

  /// The width in pixels, as the header declares it.
  final int width;

  /// The height in pixels, as the header declares it.
  final int height;

  /// Reads the size from the header of [png] without decoding it.
  ///
  /// Returns null when [png] is not a PNG or is larger than the limits, and in
  /// builds without ISpect.
  static ISpectReportImage? tryParse(Uint8List png) {
    if (!kISpectEnabled || png.length < _minLength) return null;
    if (!_matches(png, 0, _signature) || !_matches(png, 12, _headerType)) {
      return null;
    }
    final header = ByteData.sublistView(png);
    if (header.getUint32(8) != _headerDataLength) return null;
    final width = header.getUint32(16);
    final height = header.getUint32(20);
    if (width == 0 ||
        height == 0 ||
        width > maxDimension ||
        height > maxDimension ||
        width * height > maxPixels) {
      return null;
    }
    return ISpectReportImage._(Uint8List.fromList(png), width, height);
  }

  static bool _matches(Uint8List bytes, int start, List<int> expected) {
    for (var index = 0; index < expected.length; index++) {
      if (bytes[start + index] != expected[index]) return false;
    }
    return true;
  }
}
