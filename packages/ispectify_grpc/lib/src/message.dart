import 'package:ispectify/ispectify.dart';
import 'package:protobuf/protobuf.dart';

/// The proto3 JSON of a protobuf [message], or else the name of its type.
Object? grpcMessageData(
  Object? message, {
  required DiagnosticCaptureMode captureMode,
}) {
  if (message is GeneratedMessage) {
    try {
      return message.toProto3Json();
    } catch (_) {}
  }
  return describeRuntimeType(
    message,
    captureMode: captureMode,
    fallback: 'unknown type',
  );
}
