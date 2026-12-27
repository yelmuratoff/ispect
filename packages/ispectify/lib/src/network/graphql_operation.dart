import 'dart:convert';

final _token = RegExp(
  r'"""(?:\\"""|[\s\S])*?"""'
  r'|"(?:\\.|[^"\\\n])*"'
  r'|#[^\n\r]*'
  '|[_A-Za-z][_0-9A-Za-z]*'
  r'|[^\s,]',
);

final _name = RegExp('^[_A-Za-z]');

/// Returns the GraphQL operation name of a request [body], or null when the
/// body isn't a named GraphQL operation.
///
/// Accepts a map, a list of maps for a batch, or either of them as JSON text.
String? graphqlOperationName(Object? body) {
  final decoded = body is String ? _decode(body) : body;
  if (decoded is! List) return _operationName(decoded);
  for (final operation in decoded) {
    final name = _operationName(operation);
    if (name != null) return name;
  }
  return null;
}

Object? _decode(String body) {
  try {
    return jsonDecode(body);
  } on FormatException {
    return null;
  }
}

String? _operationName(Object? operation) {
  if (operation is! Map) return null;
  final declared = operation['operationName'];
  if (declared is String && declared.isNotEmpty) return declared;
  final query = operation['query'];
  return query is String ? _nameInDocument(query) : null;
}

String? _nameInDocument(String document) {
  var depth = 0;
  var followsKeyword = false;
  for (final match in _token.allMatches(document)) {
    final token = match[0]!;
    if (token.startsWith('#')) continue;
    if (followsKeyword && _name.hasMatch(token)) return token;
    followsKeyword = depth == 0 &&
        (token == 'query' || token == 'mutation' || token == 'subscription');
    if (token == '{') depth++;
    if (token == '}') depth--;
  }
  return null;
}
