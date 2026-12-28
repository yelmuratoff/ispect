import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';

enum PausedRequestChoice { send, respond, fail }

enum PausedRequestField { method, url, headers, body, status, responseBody }

enum PausedRequestError { method, url, headers, json, status }

/// The edits and the decision for one paused request.
final class PausedRequestController extends ChangeNotifier {
  PausedRequestController({this.request, ISpectNetworkRules? rules})
    : _rules = rules ?? ISpectNetworkRules.shared {
    _fill();
    _subscription = _rules.changes.listen((_) => _refresh());
    if (isWaiting) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
    }
  }

  static const _encoder = JsonEncoder.withIndent('  ');

  final PausedNetworkRequest? request;
  final ISpectNetworkRules _rules;
  late final StreamSubscription<void> _subscription;
  Timer? _ticker;

  final Map<PausedRequestField, String> _text = {};
  final Map<PausedRequestField, String> _initialText = {};
  final Set<PausedRequestError> _errors = {};
  PausedRequestChoice _choice = PausedRequestChoice.send;
  NetworkFailureKind _failure = NetworkFailureKind.noConnection;
  bool _decided = false;

  PausedRequestChoice get choice => _choice;

  NetworkFailureKind get failure => _failure;

  bool get isWaiting => !_decided && _rules.paused.contains(request);

  int get secondsLeft {
    final left = request?.deadline.difference(DateTime.now()) ?? Duration.zero;
    return left.isNegative ? 0 : (left.inMilliseconds / 1000).ceil();
  }

  bool get isBodyEditable {
    final body = request?.request.body;
    return body == null || body is JsonReplayBody || body is TextReplayBody;
  }

  String text(PausedRequestField field) => _text[field] ?? '';

  bool hasError(PausedRequestError error) => _errors.contains(error);

  void setText(PausedRequestField field, String value) => _text[field] = value;

  void setChoice(PausedRequestChoice value) {
    _choice = value;
    _errors.clear();
    notifyListeners();
  }

  void setFailure(NetworkFailureKind value) {
    _failure = value;
    notifyListeners();
  }

  /// Applies the decision. Returns `false` when the input has errors.
  bool submit() {
    final paused = request;
    if (paused == null || !isWaiting) return true;
    _errors.clear();
    final decision = switch (_choice) {
      PausedRequestChoice.send => _send(paused.request),
      PausedRequestChoice.respond => _respond(),
      PausedRequestChoice.fail => FailPausedRequest(_failure),
    };
    if (decision == null) {
      notifyListeners();
      return false;
    }
    _decided = true;
    paused.complete(decision);
    return true;
  }

  void _fill() {
    _text[PausedRequestField.status] = '200';
    final original = request?.request;
    if (original == null) return;
    _text
      ..[PausedRequestField.method] = original.method
      ..[PausedRequestField.url] = '${original.uri}'
      ..[PausedRequestField.headers] = [
        for (final MapEntry(:key, :value) in original.headers.entries)
          '$key: $value',
      ].join('\n')
      ..[PausedRequestField.body] = switch (original.body) {
        JsonReplayBody(:final value) => _encoder.convert(value),
        TextReplayBody(:final text) => text,
        _ => '',
      };
    _initialText.addAll(_text);
  }

  bool _isUntouched(PausedRequestField field) =>
      _text[field] == _initialText[field];

  PausedRequestDecision? _send(NetworkReplayRequest original) {
    final method = text(PausedRequestField.method).trim();
    if (method.isEmpty || method.contains(RegExp(r'\s'))) {
      _errors.add(PausedRequestError.method);
    }
    var uri = original.uri;
    if (!_isUntouched(PausedRequestField.url)) {
      final parsed = Uri.tryParse(text(PausedRequestField.url).trim());
      if (parsed != null &&
          (parsed.isScheme('http') || parsed.isScheme('https')) &&
          parsed.host.isNotEmpty) {
        uri = parsed;
      } else {
        _errors.add(PausedRequestError.url);
      }
    }
    var headers = original.headers;
    if (!_isUntouched(PausedRequestField.headers)) {
      final parsed = _parseHeaders();
      if (parsed == null) {
        _errors.add(PausedRequestError.headers);
      } else {
        headers = parsed;
      }
    }
    var body = original.body;
    if (isBodyEditable && !_isUntouched(PausedRequestField.body)) {
      final edited = text(PausedRequestField.body);
      if (edited.isEmpty) {
        body = null;
      } else if (body is JsonReplayBody) {
        try {
          body = JsonReplayBody(jsonDecode(edited));
        } on FormatException {
          _errors.add(PausedRequestError.json);
        }
      } else {
        body = TextReplayBody(edited);
      }
    }
    if (_errors.isNotEmpty) return null;
    return ContinuePausedRequest(
      NetworkReplayRequest(
        method: method.toUpperCase(),
        uri: uri,
        headers: headers,
        body: body,
      ),
    );
  }

  PausedRequestDecision? _respond() {
    final status = int.tryParse(text(PausedRequestField.status).trim());
    if (status == null || status < 100 || status > 599) {
      _errors.add(PausedRequestError.status);
      return null;
    }
    final body = text(PausedRequestField.responseBody);
    Object? decoded = body.isEmpty ? null : body;
    var headers = const <String, String>{};
    try {
      final json = jsonDecode(body);
      if (json is Map || json is List) {
        decoded = json;
        headers = const {'content-type': 'application/json'};
      }
    } on FormatException {
      headers = const {};
    }
    return RespondToPausedRequest(
      NetworkRespondAction(statusCode: status, headers: headers, body: decoded),
    );
  }

  Map<String, String>? _parseHeaders() {
    final headers = <String, String>{};
    for (final line in const LineSplitter().convert(
      text(PausedRequestField.headers),
    )) {
      if (line.trim().isEmpty) continue;
      final colon = line.indexOf(':');
      final name = colon < 0 ? '' : line.substring(0, colon).trim();
      if (name.isEmpty || name.contains(' ')) return null;
      headers[name] = line.substring(colon + 1).trim();
    }
    return headers;
  }

  void _refresh() {
    if (!isWaiting) _ticker?.cancel();
    notifyListeners();
  }

  /// Lets the request continue unchanged if no decision was made.
  @override
  void dispose() {
    _ticker?.cancel();
    unawaited(_subscription.cancel());
    request?.complete(const ContinuePausedRequest());
    super.dispose();
  }
}
