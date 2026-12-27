import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

/// Selects the requests a [NetworkRule] applies to. Null means "any".
@immutable
final class NetworkRuleMatch {
  const NetworkRuleMatch({
    this.method,
    this.host,
    this.pathPattern,
    this.graphqlOperation,
    this.maxCalls,
  });

  /// HTTP method, compared ignoring case.
  final String? method;

  /// Host name, compared ignoring case. `*.example.com` fits subdomains only.
  final String? host;

  /// Path pattern as understood by `NetworkPathPattern.matches`.
  final String? pathPattern;

  /// GraphQL operation name.
  final String? graphqlOperation;

  /// How many calls the rule changes before it stops matching.
  final int? maxCalls;

  @override
  bool operator ==(Object other) =>
      other is NetworkRuleMatch &&
      other.method == method &&
      other.host == host &&
      other.pathPattern == pathPattern &&
      other.graphqlOperation == graphqlOperation &&
      other.maxCalls == maxCalls;

  @override
  int get hashCode =>
      Object.hash(method, host, pathPattern, graphqlOperation, maxCalls);
}

/// What a [NetworkRule] does to a matching request.
@immutable
sealed class NetworkRuleAction {
  const NetworkRuleAction();
}

/// Holds the request back for [delay], then lets it continue.
final class NetworkDelayAction extends NetworkRuleAction {
  const NetworkDelayAction(this.delay);

  final Duration delay;

  @override
  bool operator ==(Object other) =>
      other is NetworkDelayAction && other.delay == delay;

  @override
  int get hashCode => delay.hashCode;
}

/// The network failure a [NetworkFailAction] imitates.
enum NetworkFailureKind { noConnection, timeout }

/// Fails the request without sending it.
final class NetworkFailAction extends NetworkRuleAction {
  const NetworkFailAction(this.kind);

  final NetworkFailureKind kind;

  @override
  bool operator ==(Object other) =>
      other is NetworkFailAction && other.kind == kind;

  @override
  int get hashCode => kind.hashCode;
}

/// Answers the request with a fake response without sending it.
final class NetworkRespondAction extends NetworkRuleAction {
  const NetworkRespondAction({
    this.statusCode = 200,
    this.headers = const {},
    this.body,
    this.delay = Duration.zero,
  });

  final int statusCode;
  final Map<String, String> headers;
  final Object? body;
  final Duration delay;

  @override
  bool operator ==(Object other) =>
      other is NetworkRespondAction &&
      other.statusCode == statusCode &&
      const MapEquality<String, String>().equals(other.headers, headers) &&
      const DeepCollectionEquality().equals(other.body, body) &&
      other.delay == delay;

  @override
  int get hashCode => Object.hash(
        statusCode,
        const MapEquality<String, String>().hash(headers),
        const DeepCollectionEquality().hash(body),
        delay,
      );
}

/// A change of network behavior for the requests that fit [match].
@immutable
final class NetworkRule {
  const NetworkRule({
    required this.id,
    required this.name,
    required this.match,
    required this.action,
    this.enabled = true,
  });

  /// Preset that fails every request as if there were no network.
  const NetworkRule.offline()
      : id = 'offline',
        name = 'Offline',
        match = const NetworkRuleMatch(),
        action = const NetworkFailAction(NetworkFailureKind.noConnection),
        enabled = true;

  /// Preset that delays every request.
  NetworkRule.slowNetwork({Duration delay = const Duration(seconds: 2)})
      : id = 'slow-network',
        name = 'Slow network',
        match = const NetworkRuleMatch(),
        action = NetworkDelayAction(delay),
        enabled = true;

  final String id;
  final String name;
  final NetworkRuleMatch match;
  final NetworkRuleAction action;
  final bool enabled;

  NetworkRule copyWith({
    String? id,
    String? name,
    NetworkRuleMatch? match,
    NetworkRuleAction? action,
    bool? enabled,
  }) =>
      NetworkRule(
        id: id ?? this.id,
        name: name ?? this.name,
        match: match ?? this.match,
        action: action ?? this.action,
        enabled: enabled ?? this.enabled,
      );

  @override
  bool operator ==(Object other) =>
      other is NetworkRule &&
      other.id == id &&
      other.name == name &&
      other.match == match &&
      other.action == action &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(id, name, match, action, enabled);
}

/// The parts of an outgoing request that rules are matched against.
@immutable
final class NetworkRuleRequest {
  const NetworkRuleRequest({
    required this.method,
    required this.uri,
    this.readBody,
  });

  final String method;
  final Uri uri;

  /// Returns the request body. Called only to match a GraphQL operation.
  final Object? Function()? readBody;
}

/// The rule that applies to a request.
@immutable
final class NetworkRuleHit {
  const NetworkRuleHit(this.rule);

  final NetworkRule rule;

  /// Marker describing the rule for log metadata.
  Map<String, Object?> toMeta() => {
        'id': rule.id,
        'name': rule.name,
        'action': switch (rule.action) {
          NetworkDelayAction() => 'delay',
          NetworkFailAction() => 'fail',
          NetworkRespondAction() => 'respond',
        },
      };
}
