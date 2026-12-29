import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/controls/controls_controller.dart';
import 'package:ispect/src/features/display/display_overrides_controller.dart';
import 'package:ispect/src/features/links/links_controller.dart';
import 'package:ispect/src/features/network_rules/controllers/network_rules_controller.dart';
import 'package:ispect/src/features/storage/storage_controller.dart';
import 'package:ispect/src/features/tools/controllers/active_changes.dart';

/// Joins the tools that change the app.
final class AppTools extends ChangeNotifier {
  AppTools({
    ISpectOptions options = const ISpectOptions(),
    ISpectNetworkRules? rules,
    List<ActiveChangesSource> sources = const [],
  }) : rules = NetworkRulesController(rules: rules),
       _options = options {
    controls.controls = options.controls;
    storage.storages = options.storages;
    links.onOpenLink = options.onOpenLink;
    _sources = [this.rules, display, controls, storage, ...sources];
    for (final source in _sources) {
      source.addListener(notifyListeners);
    }
  }

  static const _namedInSummary = 2;

  final NetworkRulesController rules;
  final DisplayOverridesController display = DisplayOverridesController();
  final ControlsController controls = ControlsController();
  final StorageController storage = StorageController();
  final LinksController links = LinksController();
  late final List<ActiveChangesSource> _sources;

  ISpectOptions _options;

  /// The options the app passed last.
  ISpectOptions get options => _options;

  set options(ISpectOptions value) {
    _options = value;
    if (!value.displayOverrides) display.clear();
    controls.controls = value.controls;
    storage.storages = value.storages;
    links.onOpenLink = value.onOpenLink;
  }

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
  bool get isConfigured =>
      rules.hasClients ||
      options.displayOverrides ||
      controls.controls.isNotEmpty ||
      storage.storages.isNotEmpty ||
      links.onOpenLink != null ||
      kISpectEnabled && options.nativeLogs != null;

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
    display.dispose();
    controls.dispose();
    storage.dispose();
    links.dispose();
    super.dispose();
  }
}
