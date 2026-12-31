import 'dart:convert';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/observers/route_extension.dart';
import 'package:ispect/src/common/observers/route_sanitizer.dart';
import 'package:ispect/src/common/observers/transition.dart';
import 'package:material_ui/material_ui.dart';

/// A custom `NavigatorObserver` for logging navigation events.
///
/// This observer logs page transitions, modals, gestures, and other navigation events.
/// It provides callbacks for external listeners and allows filtering of specific event types.
class ISpectNavigatorObserver extends NavigatorObserver {
  /// Creates an instance of `ISpectNavigatorObserver`.
  ///
  /// - `isLogGestures`: Whether to log user gestures.
  /// - `isLogPages`: Whether to log page navigations.
  /// - `isLogModals`: Whether to log modal transitions.
  /// - `isLogOtherTypes`: Whether to log other navigation types.
  ISpectNavigatorObserver({
    this.isLogGestures = false,
    this.isLogPages = true,
    this.isLogModals = false,
    this.isLogOtherTypes = true,
    this.isLogInternalRoutes = false,
    this.onPush,
    this.onReplace,
    this.onPop,
    this.onRemove,
    this.onStartUserGesture,
    this.onStopUserGesture,
    this.maxTransitions = 200,
    this.enableArgumentRedaction = true,
  });

  /// The most recently installed `ISpectNavigatorObserver`.
  ///
  /// Populated by [observers] when ISpect is enabled. Lets `ISpectBuilder`
  /// auto-wire the route observer for the navigation drill-down screen
  /// without requiring callers to pass the same instance into both
  /// `MaterialApp.navigatorObservers` and `ISpectOptions.observer`.
  ///
  /// Always `null` in builds where `kISpectEnabled` is `false`.
  static ISpectNavigatorObserver? get current => _current;
  static ISpectNavigatorObserver? _current;

  /// Resets the [current] slot. Intended for `ISpect.dispose()` and tests.
  static void resetCurrent() => _current = null;

  /// Returns a list of navigator observers for use in MaterialApp.
  ///
  /// When `kISpectEnabled` is `true`, includes the ISpect observer and
  /// publishes it via [current] so `ISpectBuilder.wrap` can pick it up
  /// without explicit `ISpectOptions.observer` wiring. Repeated calls reuse
  /// the auto-created singleton.
  ///
  /// When `kISpectEnabled` is `false`, returns only [additional] observers
  /// and never touches [current].
  ///
  /// Simple usage:
  /// ```dart
  /// MaterialApp(
  ///   navigatorObservers: ISpectNavigatorObserver.observers(),
  ///   builder: (_, child) => ISpectBuilder.wrap(child: child!),
  /// )
  /// ```
  ///
  /// With full customization:
  /// ```dart
  /// MaterialApp(
  ///   navigatorObservers: ISpectNavigatorObserver.observers(
  ///     observer: ISpectNavigatorObserver(
  ///       onPush: (route, prev) => print('pushed'),
  ///       onPop: (route, prev) => print('popped'),
  ///       isLogGestures: true,
  ///     ),
  ///     additional: [AnalyticsObserver()],
  ///   ),
  /// )
  /// ```
  static List<NavigatorObserver> observers({
    ISpectNavigatorObserver? observer,
    List<NavigatorObserver> additional = const [],
  }) {
    if (!kISpectEnabled) return additional;

    final effective = observer ?? _current ?? ISpectNavigatorObserver();
    _current = effective;

    return [effective, ...additional];
  }

  /// Observers for one nested navigator, such as a shell route.
  ///
  /// Each call returns a new observer that reports to [parent], or to [current].
  static List<NavigatorObserver> nested({
    ISpectNavigatorObserver? parent,
    List<NavigatorObserver> additional = const [],
  }) {
    if (!kISpectEnabled) return additional;

    return [_NestedNavigatorObserver(parent), ...additional];
  }

  (
    TransitionType,
    WeakReference<Route<dynamic>>?,
    WeakReference<Route<dynamic>>?,
  )?
  _lastEvent;

  final int maxTransitions;
  final List<RouteTransition> _transitions = [];

  /// Maps Route → stable correlationId so push/pop/replace/remove share one ID.
  final Expando<String> _routeCorrelationIds = Expando<String>('route_corr_id');

  List<RouteTransition> get transitions => List.unmodifiable(_transitions);

  /// Stores an externally constructed transition after applying the same
  /// route-name and argument minimization used by Navigator callbacks.
  void addTransition(RouteTransition transition) {
    if (!_captureEnabled) return;
    _storeTransition(_sanitizeExternalTransition(transition));
  }

  void _storeTransition(RouteTransition transition) {
    if (!_captureEnabled) return;
    _transitions.add(transition);
    if (_transitions.length > maxTransitions) {
      _transitions.removeAt(0);
    }
  }

  DiagnosticResourceLimits get _resourceLimits =>
      _captureLogger?.options.resourceLimits ??
      DiagnosticResourceLimits.balanced;

  RouteTransition _sanitizeExternalTransition(RouteTransition transition) {
    RouteMetadata? sanitizeMetadata(RouteMetadata? metadata) => metadata == null
        ? null
        : RouteMetadata(
            name: sanitizeRouteDiagnosticName(
              metadata.name,
              resourceLimits: _resourceLimits,
            ),
            routeType: sanitizeRouteDiagnosticText(
              metadata.routeType,
              resourceLimits: _resourceLimits,
            ),
          );

    return RouteTransition(
      id: sanitizeRouteDiagnosticText(
        transition.id,
        resourceLimits: _resourceLimits,
      ),
      from: sanitizeMetadata(transition.from),
      to: sanitizeMetadata(transition.to),
      type: transition.type,
      timestamp: transition.timestamp,
      arguments: _storedRouteArguments(transition.arguments),
    );
  }

  final bool isLogGestures;
  final bool isLogPages;
  final bool isLogModals;
  final bool isLogOtherTypes;

  final bool isLogInternalRoutes;

  final void Function(Route<dynamic> route, Route<dynamic>? previousRoute)?
  onPush;
  final void Function({Route<dynamic>? newRoute, Route<dynamic>? oldRoute})?
  onReplace;
  final void Function(Route<dynamic> route, Route<dynamic>? previousRoute)?
  onPop;
  final void Function(Route<dynamic> route, Route<dynamic>? previousRoute)?
  onRemove;
  final void Function(Route<dynamic> route, Route<dynamic>? previousRoute)?
  onStartUserGesture;
  final VoidCallback? onStopUserGesture;

  /// When true, route arguments are reduced to a generic structural family.
  /// Defaults to true for security.
  /// Set to false to include full argument details in logs.
  final bool enableArgumentRedaction;

  ISpectLogger? get _captureLogger {
    if (!kISpectEnabled) return null;
    final logger = ISpect.loggerIfInitialized;
    return logger != null && logger.isEnabled ? logger : null;
  }

  bool get _captureEnabled => _captureLogger != null;

  /// Records a switch between tabs, which a navigator does not report.
  void recordTab({required String name, String? previous}) {
    final logger = _captureLogger;
    if (logger == null || !isLogPages) return;

    guardDiagnostics(logger, what: 'Tab switch capture', () {
      RouteMetadata page(String name) => RouteMetadata(
        name: sanitizeRouteDiagnosticName(
          name,
          resourceLimits: _resourceLimits,
        ),
        routeType: 'Page',
      );

      final from = previous == null ? null : page(previous);
      final to = page(name);
      final timestamp = DateTime.now();

      _storeTransition(
        RouteTransition(
          id: _generateTransitionId(timestamp, null),
          from: from,
          to: to,
          type: TransitionType.replace,
          timestamp: timestamp,
          arguments: null,
        ),
      );
      logger.route(
        '${TransitionType.replace.title} | '
        '${from?.name ?? 'Unknown'} (${from?.routeType ?? 'Null'}) '
        '→ ${to.name} (${to.routeType})',
      );
    });
  }

  /// A root observer and a nested one can report the same event in a row.
  bool _isRepeated(
    TransitionType type,
    Route<dynamic>? route,
    Route<dynamic>? previousRoute,
  ) {
    final last = _lastEvent;
    _lastEvent = (
      type,
      route == null ? null : WeakReference(route),
      previousRoute == null ? null : WeakReference(previousRoute),
    );
    return last != null &&
        last.$1 == type &&
        identical(last.$2?.target, route) &&
        identical(last.$3?.target, previousRoute);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (!_captureEnabled) return;
    if (_isRepeated(TransitionType.push, route, previousRoute)) return;
    onPush?.call(route, previousRoute);
    _logRouteEvent(TransitionType.push, route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (!_captureEnabled) return;
    if (_isRepeated(TransitionType.replace, newRoute, oldRoute)) return;
    onReplace?.call(newRoute: newRoute, oldRoute: oldRoute);
    _logRouteEvent(TransitionType.replace, newRoute, oldRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (!_captureEnabled) return;
    if (_isRepeated(TransitionType.pop, route, previousRoute)) return;
    onPop?.call(route, previousRoute);
    _logRouteEvent(TransitionType.pop, previousRoute, route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (!_captureEnabled) return;
    if (_isRepeated(TransitionType.remove, route, previousRoute)) return;
    onRemove?.call(route, previousRoute);
    _logRouteEvent(TransitionType.remove, route, previousRoute);
  }

  @override
  void didStartUserGesture(
    Route<dynamic> route,
    Route<dynamic>? previousRoute,
  ) {
    if (!_captureEnabled) return;
    if (_isRepeated(TransitionType.startUserGesture, route, previousRoute)) {
      return;
    }
    if (isLogGestures) {
      _logRouteEvent(TransitionType.startUserGesture, route, previousRoute);
    }
    onStartUserGesture?.call(route, previousRoute);
  }

  @override
  void didStopUserGesture() {
    if (!_captureEnabled) return;
    if (_isRepeated(TransitionType.stopUserGesture, null, null)) return;
    if (isLogGestures) {
      _logRouteEvent(TransitionType.stopUserGesture, null, null);
    }
    onStopUserGesture?.call();
  }

  /// Logs navigation events based on event type and route validation.
  void _logRouteEvent(
    TransitionType type,
    Route<dynamic>? route,
    Route<dynamic>? previousRoute,
  ) {
    final logger = _captureLogger;
    if (logger == null) return;
    if (!shouldLog(route)) return;
    if (type == TransitionType.pop && !shouldLog(previousRoute)) return;

    final correlationId = _resolveCorrelationId(type, route, previousRoute);

    final timestamp = DateTime.now();
    final transition = _createRouteTransition(
      type: type,
      route: route,
      previousRoute: previousRoute,
      timestamp: timestamp,
    );

    _storeTransition(transition);

    final logMessage = buildRouteLogMessage(
      type: type,
      route: route,
      previousRoute: previousRoute,
      enableArgumentRedaction: enableArgumentRedaction,
      globalRedactionEnabled: ISpectRedaction.enabled,
      resourceLimits: logger.options.resourceLimits,
    );
    logger.route(logMessage, transitionId: correlationId);
  }

  String? _resolveCorrelationId(
    TransitionType type,
    Route<dynamic>? route,
    Route<dynamic>? previousRoute,
  ) {
    if (type == TransitionType.push && route != null) {
      final id = generateTraceId();
      _routeCorrelationIds[route] = id;
      return id;
    }
    if (type == TransitionType.pop && previousRoute != null) {
      final id = _routeCorrelationIds[previousRoute];
      if (id != null) return id;
    }
    // Pop/remove/replace: check both routes (args are swapped in didPop)
    if (route != null) {
      final id = _routeCorrelationIds[route];
      if (id != null) return id;
    }
    if (previousRoute != null) {
      return _routeCorrelationIds[previousRoute];
    }
    return null;
  }

  String _generateTransitionId(DateTime timestamp, Route<dynamic>? route) {
    final micro = timestamp.microsecondsSinceEpoch;
    final routeId = route == null ? 0 : identityHashCode(route);
    final instanceId = identityHashCode(this);

    final hash = Object.hash(micro, routeId, instanceId);

    return hash.toUnsigned(64).toRadixString(36);
  }

  /// Extracts lightweight [RouteMetadata] from a live [Route] object.
  RouteMetadata? _extractMetadata(Route<dynamic>? route) {
    if (route == null) return null;
    return RouteMetadata(
      name: sanitizeRouteDiagnosticName(
        route.routeName,
        resourceLimits: _resourceLimits,
      ),
      routeType: sanitizeRouteDiagnosticText(
        route.routeType,
        resourceLimits: _resourceLimits,
      ),
    );
  }

  /// Creates a RouteTransition instance with proper ID generation.
  RouteTransition _createRouteTransition({
    required TransitionType type,
    required Route<dynamic>? route,
    required Route<dynamic>? previousRoute,
    required DateTime timestamp,
  }) {
    final id = _generateTransitionId(timestamp, route);

    return RouteTransition(
      id: id,
      from: _extractMetadata(previousRoute),
      to: _extractMetadata(route),
      type: type,
      timestamp: timestamp,
      arguments: _storedRouteArguments(route?.settings.arguments),
    );
  }

  Object? _storedRouteArguments(Object? arguments) =>
      sanitizeRouteDiagnosticArguments(
        arguments,
        enableRedaction: enableArgumentRedaction,
        resourceLimits:
            _captureLogger?.options.resourceLimits ??
            DiagnosticResourceLimits.balanced,
      );

  /// Determines whether arriving at [route] should be logged.
  ///
  /// The decision is driven by the *destination* route's kind, not by the
  /// (route, previousRoute) pair:
  /// - [PageRoute] (a full-screen page) → [isLogPages]
  /// - any other [ModalRoute] (dialog, bottom sheet, popup) → [isLogModals]
  /// - everything else → [isLogOtherTypes]
  ///
  /// [PageRoute] is itself a [ModalRoute], so the page case is matched first.
  /// Classifying by destination keeps a page pushed from under a modal (for
  /// example a profile opened from a bottom sheet) a page transition governed
  /// by [isLogPages], instead of being dropped as "modal" - while a dialog or
  /// sheet opened over a page stays governed by [isLogModals].
  ///
  /// A pop is logged only when the route that it closes passes the same check,
  /// so closing a dialog leaves no entry while [isLogModals] is off.
  ///
  /// Internal ISpect inspector routes are excluded unless [isLogInternalRoutes].
  @visibleForTesting
  bool shouldLog(Route<dynamic>? route) {
    if (!isLogInternalRoutes && _isInternalRoute(route)) return false;

    return switch (route) {
      PageRoute() => isLogPages,
      ModalRoute() => isLogModals,
      _ => isLogOtherTypes,
    };
  }

  /// Prefix used by all internal ISpect route names.
  static const _internalRoutePrefix = 'ISpect';

  /// Returns true if the route belongs to the ISpect inspector UI itself.
  static bool _isInternalRoute(Route<dynamic>? route) {
    final name = route?.settings.name;
    return name != null && name.startsWith(_internalRoutePrefix);
  }
}

/// A navigator accepts an observer only once, so each nested one gets its own.
class _NestedNavigatorObserver extends NavigatorObserver {
  _NestedNavigatorObserver(this._parent);

  final ISpectNavigatorObserver? _parent;

  ISpectNavigatorObserver? get _target =>
      _parent ?? ISpectNavigatorObserver.current;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _target?.didPush(route, previousRoute);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _target?.didReplace(newRoute: newRoute, oldRoute: oldRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _target?.didPop(route, previousRoute);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _target?.didRemove(route, previousRoute);

  @override
  void didStartUserGesture(
    Route<dynamic> route,
    Route<dynamic>? previousRoute,
  ) => _target?.didStartUserGesture(route, previousRoute);

  @override
  void didStopUserGesture() => _target?.didStopUserGesture();
}

String buildRouteLogMessage({
  required TransitionType type,
  required Route<dynamic>? route,
  required Route<dynamic>? previousRoute,
  required bool enableArgumentRedaction,
  required bool globalRedactionEnabled,
  DiagnosticResourceLimits resourceLimits = DiagnosticResourceLimits.balanced,
}) {
  final buffer = StringBuffer();
  final routeName = sanitizeRouteDiagnosticName(
    route.routeName,
    enableRedaction: globalRedactionEnabled,
    resourceLimits: resourceLimits,
  );
  final routeType = sanitizeRouteDiagnosticText(
    route.routeType,
    enableRedaction: globalRedactionEnabled,
    resourceLimits: resourceLimits,
  );
  final previousRouteName = sanitizeRouteDiagnosticName(
    previousRoute.routeName,
    enableRedaction: globalRedactionEnabled,
    resourceLimits: resourceLimits,
  );
  final previousRouteType = sanitizeRouteDiagnosticText(
    previousRoute.routeType,
    enableRedaction: globalRedactionEnabled,
    resourceLimits: resourceLimits,
  );

  buffer.writeln(
    '${type.title} | $previousRouteName ($previousRouteType) '
    '→ $routeName ($routeType)',
  );

  final arguments = sanitizeRouteDiagnosticArguments(
    route?.settings.arguments,
    enableRedaction: enableArgumentRedaction && globalRedactionEnabled,
    resourceLimits: resourceLimits,
  );
  if (arguments != null) {
    buffer.writeln(
      'Arguments: ${_routeArgumentText(arguments, resourceLimits)}',
    );
  }

  return buffer.toString().trim();
}

String _routeArgumentText(
  Object value,
  DiagnosticResourceLimits resourceLimits,
) {
  try {
    final text = switch (value) {
      final String value => value,
      final bool value => value.toString(),
      final num value => value.toString(),
      _ => jsonEncode(value),
    };
    return LogExportOutput.truncateUtf8(
      text,
      maxBytes: resourceLimits.maxUiDiagnosticBytes,
    );
  } on Object {
    return JsonValueNormalizer.unprintableValue;
  }
}
