/// ISpect logs in Crashlytics, and optionally as non-fatal errors.
///
/// ```dart
/// await Firebase.initializeApp();
/// logger.addObserver(ISpectCrashlyticsObserver());
/// ```
///
/// Pass `reportErrors: true` only if Crashlytics does not already receive the
/// errors that ISpect logs, or they are reported twice.
library;

import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:ispect/ispect.dart';

/// The part of Crashlytics that the observer uses.
abstract interface class ISpectCrashlytics {
  /// Adds a line to the next crash report.
  Future<void> log(String message);

  /// Sends a non-fatal error.
  Future<void> recordError(Object error, StackTrace? stackTrace);
}

/// [ISpectCrashlytics] backed by [FirebaseCrashlytics].
final class ISpectFirebaseCrashlytics implements ISpectCrashlytics {
  const ISpectFirebaseCrashlytics();

  @override
  Future<void> log(String message) => FirebaseCrashlytics.instance.log(message);

  @override
  Future<void> recordError(Object error, StackTrace? stackTrace) =>
      FirebaseCrashlytics.instance.recordError(
        error,
        stackTrace,
        printDetails: false,
      );
}

/// Sends ISpect logs to Crashlytics.
///
/// A line holds the log key, the level and the message, and no payload.
class ISpectCrashlyticsObserver extends ISpectObserver {
  ISpectCrashlyticsObserver({
    this.crashlytics = const ISpectFirebaseCrashlytics(),
    this.minLevel = LogLevel.info,
    this.reportErrors = false,
    this.onFailure,
  });

  static const _sending = #ispectCrashlyticsSending;

  /// Where the lines and errors go.
  final ISpectCrashlytics crashlytics;

  /// The least severe level that is added to a crash report.
  final LogLevel minLevel;

  /// Whether errors and exceptions are also sent as non-fatal errors.
  final bool reportErrors;

  /// Called when Crashlytics fails. What it logs is not sent to Crashlytics.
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
    final line = level.index <= minLevel.index;
    if (!line && !report) return;

    runZoned(
      () => unawaited(_send(data, level, line: line, report: report)),
      zoneValues: {_sending: true},
    );
  }

  Future<void> _send(
    ISpectLogData data,
    LogLevel level, {
    required bool line,
    required bool report,
  }) async {
    try {
      if (line) {
        await crashlytics.log(
          '[${level.name}] ${data.key}: ${data.message ?? ''}',
        );
      }
      if (report) {
        await crashlytics.recordError(
          data.exception ?? data.error ?? data.message ?? '${data.key}',
          data.stackTrace,
        );
      }
    } on Object catch (error, stackTrace) {
      await null;
      onFailure?.call(error, stackTrace);
    }
  }
}
