import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/network_rules/controllers/network_rules_controller.dart';
import 'package:ispect/src/features/tools/controllers/active_changes.dart';

/// Joins the tools that change the app.
final class AppTools extends ChangeNotifier {
  AppTools({
    this.options = const ISpectOptions(),
    ISpectNetworkRules? rules,
    List<ActiveChangesSource> sources = const [],
  }) : rules = NetworkRulesController(rules: rules) {
    _sources = [this.rules, ...sources];
    for (final source in _sources) {
      source.addListener(notifyListeners);
    }
  }

  static const _namedInSummary = 2;

  final NetworkRulesController rules;
  late final List<ActiveChangesSource> _sources;

  /// The options the app passed last.
  ISpectOptions options;

  List<ActiveChange> get activeChanges => [
    for (final source in _sources) ...source.activeChanges,
  ];

  /// The first changes, to be named in a summary.
  List<ActiveChange> get namedChanges =>
      activeChanges.take(_namedInSummary).toList();

  /// How many changes [namedChanges] leaves out.
  int get unnamedCount {
    final count = activeChanges.length - _namedInSummary;
    return count > 0 ? count : 0;
  }

  /// Whether the app has given ISpect something to change.
  bool get isConfigured => rules.hasClients;

  /// Resets every source. Completes with false when one of them could not.
  Future<bool> resetAll() async {
    if (!kISpectEnabled) return true;
    final results = await Future.wait([
      for (final source in _sources) _reset(source),
    ]);
    return !results.contains(false);
  }

  Future<bool> _reset(ActiveChangesSource source) async {
    try {
      return await source.resetChanges();
    } on Object catch (error, stackTrace) {
      ISpect.loggerIfInitialized?.handle(
        exception: StateError(
          'ISpect could not reset a change (${error.runtimeType})',
        ),
        stackTrace: stackTrace,
      );
      return false;
    }
  }

  @override
  void dispose() {
    for (final source in _sources) {
      source.removeListener(notifyListeners);
    }
    rules.dispose();
    super.dispose();
  }
}
