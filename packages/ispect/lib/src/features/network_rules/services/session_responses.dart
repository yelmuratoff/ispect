import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/network_transaction_service.dart';
import 'package:ispect/src/common/utils/chunking.dart';

/// A response of a saved session as a rule that gives it again.
@immutable
final class SessionResponse {
  const SessionResponse({
    required this.rule,
    required this.statusCode,
    required this.needsValues,
    this.count = 1,
  });

  /// The rule, turned off when [needsValues].
  final NetworkRule rule;
  final int statusCode;

  /// Whether the log hides a part of the response.
  final bool needsValues;

  /// How many times in a row the server gave this response.
  final int count;
}

/// The id prefix of the rules that come from a saved session.
const sessionRulePrefix = 'session-';

const _maxResponses = 200;

/// Statuses that never carry a body.
const _emptyStatuses = {204, 205, 304};

/// Whether an app that applies network rules can repeat a response of [logs].
bool canRepeatResponses(
  List<ISpectLogData> logs, {
  ISpectNetworkRules? rules,
}) =>
    kISpectEnabled &&
    (rules ?? ISpectNetworkRules.shared).clients.isNotEmpty &&
    logs.any(
      (log) =>
          log.isHttpLog &&
          log.key != ISpectLogType.httpRequest.key &&
          log.httpStatusCode != null,
    );

/// The newest responses of [logs] in the order the app got them.
///
/// The same endpoint answers with its responses one after another and then
/// keeps the last one.
Future<List<SessionResponse>> sessionResponsesOf(
  List<ISpectLogData> logs,
) async {
  final transactions =
      NetworkTransactionService(matcher: httpTransactionMatcher)
          .getGroupedEntries(logs, 0)
          .transactions
          .values
          .where((transaction) => transaction.statusCode != null)
          .toList();
  mergeSort(
    transactions,
    compare: (a, b) => a.request.time.compareTo(b.request.time),
  );
  final newest = transactions.skip(
    transactions.length > _maxResponses
        ? transactions.length - _maxResponses
        : 0,
  );

  final slice = EventLoopSlice();
  final found = <_Found>[];
  final lastOf = <NetworkRuleMatch, _Found>{};
  for (final transaction in newest) {
    if (slice.isSpent) await slice.renew();
    final draft = NetworkRuleDraft.fromTransaction(transaction);
    final action = draft?.rule.action;
    if (draft == null || action is! NetworkRespondAction) continue;
    if (!_isOneEndpoint(draft.rule.match)) continue;
    final previous = lastOf[draft.rule.match];
    if (previous != null && previous.action == action) {
      previous.count++;
      continue;
    }
    final next = _Found(
      draft.rule,
      action,
      needsValues:
          draft.maskedPaths.isNotEmpty || _isBodyMissing(draft, action),
    );
    found.add(next);
    lastOf[draft.rule.match] = next;
  }

  return [
    for (final (index, item) in found.indexed)
      SessionResponse(
        rule: item.rule.copyWith(
          id: '$sessionRulePrefix$index',
          enabled: !item.needsValues,
          match: identical(lastOf[item.rule.match], item)
              ? null
              : _limited(item.rule.match, item.count),
        ),
        statusCode: item.action.statusCode,
        needsValues: item.needsValues,
        count: item.count,
      ),
  ];
}

/// Puts [responses] into [rules] in place of those added earlier, the rules
/// for a fixed path before those with an id in it.
///
/// A rule that would answer in place of one that is turned off is added turned
/// off too.
///
/// Returns whether earlier ones were removed.
bool addSessionResponses(
  List<SessionResponse> responses, {
  ISpectNetworkRules? rules,
}) {
  final target = rules ?? ISpectNetworkRules.shared;
  final hasReplaced = removeSessionResponses(target);
  final ordered = [for (final response in responses) response.rule];
  mergeSort(
    ordered,
    compare: (a, b) => _anyParts(a.match).compareTo(_anyParts(b.match)),
  );
  final withoutAnswer = [
    for (final rule in ordered)
      if (!rule.enabled && rule.match.maxCalls == null) rule.match,
  ];
  for (final rule in ordered) {
    final answersOthers = withoutAnswer.any(
      (match) => _isWiderThan(rule.match, match),
    );
    target.put(answersOthers ? rule.copyWith(enabled: false) : rule);
  }
  return hasReplaced;
}

/// Whether [match] also fits the requests of [other], which is narrower.
bool _isWiderThan(NetworkRuleMatch match, NetworkRuleMatch other) {
  final pattern = match.pathPattern;
  final path = other.pathPattern;
  return pattern != null &&
      path != null &&
      match.method == other.method &&
      match.host == other.host &&
      (match.graphqlOperation == null ||
          match.graphqlOperation == other.graphqlOperation) &&
      _anyParts(match) > _anyParts(other) &&
      NetworkPathPattern.matches(pattern, path);
}

/// Returns whether [rules] had responses of a session.
bool removeSessionResponses(ISpectNetworkRules rules) {
  final added = [
    for (final rule in rules.rules)
      if (rule.id.startsWith(sessionRulePrefix)) rule.id,
  ];
  for (final id in added) {
    rules.remove(id);
  }
  return added.isNotEmpty;
}

/// How much of a request [match] leaves open.
int _anyParts(NetworkRuleMatch match) =>
    '{'.allMatches(match.pathPattern ?? '').length * 2 +
    (match.graphqlOperation == null ? 1 : 0);

bool _isOneEndpoint(NetworkRuleMatch match) =>
    match.host != null && !(match.pathPattern ?? '*').contains('*');

bool _isBodyMissing(NetworkRuleDraft draft, NetworkRespondAction action) =>
    action.body == null &&
    draft.rule.match.method != 'HEAD' &&
    !_emptyStatuses.contains(action.statusCode);

NetworkRuleMatch _limited(NetworkRuleMatch match, int maxCalls) =>
    NetworkRuleMatch(
      method: match.method,
      host: match.host,
      pathPattern: match.pathPattern,
      graphqlOperation: match.graphqlOperation,
      maxCalls: maxCalls,
    );

class _Found {
  _Found(this.rule, this.action, {required this.needsValues});

  final NetworkRule rule;
  final NetworkRespondAction action;
  final bool needsValues;
  int count = 1;
}
