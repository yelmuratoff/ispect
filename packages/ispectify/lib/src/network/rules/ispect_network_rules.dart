import 'dart:async';

import 'package:ispectify/ispectify.dart';

/// The in-memory rules that change network behavior until the app exits.
///
/// Does nothing without `ISPECT_ENABLED`.
final class ISpectNetworkRules {
  /// The rule set that network clients use by default.
  static final ISpectNetworkRules shared = ISpectNetworkRules();

  final List<NetworkRule> _rules = [];
  final Map<String, int> _calls = {};
  final Set<String> _clients = {};
  // ignore: close_sinks
  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// The rules in match order.
  List<NetworkRule> get rules => List.unmodifiable(_rules);

  /// Whether any rule is enabled.
  bool get isActive => _rules.any((rule) => rule.enabled);

  /// Ids of the network clients that apply these rules.
  List<String> get clients => List.unmodifiable(_clients);

  /// Emits when rules, call counts or clients change.
  Stream<void> get changes =>
      kISpectEnabled ? _changes.stream : const Stream<void>.empty();

  /// How many requests the rule [ruleId] has changed.
  int callsOf(String ruleId) => _calls[ruleId] ?? 0;

  /// Adds [rule] or replaces the one with the same id.
  ///
  /// New presets go first, other new rules last.
  void put(NetworkRule rule) {
    if (!kISpectEnabled) return;
    final index = _indexOf(rule.id);
    if (index < 0) {
      _rules.insert(_insertionIndex(rule.id), rule);
    } else {
      if (_rules[index] != rule) _calls.remove(rule.id);
      _rules[index] = rule;
    }
    _notify();
  }

  /// Enables or disables a rule. Enabling restarts its call count.
  void setEnabled(String id, {required bool enabled}) {
    final index = _indexOf(id);
    if (index < 0) return;
    if (enabled) _calls.remove(id);
    _rules[index] = _rules[index].copyWith(enabled: enabled);
    _notify();
  }

  /// Removes the rule [id].
  void remove(String id) {
    final index = _indexOf(id);
    if (index < 0) return;
    _rules.removeAt(index);
    _calls.remove(id);
    _notify();
  }

  /// Removes every rule and call count.
  void reset() {
    if (_rules.isEmpty) return;
    _rules.clear();
    _calls.clear();
    _notify();
  }

  /// Registers a network client that applies these rules.
  void attach(String clientId) {
    if (kISpectEnabled && _clients.add(clientId)) _notify();
  }

  /// Returns the first enabled rule that fits [request] and counts the call.
  NetworkRuleHit? take(NetworkRuleRequest request) {
    if (!kISpectEnabled || !isActive) return null;
    try {
      late final operation = graphqlOperationName(request.readBody?.call());
      for (final rule in _rules) {
        final match = rule.match;
        if (!rule.enabled || _isUsedUp(rule) || !_fits(match, request)) {
          continue;
        }
        if (match.graphqlOperation != null &&
            match.graphqlOperation != operation) {
          continue;
        }
        _calls[rule.id] = callsOf(rule.id) + 1;
        _notify();
        return NetworkRuleHit(rule);
      }
      return null;
    } on Object {
      return null;
    }
  }

  int _indexOf(String id) => _rules.indexWhere((rule) => rule.id == id);

  int _insertionIndex(String id) {
    if (id == const NetworkRule.offline().id) return 0;
    if (id != NetworkRule.slowNetwork().id) return _rules.length;
    return _indexOf(const NetworkRule.offline().id) == 0 ? 1 : 0;
  }

  bool _isUsedUp(NetworkRule rule) {
    final maxCalls = rule.match.maxCalls;
    return maxCalls != null && callsOf(rule.id) >= maxCalls;
  }

  bool _fits(NetworkRuleMatch match, NetworkRuleRequest request) {
    final NetworkRuleMatch(:method, :host, :pathPattern) = match;
    return (method == null ||
            method.toUpperCase() == request.method.toUpperCase()) &&
        (host == null || _fitsHost(host.toLowerCase(), request.uri.host)) &&
        (pathPattern == null ||
            NetworkPathPattern.matches(pathPattern, request.uri.path));
  }

  bool _fitsHost(String pattern, String host) {
    final actual = host.toLowerCase();
    if (!pattern.startsWith('*.')) return actual == pattern;
    final suffix = pattern.substring(1);
    return actual.length > suffix.length && actual.endsWith(suffix);
  }

  void _notify() => _changes.add(null);
}
