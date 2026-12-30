/// ISpect logs as Sentry breadcrumbs, and optionally as Sentry events.
///
/// ```dart
/// await SentryFlutter.init((options) => options.dsn = dsn);
/// logger.addObserver(ISpectSentryObserver());
/// ```
///
/// Pass `reportErrors: true` only if Sentry does not already receive the errors
/// that ISpect logs, or they are reported twice.
library;

import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Sends ISpect logs to Sentry.
///
/// A breadcrumb holds the log key, the level and the message, and no payload.
class ISpectSentryObserver extends ISpectObserver {
  ISpectSentryObserver({
    Hub? hub,
    this.minLevel = LogLevel.info,
    this.reportErrors = false,
    this.onFailure,
  }) : _hub = hub ?? HubAdapter();

  static const _sending = #ispectSentrySending;

  final Hub _hub;

  /// The least severe level that becomes a breadcrumb.
  final LogLevel minLevel;

  /// Whether errors and exceptions are also sent as events.
  final bool reportErrors;

  /// Called when Sentry fails. What it logs is not sent to Sentry.
  final void Function(Object error, StackTrace stackTrace)? onFailure;

  @override
  void onLog(ISpectLogData data) => _forward(data, report: false);

  @override
  void onError(ISpectLogData data) => _forward(data, report: reportErrors);

  @override
  void onException(ISpectLogData data) => _forward(data, report: reportErrors);

  void _forward(ISpectLogData data, {required bool report}) {
    if (!kISpectEnabled || Zone.current[_sending] == true) return;
    final level = data.logLevel ?? LogLevel.info;
    final breadcrumb = level.index <= minLevel.index;
    if (!breadcrumb && !report) return;

    runZoned(
      () =>
          unawaited(_send(data, level, breadcrumb: breadcrumb, report: report)),
      zoneValues: {_sending: true},
    );
  }

  Future<void> _send(
    ISpectLogData data,
    LogLevel level, {
    required bool breadcrumb,
    required bool report,
  }) async {
    try {
      if (breadcrumb) {
        await _hub.addBreadcrumb(
          Breadcrumb(
            message: data.message,
            category: data.key,
            level: _sentryLevel(level),
            timestamp: data.time.toUtc(),
          ),
        );
      }
      if (report) {
        await _hub.captureException(
          data.exception ?? data.error ?? data.message ?? data.key,
          stackTrace: data.stackTrace,
        );
      }
    } on Object catch (error, stackTrace) {
      await null;
      onFailure?.call(error, stackTrace);
    }
  }

  SentryLevel _sentryLevel(LogLevel level) => switch (level) {
    LogLevel.critical => SentryLevel.fatal,
    LogLevel.error => SentryLevel.error,
    LogLevel.warning => SentryLevel.warning,
    LogLevel.info => SentryLevel.info,
    LogLevel.debug || LogLevel.verbose => SentryLevel.debug,
  };
}
