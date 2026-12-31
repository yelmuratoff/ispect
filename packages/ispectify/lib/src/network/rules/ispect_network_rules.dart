import 'dart:async';

import 'package:ispectify/ispectify.dart';
import 'package:ispectify/src/network/host_pattern.dart';
import 'package:ispectify/src/network/rules/network_rule_codec.dart';
import 'package:ispectify/src/network/rules/pinned_network_rules.dart';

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

/// The rules that change network behavior until the app exits. Pinned rules are
/// kept between launches.
///
/// Does nothing without `ISPECT_ENABLED`.
final class ISpectNetworkRules {
  /// The rule set that network clients use by default.
  static final ISpectNetworkRules shared = ISpectNetworkRules();

  /// The storage key that holds the pinned rules.
  static const pinnedRulesKey = 'ispect.pinned-rules';

  /// Whether [rule] can be saved. A respond body must be null, text or JSON.
  static bool isPinnable(NetworkRule rule) => isPinnableNetworkRule(rule);

  late PinnedNetworkRules _pins = _createPins();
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

  /// Whether rules can be pinned. False until [restorePinned] has read the
  /// storage.
  bool get canPin => _pins.canPin;

  /// Whether the rule [id] is saved in the storage.
  bool isPinned(String id) => _pins.isPinned(id);

  /// Adds the rules pinned in [storage] and saves later pins there.
  ///
  /// Passing [storage] lets ISpect write [pinnedRulesKey] to it. A storage that
  /// hides values is not used. A rule already added under the same id wins.
  /// Completes within two seconds and never throws.
  Future<void> restorePinned(ISpectStorage storage) async {
    if (!kISpectEnabled) return;
    await _pins.restore(
      storage,
      add: (rule) {
        if (_indexOf(rule.id) < 0) {
          _rules.insert(_insertionIndex(rule.id), rule);
        }
      },
    );
  }

  /// Pins or unpins the rule [id]. Completes with true when saved.
  Future<bool> setPinned(String id, {required bool pinned}) {
    final index = _indexOf(id);
    if (pinned && (index < 0 || !isPinnable(_rules[index]))) {
      return Future.value(false);
    }
    return _pins.setPinned(id, pinned: pinned);
  }

  /// Adds [rule] or replaces the one with the same id.
  ///
  /// A new rule goes to [index], or as close to it as the list allows. Without
  /// [index], new presets go first and other new rules last.
  void put(NetworkRule rule, {int? index}) {
    if (!kISpectEnabled) return;
    final current = _indexOf(rule.id);
    if (current < 0) {
      _rules.insert(
        index?.clamp(0, _rules.length) ?? _insertionIndex(rule.id),
        rule,
      );
    } else {
      if (_rules[current] != rule) _calls.remove(rule.id);
      _rules[current] = rule;
    }
    if (!rule.enabled) _release(rule.id);
    _pins.update(rule.id);
    _notify();
  }

  /// Enables or disables a rule. Enabling restarts its call count.
  void setEnabled(String id, {required bool enabled}) {
    final index = _indexOf(id);
    if (index < 0) return;
    if (enabled) _calls.remove(id);
    _rules[index] = _rules[index].copyWith(enabled: enabled);
    if (!enabled) _release(id);
    _pins.update(id);
    _notify();
  }

  /// Removes the rule [id] and unpins it.
  void remove(String id) {
    final index = _indexOf(id);
    if (index < 0) return;
    _rules.removeAt(index);
    _calls.remove(id);
    _release(id);
    _pins.unpin(id);
    _notify();
  }

  /// Removes every rule and call count and unpins everything.
  void reset() {
    releaseAll();
    _pins.unpinAll();
    _clear();
  }

  /// Forgets every rule and call count but keeps the saved pins.
  ///
  /// [canPin] is false until [restorePinned] is called again.
  void unload() {
    releaseAll();
    _pins.unload();
    _pins = _createPins(after: _pins.pendingWrites);
    _clear();
  }

  PinnedNetworkRules _createPins({Future<void>? after}) => PinnedNetworkRules(
        storageKey: pinnedRulesKey,
        currentRules: () => _rules,
        onChanged: _notify,
        after: after,
      );

  void _clear() {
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
        (host == null || fitsHostPattern(host, request.uri.host)) &&
        (pathPattern == null ||
            NetworkPathPattern.matches(pathPattern, request.uri.path));
  }

  void _notify() => _changes.add(null);
}
