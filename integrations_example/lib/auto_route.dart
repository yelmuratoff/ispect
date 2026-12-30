/// AutoRoute routes and tab switches in ISpect.
///
/// AutoRoute asks for observers once per navigator, so return a new one each
/// time:
///
/// ```dart
/// final observer = ISpectNavigatorObserver();
/// ISpectNavigatorObserver.observers(observer: observer);
///
/// MaterialApp.router(
///   routerConfig: appRouter.config(
///     navigatorObservers: () => [ISpectAutoRouteObserver(parent: observer)],
///   ),
///   builder: (_, child) => ISpectBuilder.wrap(
///     options: ISpectOptions(observer: observer),
///     child: child!,
///   ),
/// );
/// ```
library;

import 'package:auto_route/auto_route.dart';
import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';

/// Reports one AutoRoute navigator and its tabs to ISpect.
class ISpectAutoRouteObserver extends AutoRouterObserver {
  ISpectAutoRouteObserver({ISpectNavigatorObserver? parent})
    : _parent = parent,
      _nested = ISpectNavigatorObserver.nested(parent: parent);

  final ISpectNavigatorObserver? _parent;
  final List<NavigatorObserver> _nested;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    for (final observer in _nested) {
      observer.didPush(route, previousRoute);
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    for (final observer in _nested) {
      observer.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    for (final observer in _nested) {
      observer.didPop(route, previousRoute);
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    for (final observer in _nested) {
      observer.didRemove(route, previousRoute);
    }
  }

  @override
  void didStartUserGesture(
    Route<dynamic> route,
    Route<dynamic>? previousRoute,
  ) {
    for (final observer in _nested) {
      observer.didStartUserGesture(route, previousRoute);
    }
  }

  @override
  void didStopUserGesture() {
    for (final observer in _nested) {
      observer.didStopUserGesture();
    }
  }

  @override
  void didInitTabRoute(TabPageRoute route, TabPageRoute? previousRoute) {
    if (previousRoute != null) _recordTab(route, previousRoute);
  }

  @override
  void didChangeTabRoute(TabPageRoute route, TabPageRoute previousRoute) =>
      _recordTab(route, previousRoute);

  void _recordTab(TabPageRoute route, TabPageRoute previousRoute) {
    final observer = _parent ?? ISpectNavigatorObserver.current;
    observer?.recordTab(name: route.name, previous: previousRoute.name);
  }
}
