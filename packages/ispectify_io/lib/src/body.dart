import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ispectify/ispectify.dart';

/// Counts the bytes of one body and keeps a copy of a readable one.
final class IoBody {
  IoBody({required this.type, required this.limit, required bool keep})
      : _keeping = keep && isReadable(type);

  final ContentType? type;
  final int limit;

  final BytesBuilder _copy = BytesBuilder();
  bool _keeping;
  bool _overflowed = false;
  int _length = 0;

  int get length => _length;

  static bool isReadable(ContentType? type) {
    if (type == null) return false;
    return type.primaryType == 'text' ||
        _isJson(type) ||
        _isXml(type) ||
        _isForm(type);
  }

  static bool isEventStream(ContentType? type) =>
      type?.mimeType == 'text/event-stream';

  static bool _isJson(ContentType type) =>
      type.subType == 'json' || type.subType.endsWith('+json');

  static bool _isXml(ContentType type) =>
      type.subType == 'xml' || type.subType.endsWith('+xml');

  static bool _isForm(ContentType type) =>
      type.mimeType == 'application/x-www-form-urlencoded';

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

  /// The body as a loggable value, or `null` when only its size is recorded.
  Object? decode({
    required DiagnosticResourceLimits resourceLimits,
    required bool redactionActive,
  }) {
    final contentType = type;
    if (contentType == null) return null;
    if (_overflowed) return LogExportOutput.truncatedMarker;
    if (!_keeping || _length == 0) return null;
    try {
      final text = BoundedByteBody.decode(
        _copy.toBytes(),
        _encodingOf(contentType),
        resourceLimits: resourceLimits,
        redactionActive: redactionActive,
      );
      if (_isForm(contentType)) return Uri.splitQueryString(text);
      if (_isJson(contentType)) {
        return NetworkPayloadSanitizer.decodeJsonGracefully(
          text,
          resourceLimits: resourceLimits,
        );
      }
      return text;
    } on Object {
      return LogExportOutput.truncatedMarker;
    }
  }

  static Encoding _encodingOf(ContentType type) {
    final charset = type.charset;
    if (charset != null) {
      return Encoding.getByName(charset) ??
          (throw const FormatException('Unsupported charset'));
    }
    return _isJson(type) || _isXml(type) ? utf8 : latin1;
  }
}
