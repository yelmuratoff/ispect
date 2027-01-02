import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';

/// Runs [process] on [message] at once when its content is short, and off the
/// UI isolate from the threshold of [policy]. Web yields before it runs, since
/// it has no isolates.
///
/// [process] must be a top-level or static function.
Future<R> processContent<M, R>(
  ComputeCallback<M, R> process,
  M message, {
  required int contentLength,
  required DiagnosticProcessingPolicy policy,
  required String debugLabel,
}) {
  if (contentLength < policy.backgroundProcessingThresholdBytes) {
    return Future.sync(() => process(message));
  }
  if (kIsWeb) return Future(() => process(message));
  return compute(process, message, debugLabel: debugLabel);
}
