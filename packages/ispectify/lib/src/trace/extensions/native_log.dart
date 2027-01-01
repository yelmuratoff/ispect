import 'package:ispectify/src/ispectify.dart';
import 'package:ispectify/src/models/data.dart';
import 'package:ispectify/src/models/diagnostic_capture_mode.dart';
import 'package:ispectify/src/models/log_level.dart';
import 'package:ispectify/src/models/log_type.dart';
import 'package:ispectify/src/trace/trace_category_ids.dart';
import 'package:ispectify/src/trace/trace_helpers.dart';
import 'package:ispectify/src/trace/trace_keys.dart';

/// Entries for what native code of the application wrote to its log.
extension ISpectLoggerNativeLog on ISpectLogger {
  /// Logs a native entry. [source] is its tag, stream or subsystem. Both texts
  /// pass the active redaction policy, and the entry is never printed to the
  /// console.
  void nativeLog(
    String message, {
    required String source,
    required LogLevel level,
    DateTime? time,
  }) {
    if (!isEnabled) return;
    const type = ISpectLogType.nativeLog;
    safeTrace(
      this,
      () => ISpectLogData(
        message,
        key: type.key,
        time: time,
        logLevel: level,
        pen: options.penByKey(type.key),
        additionalData: <String, dynamic>{
          TraceKeys.category: TraceCategoryIds.user,
          TraceKeys.meta: {'source': redactTraceText(source)},
        },
        captureMode: DiagnosticCaptureMode.strict,
        resourceLimits: options.resourceLimits,
      ),
    );
  }
}
