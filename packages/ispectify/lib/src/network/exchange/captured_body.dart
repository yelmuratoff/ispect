import 'dart:convert';
import 'dart:typed_data';

import 'package:ispectify/ispectify.dart';

/// A copy of a body with its media type, for the log.
final class CapturedBody {
  /// Describes a body of [length] bytes. [bytes] is its copy, and [overflowed]
  /// tells that the body was too long to copy.
  const CapturedBody({
    required this.contentType,
    required this.length,
    this.bytes,
    this.overflowed = false,
  });

  /// The `Content-Type` value of the body.
  final String? contentType;

  /// The size of the body in bytes, negative when unknown.
  final int length;

  /// The copied bytes, `null` when only the size is recorded.
  final Uint8List? bytes;

  /// Whether the body was longer than the copy limit.
  final bool overflowed;

  /// Whether a body of [contentType] can be logged as text.
  static bool isReadable(String? contentType) =>
      _MediaType.parse(contentType)?.isReadable ?? false;

  /// The body as a loggable value, or `null` when only its size is recorded.
  Object? decode({
    required DiagnosticResourceLimits resourceLimits,
    required bool redactionActive,
  }) {
    final type = _MediaType.parse(contentType);
    if (type == null) return null;
    if (overflowed) return LogExportOutput.truncatedMarker;
    final copy = bytes;
    if (copy == null || copy.isEmpty || !type.isReadable) return null;
    try {
      final text = BoundedByteBody.decode(
        copy,
        type.encoding(),
        resourceLimits: resourceLimits,
        redactionActive: redactionActive,
      );
      if (type.isForm) return Uri.splitQueryString(text);
      if (type.isJson) {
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
}

final class _MediaType {
  const _MediaType(this.primaryType, this.subType, this.charset);

  final String primaryType;
  final String subType;
  final String? charset;

  static _MediaType? parse(String? value) {
    if (value == null) return null;
    final parts = value.split(';');
    final mimeType = parts.first.trim().toLowerCase();
    if (mimeType.isEmpty) return null;
    final slash = mimeType.indexOf('/');
    String? charset;
    for (final part in parts.skip(1)) {
      final equals = part.indexOf('=');
      if (equals < 0) continue;
      if (part.substring(0, equals).trim().toLowerCase() != 'charset') continue;
      final raw = part.substring(equals + 1).trim().replaceAll('"', '');
      if (raw.isNotEmpty) charset = raw.toLowerCase();
    }
    return slash < 0
        ? _MediaType(mimeType, '', charset)
        : _MediaType(
            mimeType.substring(0, slash).trim(),
            mimeType.substring(slash + 1).trim(),
            charset,
          );
  }

  bool get isJson => subType == 'json' || subType.endsWith('+json');

  bool get isXml => subType == 'xml' || subType.endsWith('+xml');

  bool get isForm =>
      primaryType == 'application' && subType == 'x-www-form-urlencoded';

  bool get isReadable => primaryType == 'text' || isJson || isXml || isForm;

  Encoding encoding() {
    final name = charset;
    if (name != null) {
      return Encoding.getByName(name) ??
          (throw const FormatException('Unsupported charset'));
    }
    return isJson || isXml ? utf8 : latin1;
  }
}
