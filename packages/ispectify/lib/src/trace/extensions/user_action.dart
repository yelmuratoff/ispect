import 'package:ispectify/src/ispectify.dart';
import 'package:ispectify/src/models/data.dart';
import 'package:ispectify/src/models/diagnostic_capture_mode.dart';
import 'package:ispectify/src/models/log_type.dart';
import 'package:ispectify/src/trace/trace_category_ids.dart';
import 'package:ispectify/src/trace/trace_helpers.dart';
import 'package:ispectify/src/trace/trace_keys.dart';

final _developerId = RegExp(r'^[A-Za-z][A-Za-z0-9_.:/-]{0,63}$');
final _longDigitRun = RegExp(r'\d{4,}');

/// Returns [raw] when it looks like an identifier written by a developer.
///
/// Text with spaces, `@` or non-ASCII letters may be what a person typed or
/// read, so it yields null. A run of four or more digits becomes `{id}`.
String? safeElementId(String? raw) {
  final value = raw?.trim();
  if (value == null || !_developerId.hasMatch(value)) return null;
  return value.replaceAll(_longDigitRun, '{id}');
}

/// A change of the application's state reported by the platform.
enum AppLifecycleChange { background, foreground, memoryPressure }

/// Entries for what a person did with the application.
extension ISpectLoggerUserAction on ISpectLogger {
  /// Logs a tap or a long press.
  ///
  /// [gesture] is `tap` or `long-press`. [elementId] is kept only when
  /// [safeElementId] accepts it. Never pass a label or entered text.
  void userAction({
    required String widget,
    String? elementId,
    String? route,
    String gesture = 'tap',
    bool enabled = true,
    DateTime? time,
  }) {
    if (!isEnabled) return;
    final id = safeElementId(elementId);
    final verb = gesture == 'long-press' ? 'Long-pressed' : 'Tapped';
    _logUserEntry(
      ISpectLogType.userAction,
      [
        '$verb $widget',
        if (id != null) ' [$id]',
        if (!enabled) ' (disabled)',
      ].join(),
      time: time,
      meta: {
        'widget': widget,
        if (id != null) 'element-id': id,
        if (route != null) 'route': route,
        'gesture': gesture,
        'enabled': enabled,
      },
    );
  }

  /// Logs that the application changed its state.
  void appLifecycle(AppLifecycleChange change) {
    if (!isEnabled) return;
    _logUserEntry(
      ISpectLogType.appLifecycle,
      switch (change) {
        AppLifecycleChange.background => 'App went to background',
        AppLifecycleChange.foreground => 'App returned to foreground',
        AppLifecycleChange.memoryPressure => 'Memory pressure',
      },
    );
  }

  void _logUserEntry(
    ISpectLogType type,
    String message, {
    DateTime? time,
    Map<String, Object?>? meta,
  }) {
    safeTrace(
      this,
      () => ISpectLogData(
        message,
        time: time,
        key: type.key,
        logLevel: type.level,
        pen: options.penByKey(type.key),
        additionalData: <String, dynamic>{
          TraceKeys.category: TraceCategoryIds.user,
          if (meta != null) TraceKeys.meta: meta,
        },
        captureMode: DiagnosticCaptureMode.strict,
        resourceLimits: options.resourceLimits,
      ),
    );
  }
}
