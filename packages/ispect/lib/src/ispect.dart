import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ispect/src/common/controllers/ispect_scope.dart';
import 'package:ispect/src/common/errors/ispect_scope_not_found_error.dart';
import 'package:ispect/src/common/extensions/init.dart';
import 'package:ispect/src/common/observers/route_observer.dart';
import 'package:ispect/src/common/services/error_handler_options.dart';
import 'package:ispect/src/common/services/error_handler_service.dart';
import 'package:ispect/src/common/utils/logs_file/factory/logs_file_factory.dart';
import 'package:ispect/src/features/bug_report/services/bug_report_hosts.dart';
import 'package:ispectify/ispectify.dart';
import 'package:material_ui/material_ui.dart';

/// The main entry point for initializing and managing logging/error handling.
final class ISpect {
  const ISpect._();

  static ISpectLogger? _logger;
  static bool _isInitialized = false;
  static bool _shareCleanupCompleted = false;
  static Future<void>? _shareCleanupFuture;
  static Future<void>? _disposeFuture;
  static ErrorHandlerService? _errorHandler;
  static ({bool enabled, RedactionService service})? _redactionBeforeRun;
  static final Map<ISpectLogger, Future<(Object, StackTrace)?>> _retirements =
      Map<ISpectLogger, Future<(Object, StackTrace)?>>.identity();
  static final NetworkSenderRegistry _senders = NetworkSenderRegistry();
  static StreamSubscription<void>? _rulesSubscription;
  static Map<String, String> _enabledRules = const {};

  /// Returns the global logger instance.
  ///
  /// Lazily creates a default [ISpectLogger] on first access so call-sites
  /// built before [run]/[initialize] (early DI wiring, hot-restart, tests)
  /// don't crash. The returned instance is fully functional but unconfigured -
  /// it has no access to the options or error handler that [run] would set
  /// up. UI integration (panel, observers) requires [run]/[initialize] to be
  /// called explicitly; the lazy fallback only keeps logging usable.
  ///
  /// When `kISpectEnabled` is `false` (default in release builds), the lazy
  /// instance is created disabled - it retains no history and emits no console
  /// output, so logging through it is a no-op. This keeps diagnostics from
  /// accumulating in memory in production builds where ISpect is gated off.
  static ISpectLogger get logger {
    if (_logger == null) {
      if (kISpectEnabled) _scheduleShareCleanup();
      _logger = kISpectEnabled
          ? ISpectLogger()
          : ISpectLogger(options: ISpectLoggerOptions(enabled: false));
    }
    return _logger!;
  }

  /// Returns the current logger without lazily creating a fallback.
  ///
  /// Lifecycle integrations should use this accessor when capture must remain
  /// inactive before initialization or after [dispose].
  static ISpectLogger? get loggerIfInitialized {
    if (!_isInitialized || _disposeFuture != null) return null;
    return _logger;
  }

  /// Initializes the logger instance once.
  /// Returns `true` if initialization was successful.
  ///
  /// With [force], replacing a different logger starts retiring the previous
  /// instance. [dispose] joins every retirement and surfaces flush failures.
  ///
  /// When `kISpectEnabled` is `false`, this method does nothing and returns false.
  static bool initialize(ISpectLogger logger, {bool force = false}) =>
      _initialize(logger, force: force);

  static bool _initialize(
    ISpectLogger logger, {
    required bool force,
    bool retirePrevious = true,
  }) {
    if (!kISpectEnabled || _disposeFuture != null || logger.isDisposed) {
      return false;
    }

    _scheduleShareCleanup(retryAfterFailure: true);
    if (_isInitialized && !force) return false;
    final previousLogger = _logger;
    _logger = logger;
    _isInitialized = true;
    ISpectServiceExtensions.register(() => loggerIfInitialized);
    _watchNetworkRules();
    if (retirePrevious &&
        previousLogger != null &&
        !identical(previousLogger, logger)) {
      _retireLogger(previousLogger);
    }
    logger.info('🚀 ISpect: Successfully initialized.');
    _logRules('on', _enabledRules.values);
    return true;
  }

  static void _watchNetworkRules() {
    _enabledRules = _readEnabledRules();
    _rulesSubscription ??= ISpectNetworkRules.shared.changes.listen(
      (_) => _logRuleChanges(),
    );
  }

  static Map<String, String> _readEnabledRules() => {
    for (final rule in ISpectNetworkRules.shared.rules)
      if (rule.enabled) rule.id: rule.name,
  };

  static void _logRuleChanges() {
    final previous = _enabledRules;
    final current = _enabledRules = _readEnabledRules();
    final turnedOn = [
      for (final MapEntry(:key, :value) in current.entries)
        if (!previous.containsKey(key)) value,
    ];
    final turnedOff = [
      for (final MapEntry(:key, :value) in previous.entries)
        if (!current.containsKey(key)) value,
    ];
    _logRules('on', turnedOn);
    _logRules('off', turnedOff);
  }

  static void _logRules(String state, Iterable<String> names) {
    if (names.isEmpty) return;
    _logger?.appChange(
      'ISpect network rule $state: ${names.join(', ')}',
      source: AppChangeSource.networkRule,
    );
  }

  static void _retireLogger(ISpectLogger logger) {
    _retirements.putIfAbsent(
      logger,
      () => logger.dispose().then<(Object, StackTrace)?>(
        (_) => null,
        onError: (Object error, StackTrace stackTrace) => (error, stackTrace),
      ),
    );
  }

  static void _scheduleShareCleanup({bool retryAfterFailure = false}) {
    if (!kISpectEnabled || _shareCleanupCompleted) return;

    final pending = _shareCleanupFuture;
    if (pending != null) {
      if (retryAfterFailure) {
        unawaited(
          pending.then<void>(
            (_) {},
            onError: (Object _, StackTrace __) {
              if (identical(_shareCleanupFuture, pending)) {
                _shareCleanupFuture = null;
              }
              _scheduleShareCleanup();
            },
          ),
        );
      }
      return;
    }

    late final Future<void> cleanup;
    cleanup = Future<void>(LogsFileFactory.cleanupStaleShareFiles);
    _shareCleanupFuture = cleanup;
    unawaited(
      cleanup.then<void>(
        (_) {
          _shareCleanupCompleted = true;
          if (identical(_shareCleanupFuture, cleanup)) {
            _shareCleanupFuture = null;
          }
        },
        onError: (Object _, StackTrace __) {
          if (identical(_shareCleanupFuture, cleanup)) {
            _shareCleanupFuture = null;
          }
        },
      ),
    );
  }

  /// Clients registered for request replay/compose (the in-app HTTP composer).
  ///
  /// Empty unless the app opts in via [registerSender]; the composer UI hides
  /// itself when this is empty.
  static List<NetworkRequestSender> get senders => _senders.senders;

  /// Registers a client so the composer can send through it, reusing its base
  /// URL, auth interceptors, and retries.
  ///
  /// A sender with the same id replaces the previous one. No-op when
  /// `kISpectEnabled` is `false`, so production builds neither retain the
  /// client nor expose request sending.
  static void registerSender(NetworkRequestSender sender) {
    if (!kISpectEnabled) return;
    _senders.register(sender);
  }

  /// Removes a client previously passed to [registerSender] by its id.
  static void unregisterSender(String id) => _senders.unregister(id);

  /// Opens the bug report form of the mounted `ISpectBuilder`, from any place.
  ///
  /// With [about], the report is about that failed log, and the time window
  /// widens to reach it. A log that is not a failure is not attached. While the
  /// form is open, no second form is opened.
  ///
  /// Returns false, and does nothing, when `kISpectEnabled` is `false`, ISpect
  /// is turned off, no `ISpectBuilder` is mounted or a report is being sent.
  /// Call it from a callback, not during a build.
  static bool openBugReport({ISpectLogData? about}) {
    if (!kISpectEnabled) return false;
    return BugReportHosts.open(about);
  }

  /// Marks this moment for the next bug report, from any place.
  ///
  /// The moment becomes a step of the session with the screen that was open and
  /// [note]. The report carries it with a masked picture of the screen, and its
  /// time window widens to reach it. The ten newest moments are kept until a
  /// report with them leaves the form.
  ///
  /// Returns false, and does nothing, when `kISpectEnabled` is `false`, ISpect
  /// is turned off or no `ISpectBuilder` is mounted.
  static bool markMoment({String? note}) {
    if (!kISpectEnabled) return false;
    return BugReportHosts.mark(note);
  }

  /// Disposes current ISpect state (useful for testing or hot restart).
  ///
  /// Concurrent calls join the same operation. Await completion before
  /// initializing or running ISpect again.
  ///
  /// Network rules are forgotten, but pinned ones stay saved. Call
  /// `ISpectNetworkRules.shared.restorePinned` again to bring them back.
  static Future<void> dispose() {
    final pending = _disposeFuture;
    if (pending != null) return pending;

    final completer = Completer<void>();
    final operation = completer.future;
    _disposeFuture = operation;
    void clearPending() {
      if (identical(_disposeFuture, operation)) {
        _disposeFuture = null;
      }
    }

    late final Future<void> lifecycle;
    try {
      lifecycle = _disposeLifecycle();
    } catch (error, stackTrace) {
      clearPending();
      completer.completeError(error, stackTrace);
      return operation;
    }
    unawaited(
      lifecycle.then<void>(
        (_) {
          clearPending();
          completer.complete();
        },
        onError: (Object error, StackTrace stackTrace) {
          clearPending();
          completer.completeError(error, stackTrace);
        },
      ),
    );
    return operation;
  }

  static Future<void> _disposeLifecycle() async {
    final errorHandler = _errorHandler;
    final logger = _logger;
    final retirements = _retirements.values.toList(growable: false);
    _retirements.clear();
    _errorHandler = null;
    unawaited(_rulesSubscription?.cancel());
    _rulesSubscription = null;
    ISpectNetworkRules.shared.unload();

    (Object, StackTrace)? firstFailure;
    try {
      try {
        errorHandler?.dispose();
      } catch (error, stackTrace) {
        firstFailure = (error, stackTrace);
      }
      try {
        await logger?.dispose();
      } catch (error, stackTrace) {
        firstFailure ??= (error, stackTrace);
      }
      for (final retirement in retirements) {
        final failure = await retirement;
        firstFailure ??= failure;
      }
    } finally {
      _restoreRedactionOverride();
      _isInitialized = false;
      _logger = null;
      _senders.clear();
      ISpectNavigatorObserver.resetCurrent();
    }

    final failure = firstFailure;
    if (failure != null) {
      Error.throwWithStackTrace(failure.$1, failure.$2);
    }
  }

  /// Reads the nearest [ISpectScopeModel] from the widget tree.
  ///
  /// Throws an [ISpectScopeNotFoundError] if no `ISpectScopeController` is an
  /// ancestor - ensure `ISpectBuilder` wraps the widget that uses this context.
  static ISpectScopeModel read(BuildContext context) {
    final inherited = context
        .dependOnInheritedWidgetOfExactType<ISpectScopeController>();
    if (inherited == null || inherited.notifier == null) {
      throw ISpectScopeNotFoundError();
    }
    return inherited.notifier!;
  }

  /// Like [read] but returns `null` instead of throwing when no
  /// `ISpectScopeController` is an ancestor. Use for context-derived defaults
  /// (e.g. resolving ISpect's own brightness) that must stay safe outside the
  /// scope, such as in tests or detached overlays.
  static ISpectScopeModel? maybeRead(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ISpectScopeController>()
      ?.notifier;

  /// Runs the app with centralized logging and error capture.
  ///
  /// If [logger] is not provided, creates a default Flutter logger automatically
  /// using [ISpectFlutter.init()].
  ///
  /// When `kISpectEnabled` is `false` (default), this method simply calls
  /// the callback without any ISpect initialization, enabling tree-shaking.
  ///
  /// Perform binding setup (`WidgetsFlutterBinding.ensureInitialized()`) inside
  /// [callback] or [onInit] rather than before calling [run]: both run in the
  /// guarded zone, so initializing the binding outside it causes a Flutter
  /// "Zone mismatch" warning and can drop errors from the installed handlers.
  ///
  /// ### Example (Simple):
  /// ```dart
  /// ISpect.run(() => runApp(MyApp()));
  /// ```
  ///
  /// ### Example (Custom Logger):
  /// ```dart
  /// final customLogger = ISpectFlutter.init(
  ///   options: ISpectLoggerOptions(...),
  /// );
  /// ISpect.run(() => runApp(MyApp()), logger: customLogger);
  /// ```
  ///
  /// ### Build Commands:
  /// ```bash
  /// # Development (ISpect enabled)
  /// flutter run --dart-define=ISPECT_ENABLED=true
  ///
  /// # Production (ISpect removed via tree-shaking)
  /// flutter build apk
  /// ```
  ///
  /// Pass [redactionEnabled] or [redactionService] to override the global
  /// redaction policy for this run. [dispose] restores the policy that was
  /// active before [run]. Set [redactionEnabled] to `false` only for builds
  /// that genuinely need raw payloads.
  static void run<T>(
    T Function() callback, {
    ISpectLogger? logger,
    VoidCallback? onInit,
    VoidCallback? onInitialized,
    void Function(Object, StackTrace)? onZonedError,
    bool isPrintLoggingEnabled = !kReleaseMode,
    bool isFlutterPrintEnabled = true,
    bool isZoneErrorHandlingEnabled = true,
    void Function(Object, StackTrace)? onPlatformDispatcherError,
    void Function(FlutterErrorDetails, StackTrace?)? onFlutterError,
    void Function(FlutterErrorDetails, StackTrace?)? onPresentError,
    void Function(Object error, StackTrace? stack)? onUncaughtError,
    ISpectErrorHandlerOptions options = const ISpectErrorHandlerOptions(),
    List<String> filters = const [],
    bool? redactionEnabled,
    RedactionService? redactionService,
  }) {
    if (!kISpectEnabled) {
      callback();
      return;
    }
    if (_disposeFuture != null) {
      throw StateError(
        'Cannot run ISpect while disposal is in progress. '
        'Await ISpect.dispose() before starting a new run.',
      );
    }

    final effectiveLogger = logger ?? ISpectFlutter.init();
    if (effectiveLogger.isDisposed) {
      throw StateError('Cannot run ISpect with a disposed logger.');
    }
    final previousLogger = _logger;
    if (previousLogger != null && !identical(previousLogger, effectiveLogger)) {
      _retireLogger(previousLogger);
    }
    _restoreRedactionOverride();
    if (redactionEnabled != null || redactionService != null) {
      _redactionBeforeRun = (
        enabled: ISpectRedaction.enabled,
        service: ISpectRedaction.service,
      );
      ISpectRedaction.configure(
        enabled: redactionEnabled,
        service: redactionService,
      );
    }

    final initialized = _initialize(
      effectiveLogger,
      force: true,
      retirePrevious: false,
    );
    if (!initialized) {
      throw StateError('ISpect initialization failed.');
    }
    _errorHandler?.dispose();
    _errorHandler = ErrorHandlerService(
      logger: effectiveLogger,
      filters: filters,
    );

    _errorHandler!.setupErrorHandling(
      options: options,
      onPlatformDispatcherError: onPlatformDispatcherError,
      onFlutterError: onFlutterError,
      onPresentError: onPresentError,
      onUncaughtError: onUncaughtError,
    );

    // Run init/app/post-init inside the guarded zone so that binding setup
    // (e.g. `WidgetsFlutterBinding.ensureInitialized()`) and `runApp` share the
    // same zone - mixing zones triggers Flutter's "Zone mismatch" warning and
    // can drop errors from the handlers installed above.
    void bootstrap() {
      onInit?.call();
      callback();
      onInitialized?.call();
    }

    if (isZoneErrorHandlingEnabled) {
      _runInZone(
        bootstrap,
        onZonedError: onZonedError,
        isPrintLoggingEnabled: isPrintLoggingEnabled,
        isFlutterPrintEnabled: isFlutterPrintEnabled,
        onUncaughtError: onUncaughtError,
        isUncaughtErrorsHandlingEnabled:
            options.isUncaughtErrorsHandlingEnabled,
      );
    } else {
      bootstrap();
    }
  }

  static void _runInZone<T>(
    T Function() callback, {
    required bool isPrintLoggingEnabled,
    required bool isFlutterPrintEnabled,
    required bool isUncaughtErrorsHandlingEnabled,
    void Function(Object, StackTrace)? onZonedError,
    void Function(Object error, StackTrace? stack)? onUncaughtError,
  }) {
    final parentZone = Zone.current;
    runZonedGuarded(
      callback,
      (error, stackTrace) {
        final errorHandler = _errorHandler;
        if (errorHandler != null) {
          errorHandler.handleZoneError(
            error,
            stackTrace,
            onZonedError: onZonedError,
            onUncaughtError: onUncaughtError,
            isUncaughtErrorsHandlingEnabled: isUncaughtErrorsHandlingEnabled,
          );
        } else {
          parentZone.handleUncaughtError(error, stackTrace);
        }
      },
      zoneSpecification: ZoneSpecification(
        print: (parent, zoneDelegate, zone, line) {
          final errorHandler = _errorHandler;
          if (errorHandler != null) {
            errorHandler.handleZonePrint(
              parent,
              zoneDelegate,
              zone,
              line,
              isPrintLoggingEnabled: isPrintLoggingEnabled,
              isFlutterPrintEnabled: isFlutterPrintEnabled,
            );
          } else {
            zoneDelegate.print(parent, line);
          }
        },
      ),
    );
  }

  static void _restoreRedactionOverride() {
    final previous = _redactionBeforeRun;
    if (previous == null) return;
    ISpectRedaction.configure(
      enabled: previous.enabled,
      service: previous.service,
    );
    _redactionBeforeRun = null;
  }
}
