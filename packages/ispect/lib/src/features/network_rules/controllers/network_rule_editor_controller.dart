import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';

enum NetworkRuleActionKind { respond, delay, fail, pause }

/// The text inputs of the rule editor.
enum NetworkRuleField {
  name,
  method,
  host,
  path,
  operation,
  callLimit,
  status,
  delay,
  headers,
  body,
}

/// Why a rule cannot be saved, in the order the fields appear.
enum NetworkRuleError {
  callLimit(NetworkRuleField.callLimit),
  status(NetworkRuleField.status),
  delay(NetworkRuleField.delay),
  headers(NetworkRuleField.headers),
  json(NetworkRuleField.body),
  masked(NetworkRuleField.body);

  const NetworkRuleError(this.field);

  final NetworkRuleField field;
}

/// Holds the input of the rule editor, checks it and saves the rule.
final class NetworkRuleEditorController extends ChangeNotifier {
  NetworkRuleEditorController({NetworkRule? rule, ISpectNetworkRules? rules})
    : _source = rule,
      _rules = rules ?? ISpectNetworkRules.shared {
    _fill(rule);
    _initialText = Map.of(_text);
    _initialKind = _kind;
    _initialFailure = _failure;
    _maskedPaths = _findMaskedPaths();
  }

  static const _maxDelay = 60000;
  static const _encoder = JsonEncoder.withIndent('  ');
  static final _wholeMarker = RegExp(
    r'''^(\[[^\[\]{}",]*\]|<[^<>]*>|\*+|Instance of '.+')$''',
  );

  final NetworkRule? _source;
  final ISpectNetworkRules _rules;
  final Map<NetworkRuleField, String> _text = {
    for (final field in NetworkRuleField.values) field: '',
  };
  late final Map<NetworkRuleField, String> _initialText;
  late final NetworkRuleActionKind _initialKind;
  late final NetworkFailureKind _initialFailure;
  NetworkRuleActionKind _kind = NetworkRuleActionKind.respond;
  NetworkFailureKind _failure = NetworkFailureKind.noConnection;
  bool _keepMasked = false;
  List<String> _maskedPaths = const [];
  Set<NetworkRuleError> _errors = {};

  bool get isNew => _source == null;

  NetworkRuleActionKind get kind => _kind;

  NetworkFailureKind get failure => _failure;

  bool get keepMasked => _keepMasked;

  /// Body values that still hold a mask.
  List<String> get maskedPaths => _maskedPaths;

  /// Failed checks of the last [save], first field first.
  List<NetworkRuleError> get errors => [
    for (final error in NetworkRuleError.values)
      if (_errors.contains(error)) error,
  ];

  String text(NetworkRuleField field) => _text[field]!;

  NetworkRuleError? errorOf(NetworkRuleField field) =>
      errors.where((error) => error.field == field).firstOrNull;

  /// Whether no condition narrows the rule down.
  bool get matchesEveryRequest => const [
    NetworkRuleField.method,
    NetworkRuleField.host,
    NetworkRuleField.path,
    NetworkRuleField.operation,
  ].every((field) => _optional(field) == null);

  bool get isDirty =>
      _kind != _initialKind ||
      _failure != _initialFailure ||
      !mapEquals(_text, _initialText);

  void setText(NetworkRuleField field, String value) {
    if (_text[field] == value) return;
    _text[field] = value;
    _errors.removeWhere((error) => error.field == field);
    if (field == NetworkRuleField.body) _maskedPaths = _findMaskedPaths();
    notifyListeners();
  }

  void setKind(NetworkRuleActionKind value) {
    _kind = value;
    _errors = {};
    notifyListeners();
  }

  void setFailure(NetworkFailureKind value) {
    _failure = value;
    notifyListeners();
  }

  void setKeepMasked({required bool value}) {
    _keepMasked = value;
    _errors.remove(NetworkRuleError.masked);
    notifyListeners();
  }

  /// Puts the rule into the rule set, or reports [errors] and returns false.
  ///
  /// [anyRequestName] names an unnamed rule that matches every request.
  bool save({String anyRequestName = 'Any request'}) {
    _errors = _check();
    if (_errors.isNotEmpty) {
      notifyListeners();
      return false;
    }
    final method = _optional(NetworkRuleField.method)?.toUpperCase();
    final path = _optional(NetworkRuleField.path);
    final host = _optional(NetworkRuleField.host);
    final operation = _optional(NetworkRuleField.operation);
    final limit = _optional(NetworkRuleField.callLimit);
    _rules.put(
      NetworkRule(
        id: _source?.id ?? 'rule-${DateTime.now().microsecondsSinceEpoch}',
        name:
            _optional(NetworkRuleField.name) ??
            _matchName(method, host, path, operation) ??
            anyRequestName,
        match: NetworkRuleMatch(
          method: method,
          host: host,
          pathPattern: path,
          graphqlOperation: operation,
          maxCalls: limit == null ? null : int.parse(limit),
        ),
        action: _action(),
        enabled: _source?.enabled ?? true,
      ),
    );
    return true;
  }

  void _fill(NetworkRule? rule) {
    _text[NetworkRuleField.status] = '200';
    _text[NetworkRuleField.delay] = '0';
    if (rule == null) return;
    final match = rule.match;
    _text
      ..[NetworkRuleField.name] = rule.name
      ..[NetworkRuleField.method] = match.method ?? ''
      ..[NetworkRuleField.host] = match.host ?? ''
      ..[NetworkRuleField.path] = match.pathPattern ?? ''
      ..[NetworkRuleField.operation] = match.graphqlOperation ?? ''
      ..[NetworkRuleField.callLimit] = match.maxCalls?.toString() ?? '';
    switch (rule.action) {
      case NetworkDelayAction(:final delay):
        _kind = NetworkRuleActionKind.delay;
        _text[NetworkRuleField.delay] = '${delay.inMilliseconds}';
      case NetworkFailAction(:final kind):
        _kind = NetworkRuleActionKind.fail;
        _failure = kind;
      case NetworkRespondAction(
        :final statusCode,
        :final headers,
        :final body,
        :final delay,
      ):
        _text
          ..[NetworkRuleField.status] = '$statusCode'
          ..[NetworkRuleField.delay] = '${delay.inMilliseconds}'
          ..[NetworkRuleField.headers] = [
            for (final MapEntry(:key, :value) in headers.entries)
              '$key: $value',
          ].join('\n')
          ..[NetworkRuleField.body] = _bodyText(body);
      case NetworkPauseAction():
        _kind = NetworkRuleActionKind.pause;
    }
  }

  static String? _matchName(
    String? method,
    String? host,
    String? path,
    String? operation,
  ) {
    final target = host == null || path == null
        ? host ?? path
        : path.startsWith('/')
        ? '$host$path'
        : '$host/$path';
    final parts = [method, target, operation].nonNulls;
    return parts.isEmpty ? null : parts.join(' ');
  }

  static String _bodyText(Object? body) {
    if (body == null) return '';
    if (body is String) return body;
    try {
      return _encoder.convert(body);
    } on Object {
      return '$body';
    }
  }

  String? _optional(NetworkRuleField field) {
    final value = _text[field]!.trim();
    return value.isEmpty ? null : value;
  }

  int? _number(NetworkRuleField field) => int.tryParse(_text[field]!.trim());

  Set<NetworkRuleError> _check() {
    final errors = <NetworkRuleError>{};
    final limit = _number(NetworkRuleField.callLimit);
    if (_optional(NetworkRuleField.callLimit) != null &&
        (limit == null || limit < 1)) {
      errors.add(NetworkRuleError.callLimit);
    }
    if (_kind == NetworkRuleActionKind.fail ||
        _kind == NetworkRuleActionKind.pause) {
      return errors;
    }

    final delay = _number(NetworkRuleField.delay);
    if (delay == null || delay < 0 || delay > _maxDelay) {
      errors.add(NetworkRuleError.delay);
    }
    if (_kind == NetworkRuleActionKind.delay) return errors;

    final status = _number(NetworkRuleField.status);
    if (status == null || status < 100 || status > 599) {
      errors.add(NetworkRuleError.status);
    }
    final headers = _parseHeaders();
    if (headers == null) errors.add(NetworkRuleError.headers);
    if (!_isCapturedBody(headers ?? const {}) &&
        !_isWholeMarker() &&
        _expectsJson(headers ?? const {}) &&
        !_isJson()) {
      errors.add(NetworkRuleError.json);
    } else if (_maskedPaths.isNotEmpty && !_keepMasked) {
      errors.add(NetworkRuleError.masked);
    }
    return errors;
  }

  Map<String, String>? _parseHeaders() {
    final headers = <String, String>{};
    for (final line in const LineSplitter().convert(
      _text[NetworkRuleField.headers]!,
    )) {
      if (line.trim().isEmpty) continue;
      final colon = line.indexOf(':');
      final name = colon < 0 ? '' : line.substring(0, colon).trim();
      if (name.isEmpty || name.contains(' ')) return null;
      headers[name] = line.substring(colon + 1).trim();
    }
    return headers;
  }

  bool _expectsJson(Map<String, String> headers) {
    final body = _text[NetworkRuleField.body]!.trimLeft();
    if (body.isEmpty) return false;
    final contentType = _contentType(headers);
    if (contentType != null) return contentType.contains('json');
    return body.startsWith('{') || body.startsWith('[');
  }

  static String? _contentType(Map<String, String> headers) {
    for (final MapEntry(:key, :value) in headers.entries) {
      if (key.toLowerCase() == 'content-type') return value.toLowerCase();
    }
    return null;
  }

  bool _isCapturedBody(Map<String, String> headers) {
    final source = _source?.action;
    return source is NetworkRespondAction &&
        _text[NetworkRuleField.body] == _initialText[NetworkRuleField.body] &&
        _contentType(headers) == _contentType(source.headers);
  }

  bool _isWholeMarker() {
    if (_maskedPaths.isEmpty) return false;
    final body = _text[NetworkRuleField.body]!.trim();
    return body.endsWith(LogExportOutput.truncatedMarker) ||
        _wholeMarker.hasMatch(body);
  }

  bool _isJson() {
    try {
      jsonDecode(_text[NetworkRuleField.body]!);
      return true;
    } on FormatException {
      return false;
    }
  }

  Object? _decodedBody() {
    final body = _text[NetworkRuleField.body]!;
    if (body.isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      return decoded is Map || decoded is List ? decoded : body;
    } on FormatException {
      return body;
    }
  }

  List<String> _findMaskedPaths() =>
      List.unmodifiable(NetworkRuleDraft.maskedPathsIn(_decodedBody()));

  NetworkRuleAction _action() {
    final delay = Duration(milliseconds: _number(NetworkRuleField.delay) ?? 0);
    switch (_kind) {
      case NetworkRuleActionKind.delay:
        return NetworkDelayAction(delay);
      case NetworkRuleActionKind.fail:
        return NetworkFailAction(_failure);
      case NetworkRuleActionKind.pause:
        final source = _source?.action;
        return source is NetworkPauseAction
            ? source
            : const NetworkPauseAction();
      case NetworkRuleActionKind.respond:
        final source = _source?.action;
        final original = source is NetworkRespondAction ? source : null;
        bool isUntouched(NetworkRuleField field) =>
            original != null && _text[field] == _initialText[field];
        return NetworkRespondAction(
          statusCode: _number(NetworkRuleField.status)!,
          headers: isUntouched(NetworkRuleField.headers)
              ? original!.headers
              : _parseHeaders()!,
          body: isUntouched(NetworkRuleField.body)
              ? original!.body
              : _decodedBody(),
          delay: delay,
        );
    }
  }
}
