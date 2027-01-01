import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/tools/controllers/active_changes.dart';

const networkRulesSetupLines = [
  'dio.interceptors.add(ISpectDioRulesInterceptor());',
  _httpSetupLine,
];

const _httpSetupLine =
    'InterceptedClient.build(client: ISpectHttpRulesClient(http.Client()), '
    'interceptors: [ISpectHttpInterceptor()]);';

/// The name of [rule] as shown to the user; presets are localized.
String networkRuleDisplayName(
  NetworkRule rule,
  ISpectGeneratedLocalization l10n,
) {
  if (rule.id == NetworkRulesController.offlineId) {
    return l10n.networkRuleOffline;
  }
  if (rule.id == NetworkRulesController.slowId) return l10n.networkRuleSlow;
  return rule.name;
}

/// The network rules as the ISpect screens show and change them.
final class NetworkRulesController extends ChangeNotifier
    implements ActiveChangesSource {
  NetworkRulesController({ISpectNetworkRules? rules})
    : ruleSet = rules ?? ISpectNetworkRules.shared {
    _subscription = ruleSet.changes.listen((_) => notifyListeners());
  }

  static final Expando<bool> _responseNoticed = Expando<bool>();

  final ISpectNetworkRules ruleSet;
  late final StreamSubscription<void> _subscription;

  static final String offlineId = const NetworkRule.offline().id;
  static final String slowId = NetworkRule.slowNetwork().id;

  List<NetworkRule> get rules => ruleSet.rules;

  /// Rules other than the offline and slow network presets.
  List<NetworkRule> get customRules => [
    for (final rule in rules)
      if (rule.id != offlineId && rule.id != slowId) rule,
  ];

  NetworkRule? get offlineRule => _ruleOf(offlineId);

  NetworkRule? get slowRule => _ruleOf(slowId);

  bool get isOffline => offlineRule?.enabled ?? false;

  bool get isSlow => slowRule?.enabled ?? false;

  bool get hasClients => ruleSet.clients.isNotEmpty;

  int get pausedCount => ruleSet.paused.length;

  bool get canPin => ruleSet.canPin;

  bool isPinned(String id) => ruleSet.isPinned(id);

  Future<bool> setPinned(String id, {required bool pinned}) =>
      ruleSet.setPinned(id, pinned: pinned);

  /// True the first time it is called for the rule set.
  bool takeResponseNotice() {
    if (_responseNoticed[ruleSet] ?? false) return false;
    return _responseNoticed[ruleSet] = true;
  }

  @override
  List<ActiveChange> get activeChanges => [
    for (final rule in rules)
      if (rule.enabled)
        ActiveChange(
          id: 'network-rule:${rule.id}',
          summary: 'Network rule: ${_redacted(rule.name)}',
          label: (l10n) => networkRuleDisplayName(rule, l10n),
        ),
  ];

  @override
  Future<bool> resetChanges() async {
    final unpinned = [
      for (final rule in rules)
        if (isPinned(rule.id)) setPinned(rule.id, pinned: false),
    ];
    reset();
    final results = await Future.wait(unpinned);
    return !results.contains(false);
  }

  void releaseAll() => ruleSet.releaseAll();

  int callsOf(String id) => ruleSet.callsOf(id);

  void setOffline({required bool enabled}) => enabled
      ? ruleSet.put(const NetworkRule.offline())
      : ruleSet.remove(offlineId);

  void setSlow({required bool enabled}) =>
      enabled ? ruleSet.put(NetworkRule.slowNetwork()) : ruleSet.remove(slowId);

  void setEnabled(String id, {required bool enabled}) =>
      ruleSet.setEnabled(id, enabled: enabled);

  void remove(String id) => ruleSet.remove(id);

  /// The [networkRulesUndoPoint] of [ruleSet].
  Future<bool> Function() undoPoint() => networkRulesUndoPoint(ruleSet);

  void reset() => ruleSet.reset();

  NetworkRule? _ruleOf(String id) {
    for (final rule in rules) {
      if (rule.id == id) return rule;
    }
    return null;
  }

  String _redacted(String text) {
    if (!ISpectRedaction.enabled) return text;
    try {
      final redacted = ISpectRedaction.resolveService().redactForExport(text);
      return redacted is String ? redacted : defaultPlaceholder;
    } on Object {
      return defaultPlaceholder;
    }
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}

/// Remembers the rules of [ruleSet] and their pins and returns a function that
/// puts back the ones removed since. It completes with false when a pin could
/// not be saved.
Future<bool> Function() networkRulesUndoPoint(ISpectNetworkRules ruleSet) {
  final before = [
    for (final (index, rule) in ruleSet.rules.indexed)
      (index: index, rule: rule, isPinned: ruleSet.isPinned(rule.id)),
  ];
  return () async {
    final present = {for (final rule in ruleSet.rules) rule.id};
    final missing = [
      for (final entry in before)
        if (!present.contains(entry.rule.id)) entry,
    ];
    for (final entry in missing) {
      ruleSet.put(entry.rule, index: entry.index);
    }
    final pinned = await Future.wait([
      for (final entry in missing)
        if (entry.isPinned) ruleSet.setPinned(entry.rule.id, pinned: true),
    ]);
    return !pinned.contains(false);
  };
}
