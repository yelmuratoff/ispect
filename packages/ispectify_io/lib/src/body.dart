import 'dart:io';
import 'dart:typed_data';

import 'package:ispectify/ispectify.dart';

/// Counts the bytes of one body and keeps a copy of a readable one.
final class IoBody {
  IoBody({required this.type, required this.limit, required bool keep})
      : _keeping = keep && CapturedBody.isReadable(type?.toString());

  final ContentType? type;
  final int limit;

  final BytesBuilder _copy = BytesBuilder();
  bool _keeping;
  bool _overflowed = false;
  int _length = 0;

  int get length => _length;

  static bool isEventStream(ContentType? type) =>
      type?.mimeType == 'text/event-stream';

  void add(List<int> chunk) {
    _length += chunk.length;
    if (!_keeping) return;
    if (_length > limit) {
      _keeping = false;
      _overflowed = true;
      _copy.clear();
      return;
    }
    _copy.add(chunk);
  }

  /// The copy for the log, sized [length] when the caller knows better.
  CapturedBody captured({int? length}) => CapturedBody(
        contentType: type?.toString(),
        length: length ?? _length,
        bytes: _keeping ? _copy.toBytes() : null,
        overflowed: _overflowed,
      );
}
