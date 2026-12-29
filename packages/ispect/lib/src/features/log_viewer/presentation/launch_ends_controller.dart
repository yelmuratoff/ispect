import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';

/// Loads the bad ends of earlier launches for the sessions screens.
class LaunchEndsController extends ChangeNotifier {
  LaunchEndsController(this.source);

  final LaunchEndSource? source;

  Map<String, LaunchEnd> _byLaunchId = const {};
  LaunchEnd? _lastLaunch;
  int _epoch = 0;
  bool _isDisposed = false;

  /// The known ends of the launches that have an ID.
  Map<String, LaunchEnd> get byLaunchId => _byLaunchId;

  LaunchEnd? get lastLaunch => _lastLaunch;

  Future<void> load() async {
    final source = this.source;
    if (!kISpectEnabled || source == null) return;
    final epoch = ++_epoch;
    try {
      final ends = await source.load();
      final lastLaunch = await source.lastLaunch();
      final byLaunchId = <String, LaunchEnd>{};
      for (final end in ends) {
        if (end.launchId case final id?) byLaunchId.putIfAbsent(id, () => end);
      }
      _apply(epoch, Map.unmodifiable(byLaunchId), lastLaunch);
    } on Object catch (error, stackTrace) {
      ISpect.logger.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'Failed to load how earlier launches ended',
      );
    }
  }

  Future<void> clear() async {
    final source = this.source;
    if (!kISpectEnabled || source == null) return;
    final epoch = ++_epoch;
    try {
      await source.clear();
      _apply(epoch, const {}, null);
    } on Object catch (error, stackTrace) {
      ISpect.logger.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'Failed to forget how earlier launches ended',
      );
    }
  }

  void _apply(
    int epoch,
    Map<String, LaunchEnd> byLaunchId,
    LaunchEnd? lastLaunch,
  ) {
    if (_isDisposed || epoch != _epoch) return;
    _byLaunchId = byLaunchId;
    _lastLaunch = lastLaunch;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
