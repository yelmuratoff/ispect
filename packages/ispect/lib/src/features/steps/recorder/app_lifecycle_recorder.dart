import 'package:flutter/widgets.dart';
import 'package:ispect/ispect.dart';

/// Records when the app leaves the screen, comes back or runs low on memory.
///
/// A state that is only `inactive`, such as under a system dialog or after a
/// lost window focus, is not a change.
final class AppLifecycleRecorder with WidgetsBindingObserver {
  bool _isAttached = false;
  bool _isInBackground = false;

  void attach() {
    if (!kISpectEnabled || _isAttached) return;
    WidgetsBinding.instance.addObserver(this);
    _isAttached = true;
  }

  void detach() {
    if (!_isAttached) return;
    WidgetsBinding.instance.removeObserver(this);
    _isAttached = false;
    _isInBackground = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        if (_isInBackground) return;
        _isInBackground = true;
        _record(AppLifecycleChange.background);
      case AppLifecycleState.resumed:
        if (!_isInBackground) return;
        _isInBackground = false;
        _record(AppLifecycleChange.foreground);
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        return;
    }
  }

  @override
  void didHaveMemoryPressure() => _record(AppLifecycleChange.memoryPressure);

  void _record(AppLifecycleChange change) =>
      ISpect.loggerIfInitialized?.appLifecycle(change);
}
