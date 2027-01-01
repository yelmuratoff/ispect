import 'package:ispectify/src/ispectify.dart';
import 'package:ispectify/src/models/data.dart';
import 'package:ispectify/src/models/diagnostic_capture_mode.dart';
import 'package:ispectify/src/models/log_type.dart';
import 'package:ispectify/src/trace/trace_category_ids.dart';
import 'package:ispectify/src/trace/trace_helpers.dart';
import 'package:ispectify/src/trace/trace_keys.dart';

/// Entries for the moments a tester marked.
extension ISpectLoggerMark on ISpectLogger {
  static const _defaultNote = 'Marked moment';

  /// Logs that something worth a look happened now, and returns the entry.
  ///
  /// It becomes a step of the session. [note] and the name of the [screen] pass
  /// the active redaction policy. Returns null when the logger is off.
  ISpectLogData? mark({String? note, String? screen}) {
    if (!isEnabled) return null;
    const type = ISpectLogType.mark;
    final text = note?.trim() ?? '';
    ISpectLogData? entry;
    safeTrace(
      this,
      () => entry = ISpectLogData(
        redactTraceText(
          [
            if (text.isEmpty) _defaultNote else text,
            if (screen != null) '($screen)',
          ].join(' '),
        ),
        key: type.key,
        logLevel: type.level,
        pen: options.penByKey(type.key),
        additionalData: const <String, dynamic>{
          TraceKeys.category: TraceCategoryIds.user,
        },
        captureMode: DiagnosticCaptureMode.strict,
        resourceLimits: options.resourceLimits,
      ),
    );
    return entry;
  }
}
