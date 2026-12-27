import 'dart:async';

import 'package:ispectify/ispectify.dart';

/// A request held by a [NetworkPauseAction] rule. [request] carries the real
/// values and lives only in memory.
final class PausedNetworkRequest {
  PausedNetworkRequest._({
    required this.id,
    required this.rule,
    required this.request,
    required Duration timeout,
    required void Function(PausedNetworkRequest) onDone,
  })  : deadline = DateTime.now().add(timeout),
        _onDone = onDone {
    _timer = Timer(timeout, () => complete(const ContinuePausedRequest()));
  }

  final String id;
  final NetworkRule rule;
  final NetworkReplayRequest request;

  /// When the request continues on its own.
  final DateTime deadline;

  final void Function(PausedNetworkRequest) _onDone;
  final Completer<PausedRequestDecision> _decision = Completer();
  late final Timer _timer;

  /// Releases the request. Only the first call has an effect.
  void complete(PausedRequestDecision decision) {
    if (_decision.isCompleted) return;
    _timer.cancel();
    _decision.complete(decision);
    _onDone(this);
  }
}

/// The in-memory rules that change network behavior until the app exits.
///
/// Does nothing without `ISPECT_ENABLED`.
final class ISpectNetworkRules {
  /// The rule set that network clients use by default.
  static final ISpectNetworkRules shared = ISpectNetworkRules();

  final List<NetworkRule> _rules = [];
  final Map<String, int> _calls = {};
  final Set<String> _clients = {};
  final List<PausedNetworkRequest> _paused = [];
  int _pauseCount = 0;
  // ignore: close_sinks
  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// The rules in match order.
  List<NetworkRule> get rules => List.unmodifiable(_rules);

  /// Whether any rule is enabled.
  bool get isActive => _rules.any((rule) => rule.enabled);

  /// Ids of the network clients that apply these rules.
  List<String> get clients => List.unmodifiable(_clients);

  /// The requests waiting for a decision, oldest first.
  List<PausedNetworkRequest> get paused => List.unmodifiable(_paused);

  /// Emits when rules, call counts, clients or paused requests change.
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
    if (!rule.enabled) _release(rule.id);
    _notify();
  }

  /// Enables or disables a rule. Enabling restarts its call count.
  void setEnabled(String id, {required bool enabled}) {
    final index = _indexOf(id);
    if (index < 0) return;
    if (enabled) _calls.remove(id);
    _rules[index] = _rules[index].copyWith(enabled: enabled);
    if (!enabled) _release(id);
    _notify();
  }

  /// Removes the rule [id].
  void remove(String id) {
    final index = _indexOf(id);
    if (index < 0) return;
    _rules.removeAt(index);
    _calls.remove(id);
    _release(id);
    _notify();
  }

  /// Removes every rule and call count.
  void reset() {
    releaseAll();
    if (_rules.isEmpty) return;
    _rules.clear();
    _calls.clear();
    _notify();
  }

  /// Holds [request] until it is decided on, [cancelled] completes or the
  /// timeout of the rule of [hit] passes.
  ///
  /// Continues at once when that rule is no longer an enabled pause rule.
  Future<PausedRequestDecision> pause(
    NetworkRuleHit hit,
    NetworkReplayRequest request, {
    Future<void>? cancelled,
  }) {
    const unchanged = ContinuePausedRequest();
    final action = hit.rule.action;
    final index = _indexOf(hit.rule.id);
    if (!kISpectEnabled ||
        action is! NetworkPauseAction ||
        index < 0 ||
        !_rules[index].enabled) {
      return Future.value(unchanged);
    }
    final entry = PausedNetworkRequest._(
      id: '${_pauseCount++}',
      rule: hit.rule,
      request: request,
      timeout: action.timeout,
      onDone: (entry) {
        _paused.remove(entry);
        _notify();
      },
    );
    _paused.add(entry);
    _notify();
    if (cancelled != null) {
      unawaited(
        cancelled.then(
          (_) => entry.complete(unchanged),
          onError: (Object _) => entry.complete(unchanged),
        ),
      );
    }
    return entry._decision.future;
  }

  /// Lets every paused request continue unchanged.
  void releaseAll() => _releaseWhere((_) => true);

  void _release(String ruleId) =>
      _releaseWhere((entry) => entry.rule.id == ruleId);

  void _releaseWhere(bool Function(PausedNetworkRequest) test) {
    for (final entry in _paused.where(test).toList()) {
      entry.complete(const ContinuePausedRequest());
    }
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
