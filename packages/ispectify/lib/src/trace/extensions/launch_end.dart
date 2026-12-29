import 'package:ispectify/src/history/launch_end.dart';
import 'package:ispectify/src/ispectify.dart';
import 'package:ispectify/src/models/data.dart';
import 'package:ispectify/src/models/diagnostic_capture_mode.dart';
import 'package:ispectify/src/models/log_type.dart';
import 'package:ispectify/src/redaction/constants/placeholders.dart';
import 'package:ispectify/src/redaction/redaction_toggle.dart';
import 'package:ispectify/src/trace/trace_category_ids.dart';
import 'package:ispectify/src/trace/trace_helpers.dart';
import 'package:ispectify/src/trace/trace_keys.dart';

/// Entries for how an earlier launch of the application ended.
extension ISpectLoggerLaunchEnd on ISpectLogger {
  /// Logs the bad end of a launch. The message passes the active redaction
  /// policy.
  void launchEnd(LaunchEnd end) {
    if (!isEnabled) return;
    const type = ISpectLogType.launchEnd;
    safeTrace(
      this,
      () => ISpectLogData(
        _redacted(_messageOf(end)),
        key: type.key,
        logLevel: type.level,
        pen: options.penByKey(type.key),
        additionalData: <String, dynamic>{
          TraceKeys.category: TraceCategoryIds.user,
          TraceKeys.meta: {
            'kind': end.kind.id,
            'endedAt': end.endedAt.toUtc().toIso8601String(),
            if (end.launchId case final id?) 'launchId': id,
          },
        },
        captureMode: DiagnosticCaptureMode.strict,
        resourceLimits: options.resourceLimits,
      ),
    );
  }
}

String _messageOf(LaunchEnd end) {
  final message = switch (end.kind) {
    LaunchEndKind.notResponding => 'Last launch stopped responding (ANR)',
    LaunchEndKind.watchdog => 'Last launch was stopped by the system watchdog',
    LaunchEndKind.crash => 'Last launch crashed',
    LaunchEndKind.nativeCrash => 'Last launch crashed in native code',
    LaunchEndKind.lowMemory => 'Last launch was killed: low memory',
    LaunchEndKind.killed => 'Last launch was killed by the system',
  };
  final detail = end.detail;
  if (detail == null || detail.isEmpty) return message;
  return '$message${message.contains(':') ? ' - ' : ': '}$detail';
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
