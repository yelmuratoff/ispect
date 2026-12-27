import 'dart:convert';

import 'package:ispectify/ispectify.dart' show kISpectEnabled;
import 'package:ispectify/src/network/graphql_operation.dart';
import 'package:ispectify/src/network/network_log_renderer.dart';
import 'package:ispectify/src/network/network_path_pattern.dart';
import 'package:ispectify/src/network/network_transaction.dart';
import 'package:ispectify/src/network/replay/network_replay_request.dart';
import 'package:ispectify/src/network/rules/network_rule.dart';
import 'package:meta/meta.dart';

/// A mock rule prepared from a captured exchange, for the user to review.
@immutable
final class NetworkRuleDraft {
  const NetworkRuleDraft._(this.rule, this.maskedPaths);

  /// The rule that answers like the captured response.
  final NetworkRule rule;

  /// Body values that were masked or cut in the log, such as
  /// `data.user.email`. They have to be filled in before the rule is used.
  final List<String> maskedPaths;

  static const _omittedHeaders = {
    'content-length',
    'content-encoding',
    'transfer-encoding',
    'set-cookie',
  };

  /// Copies the response of [transaction], or returns `null` when there is
  /// none or without `ISPECT_ENABLED`.
  static NetworkRuleDraft? fromTransaction(NetworkTransaction transaction) {
    if (!kISpectEnabled) return null;
    final log = transaction.response ?? transaction.error;
    final status = transaction.statusCode;
    if (log == null || status == null || status < 100 || status > 599) {
      return null;
    }
    final uri = Uri.tryParse((transaction.url ?? '').split('?').first);
    final method = transaction.method?.toUpperCase();
    if (uri == null || method == null || _isMasked(method)) return null;

    final path = NetworkPathPattern.normalize(uri.path.isEmpty ? '/' : uri.path)
        .split('/')
        .map((segment) => _isMasked(segment) ? '{id}' : segment)
        .join('/');
    final requestBody =
        NetworkLogRenderer.requestPayload(transaction.request)?.body;
    final operation = graphqlOperationName(requestBody);
    final payload = NetworkLogRenderer.responsePayload(log);
    final body = _decoded(payload?.body);

    return NetworkRuleDraft._(
      NetworkRule(
        id: 'mock-${transaction.requestId}',
        name: '$method $path',
        match: NetworkRuleMatch(
          method: method,
          host: uri.host.isEmpty || _isMasked(uri.host.toUpperCase())
              ? null
              : uri.host,
          pathPattern: path,
          graphqlOperation:
              operation == null || _isMasked(operation) ? null : operation,
        ),
        action: NetworkRespondAction(
          statusCode: status,
          headers: _headers(payload?.headers ?? const {}),
          body: body,
        ),
      ),
      List.unmodifiable(maskedPathsIn(body)),
    );
  }

  /// Paths of the values in [body] that are masks rather than real content.
  static List<String> maskedPathsIn(Object? body) {
    final paths = <String>[];
    void visit(Object? value, String path) {
      if (value is String) {
        if (_isMasked(value)) paths.add(path);
      } else if (value is Map<Object?, Object?>) {
        for (final MapEntry(:key, value: item) in value.entries) {
          final name = '$path.$key';
          if (_isMasked('$key')) {
            paths.add(name);
          } else {
            visit(item, name);
          }
        }
      } else if (value is Iterable<Object?>) {
        var index = 0;
        for (final item in value) {
          visit(item, '$path.${index++}');
        }
      }
    }

    visit(body, 'data');
    return paths;
  }

  static bool _isMasked(String value) =>
      NetworkReplayRequestParser.containsMask(value);

  static Object? _decoded(Object? body) {
    if (body is! String) return body;
    try {
      final decoded = jsonDecode(body);
      return decoded is Map || decoded is List ? decoded : body;
    } on FormatException {
      return body;
    }
  }

  static Map<String, String> _headers(Map<String, Object?> captured) {
    final headers = <String, String>{};
    for (final MapEntry(:key, :value) in captured.entries) {
      if (value == null || _omittedHeaders.contains(key.toLowerCase())) {
        continue;
      }
      final text = value is Iterable<Object?> ? value.join(', ') : '$value';
      if (!_isMasked(key) && !_isMasked(text)) headers[key] = text;
    }
    return headers;
  }
}
