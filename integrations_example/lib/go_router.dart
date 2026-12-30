/// GoRouter routes and tab switches in ISpect.
///
/// `GoRouter(observers:)` already reports the routes of shell routes. Give a
/// nested navigator its own observers only with `notifyRootObserver: false`,
/// and wrap the shell to log tab switches:
///
/// ```dart
/// GoRouter(
///   observers: ISpectNavigatorObserver.observers(),
///   routes: [
///     StatefulShellRoute.indexedStack(
///       builder: (context, state, shell) => ISpectTabObserver(
///         currentIndex: shell.currentIndex,
///         names: const ['Home', 'Profile'],
///         child: shell,
///       ),
///       branches: [
///         StatefulShellBranch(
///           observers: ISpectNavigatorObserver.nested(),
///           routes: [...],
///         ),
///       ],
///     ),
///   ],
/// );
/// ```
library;

import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';

/// Records a tab switch when [currentIndex] changes.
class ISpectTabObserver extends StatefulWidget {
  const ISpectTabObserver({
    required this.currentIndex,
    required this.names,
    required this.child,
    this.observer,
    super.key,
  });

  /// The index of the open tab.
  final int currentIndex;

  /// The name of each tab, in the order of the branches.
  final List<String> names;

  /// The shell that shows the tabs.
  final Widget child;

  /// The observer to report to, or [ISpectNavigatorObserver.current].
  final ISpectNavigatorObserver? observer;

  @override
  State<ISpectTabObserver> createState() => _ISpectTabObserverState();
}

class _ISpectTabObserverState extends State<ISpectTabObserver> {
  @override
  void didUpdateWidget(ISpectTabObserver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex == widget.currentIndex) return;

    final observer = widget.observer ?? ISpectNavigatorObserver.current;
    observer?.recordTab(
      name: _name(widget.currentIndex),
      previous: _name(oldWidget.currentIndex),
    );
  }

  String _name(int index) => index >= 0 && index < widget.names.length
      ? widget.names[index]
      : 'Tab $index';

  @override
  Widget build(BuildContext context) => widget.child;
}
