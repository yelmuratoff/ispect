import 'package:ispectify/src/ispectify.dart';
import 'package:ispectify/src/models/data.dart';
import 'package:ispectify/src/models/diagnostic_capture_mode.dart';
import 'package:ispectify/src/models/log_type.dart';
import 'package:ispectify/src/redaction/constants/placeholders.dart';
import 'package:ispectify/src/redaction/redaction_toggle.dart';
import 'package:ispectify/src/trace/trace_category_ids.dart';
import 'package:ispectify/src/trace/trace_helpers.dart';
import 'package:ispectify/src/trace/trace_keys.dart';

/// The part of ISpect that changed the application.
enum AppChangeSource {
  networkRule('network-rule'),
  control('control'),
  display('display'),
  storage('storage'),
  link('link');

  const AppChangeSource(this.id);

  /// The value kept in the metadata of an entry.
  final String id;
}

/// Entries for what ISpect changed in the application.
extension ISpectLoggerAppChange on ISpectLogger {
  /// Logs a change. [message] passes the active redaction policy.
  ///
  /// Never put a stored value into [message].
  void appChange(String message, {required AppChangeSource source}) {
    if (!isEnabled) return;
    const type = ISpectLogType.appChange;
    safeTrace(
      this,
      () => ISpectLogData(
        _redacted(message),
        key: type.key,
        logLevel: type.level,
        pen: options.penByKey(type.key),
        additionalData: <String, dynamic>{
          TraceKeys.category: TraceCategoryIds.user,
          TraceKeys.meta: {'source': source.id},
        },
        captureMode: DiagnosticCaptureMode.strict,
        resourceLimits: options.resourceLimits,
      ),
    );
  }
}

String _redacted(String message) {
  if (!ISpectRedaction.enabled) return message;
  try {
    final redacted = ISpectRedaction.resolveService().redactForExport(message);
    return redacted is String ? redacted : defaultPlaceholder;
  } on Object {
    return defaultPlaceholder;
  }
}
