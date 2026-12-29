import 'dart:typed_data';

import 'package:ispectify/src/network/rules/network_rule.dart';

const int _maxBodyDepth = 128;
const int _maxBodyNodes = 256 * 1024;

bool isPinnableNetworkRule(NetworkRule rule) {
  final action = rule.action;
  if (action is! NetworkRespondAction) return true;
  final body = action.body;
  return body is! List<int> && _isJsonValue(body);
}

bool _isJsonValue(Object? body) {
  var nodes = 0;
  bool visit(Object? value, int depth) {
    if (++nodes > _maxBodyNodes || depth > _maxBodyDepth) return false;
    return switch (value) {
      null || String() || bool() || int() => true,
      double() => value.isFinite,
      TypedData() => false,
      List<Object?>() => value.every((item) => visit(item, depth + 1)),
      Map<Object?, Object?>() => value.entries.every(
          (entry) => entry.key is String && visit(entry.value, depth + 1),
        ),
      _ => false,
    };
  }

  return visit(body, 0);
}

Map<String, Object?> encodeNetworkRule(NetworkRule rule) => {
      'id': rule.id,
      'name': rule.name,
      'enabled': rule.enabled,
      'match': {
        'method': rule.match.method,
        'host': rule.match.host,
        'pathPattern': rule.match.pathPattern,
        'graphqlOperation': rule.match.graphqlOperation,
        'maxCalls': rule.match.maxCalls,
      },
      'action': switch (rule.action) {
        NetworkDelayAction(:final delay) => {
            'type': 'delay',
            'delay': delay.inMicroseconds,
          },
        NetworkFailAction(:final kind) => {'type': 'fail', 'kind': kind.name},
        NetworkRespondAction(
          :final statusCode,
          :final headers,
          :final body,
          :final delay,
        ) =>
          {
            'type': 'respond',
            'statusCode': statusCode,
            'headers': headers,
            'body': body,
            'delay': delay.inMicroseconds,
          },
        NetworkPauseAction(:final timeout) => {
            'type': 'pause',
            'timeout': timeout.inMicroseconds,
          },
      },
    };

NetworkRule? decodeNetworkRule(Object? source) {
  if (source
      case {
        'id': final String id,
        'name': final String name,
        'enabled': final bool enabled,
        'match': {
          'method': final String? method,
          'host': final String? host,
          'pathPattern': final String? pathPattern,
          'graphqlOperation': final String? graphqlOperation,
          'maxCalls': final int? maxCalls,
        },
        'action': final Object? encodedAction,
      }) {
    final action = _decodeAction(encodedAction);
    if (action == null) return null;
    return NetworkRule(
      id: id,
      name: name,
      enabled: enabled,
      match: NetworkRuleMatch(
        method: method,
        host: host,
        pathPattern: pathPattern,
        graphqlOperation: graphqlOperation,
        maxCalls: maxCalls,
      ),
      action: action,
    );
  }
  return null;
}

NetworkRuleAction? _decodeAction(Object? source) => switch (source) {
      {'type': 'delay', 'delay': final int delay} =>
        NetworkDelayAction(Duration(microseconds: delay)),
      {'type': 'fail', 'kind': final String kind}
          when NetworkFailureKind.values.asNameMap().containsKey(kind) =>
        NetworkFailAction(NetworkFailureKind.values.byName(kind)),
      {
        'type': 'respond',
        'statusCode': final int statusCode,
        'headers': final Map<String, Object?> headers,
        'body': final Object? body,
        'delay': final int delay,
      }
          when headers.values.every((value) => value is String) =>
        NetworkRespondAction(
          statusCode: statusCode,
          headers: Map<String, String>.from(headers),
          body: body,
          delay: Duration(microseconds: delay),
        ),
      {'type': 'pause', 'timeout': final int timeout} =>
        NetworkPauseAction(timeout: Duration(microseconds: timeout)),
      _ => null,
    };
