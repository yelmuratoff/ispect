import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';

/// The network rules as the ISpect screens show and change them.
final class NetworkRulesController extends ChangeNotifier {
  NetworkRulesController({ISpectNetworkRules? rules})
    : _rules = rules ?? ISpectNetworkRules.shared {
    _subscription = _rules.changes.listen((_) => notifyListeners());
  }

  static const _namedInSummary = 2;

  final ISpectNetworkRules _rules;
  late final StreamSubscription<void> _subscription;

  static final String offlineId = const NetworkRule.offline().id;
  static final String slowId = NetworkRule.slowNetwork().id;

  List<NetworkRule> get rules => _rules.rules;

  /// Rules other than the offline and slow network presets.
  List<NetworkRule> get customRules => [
    for (final rule in rules)
      if (rule.id != offlineId && rule.id != slowId) rule,
  ];

  int get activeCount => rules.where((rule) => rule.enabled).length;

  /// The first enabled rules, to be named in a summary.
  List<NetworkRule> get namedActiveRules =>
      rules.where((rule) => rule.enabled).take(_namedInSummary).toList();

  /// How many enabled rules [namedActiveRules] leaves out.
  int get unnamedActiveCount => activeCount - namedActiveRules.length;

  bool get isOffline => _isEnabled(offlineId);

  bool get isSlow => _isEnabled(slowId);

  bool get hasClients => _rules.clients.isNotEmpty;

  int get pausedCount => _rules.paused.length;

  void releaseAll() => _rules.releaseAll();

  int callsOf(String id) => _rules.callsOf(id);

  void setOffline({required bool enabled}) => enabled
      ? _rules.put(const NetworkRule.offline())
      : _rules.remove(offlineId);

  void setSlow({required bool enabled}) =>
      enabled ? _rules.put(NetworkRule.slowNetwork()) : _rules.remove(slowId);

  void setEnabled(String id, {required bool enabled}) =>
      _rules.setEnabled(id, enabled: enabled);

  void remove(String id) => _rules.remove(id);

  void reset() => _rules.reset();

  bool _isEnabled(String id) =>
      rules.any((rule) => rule.id == id && rule.enabled);

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
