import 'dart:convert';
import 'dart:io';

typedef Json = Map<String, Object?>;

const _prefix = 'ext.ispect.';
const _usage =
    'Usage: ispect_session.dart <file> <method> [name=value ...]\n'
    'Methods: getSummary, getLogs, getLog, getTrace, steps\n'
    'Files: a JSON or JSON Lines log export, a .jsonl or .jsonl.gz history '
    'segment';
const _levels = ['critical', 'error', 'warning', 'info', 'debug', 'verbose'];
const _errorKeys = {'error', 'critical', 'exception', 'riverpod-fail'};
const _traceFields = [
  'category',
  'source',
  'operation',
  'target',
  'durationMs',
  'success',
  'correlationId',
  'transactionId',
];
const _defaultLimit = 50;
const _maxLimit = 200;
const _maxText = 512;
const _maxField = 256;
const _maxStepError = 200;
final _lineBreaks = RegExp(r'[\r\n\v\f\u0085\u2028\u2029]+');
final _queryStart = RegExp('[?#]');
final _authority = RegExp('^(?:[A-Za-z][A-Za-z0-9+.-]*:)?//[^/]*');
final _typeName = RegExp(
  r"^(?:Instance of '([A-Za-z]\w*)(?:<.*>)?'"
  r'|((?:[A-Za-z]\w*)?(?:Exception|Error))(?=$|[:\[\(<])'
  r'|([A-Za-z]\w*(?:Exception|Error))(?= ))',
);
final _routeTypeSuffix = RegExp(r' \((?:Page|Popup|Modal|Other|Null)\)$');

typedef _Step = ({String kind, String text, bool isFailure});

void main(List<String> args) {
  if (args.length < 2) return _fail(_usage, code: 64);
  final [path, method, ...pairs] = args;
  final parameters = <String, String>{};
  for (final pair in pairs) {
    final separator = pair.indexOf('=');
    if (separator < 1) {
      return _fail('Expected name=value, got "$pair".\n$_usage', code: 64);
    }
    parameters[pair.substring(0, separator)] = pair.substring(separator + 1);
  }
  try {
    final bytes = File(path).readAsBytesSync();
    final content = utf8.decode(
      path.endsWith('.gz') ? gzip.decode(bytes) : bytes,
      allowMalformed: true,
    );
    final reply = answerSession(readSession(content), method, parameters);
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(reply));
  } on FormatException catch (error) {
    _fail(error.message);
  } on FileSystemException catch (error) {
    _fail('Cannot read $path: ${error.message}');
  }
}

/// Reads the log records of an exported session, oldest first.
List<Json> readSession(String content) {
  final document = _tryDecode(content);
  final records = switch (document) {
    {'logs': final List<Object?> logs} => logs,
    final List<Object?> logs => logs,
    {'time': _} => [document],
    _ => const LineSplitter().convert(content).map(_tryDecode).toList(),
  };
  final logs = [
    for (final record in records)
      if (record is Json && record.containsKey('time')) record,
  ];
  if (logs.isEmpty) {
    throw const FormatException(
      'No log records found. Pass a JSON or JSON Lines log export.',
    );
  }
  return logs;
}

/// Answers [method] over [logs] in the shape of the live `ext.ispect.*` call.
Json answerSession(
  List<Json> logs,
  String method,
  Map<String, String> parameters,
) => switch (method.replaceFirst(_prefix, '')) {
  'getSummary' => _summary(logs),
  'getLogs' => _page(logs, parameters),
  'getLog' => _full(logs[_indexOf(logs, _required(parameters, 'id'))]),
  'getTrace' => _trace(logs, _required(parameters, 'id')),
  'steps' || 'getSteps' => _steps(logs, parameters),
  _ => throw FormatException('Unknown method $method.\n$_usage'),
};

Json _summary(List<Json> logs) {
  final levels = <String, int>{};
  final keys = <String, int>{};
  for (final log in logs) {
    for (final (counts, value) in [(levels, _level(log)), (keys, log['key'])]) {
      if (value is String) counts[value] = (counts[value] ?? 0) + 1;
    }
  }
  final topKeys = keys.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final errors = logs.where(_isError).toList();
  return {
    'entries': logs.length,
    'firstTime': logs.first['time'],
    'lastTime': logs.last['time'],
    'levels': levels,
    'errorCount': errors.length,
    'topKeys': Map.fromEntries(topKeys.take(20)),
    'recentErrors': [
      for (final log in errors.skip(errors.length > 5 ? errors.length - 5 : 0))
        _compact(log),
    ],
  };
}

Json _page(List<Json> logs, Map<String, String> parameters) {
  final afterId = _optional(parameters, 'afterId');
  final beforeId = _optional(parameters, 'beforeId');
  if (afterId != null && beforeId != null) {
    throw const FormatException(
      'Pass afterId to page forward or beforeId to page back, not both.',
    );
  }
  final minLevel = _optional(parameters, 'minLevel');
  if (minLevel != null && !_levels.contains(minLevel)) {
    throw FormatException('minLevel must be one of ${_levels.join(', ')}.');
  }
  final limit = _limit(parameters);
  final detail = parameters['detail'] ?? 'compact';
  if (detail != 'compact' && detail != 'full') {
    throw const FormatException('detail must be compact or full.');
  }
  final keys = {
    for (final key in (parameters['keys'] ?? '').split(','))
      if (key.trim().isNotEmpty) key.trim(),
  };
  final query = parameters['query']?.toLowerCase() ?? '';

  bool matches(Json log) {
    if (minLevel != null) {
      final level = _levels.indexOf(_level(log) ?? '');
      if (level < 0 || level > _levels.indexOf(minLevel)) return false;
    }
    if (keys.isNotEmpty && !keys.contains(log['key'])) return false;
    return query.isEmpty || jsonEncode(log).toLowerCase().contains(query);
  }

  final candidates = afterId != null
      ? logs.skip(_indexOf(logs, afterId) + 1)
      : logs
            .take(beforeId == null ? logs.length : _indexOf(logs, beforeId))
            .toList()
            .reversed;
  final found = candidates.where(matches).take(limit + 1).toList();
  final hasMore = found.length > limit;
  final taken = found.take(limit).toList();
  final page = afterId != null ? taken : taken.reversed.toList();
  return {
    'logs': [
      for (final log in page)
        if (detail == 'full') _full(log) else _compact(log),
    ],
    'hasMore': hasMore,
    'cursor': (afterId != null && hasMore ? page.last : logs.last)['id'],
  };
}

Json _trace(List<Json> logs, String id) {
  final found = logs
      .where((log) {
        final data = _data(log);
        return data['correlationId'] == id || data['transactionId'] == id;
      })
      .take(_maxLimit + 1)
      .toList();
  return {
    'logs': [for (final log in found.take(_maxLimit)) _compact(log)],
    'hasMore': found.length > _maxLimit,
  };
}

int _limit(Map<String, String> parameters) {
  final raw = _optional(parameters, 'limit');
  final limit = raw == null ? _defaultLimit : int.tryParse(raw);
  if (limit == null || limit < 1 || limit > _maxLimit) {
    throw const FormatException('limit must be from 1 to $_maxLimit.');
  }
  return limit;
}

Json _steps(List<Json> logs, Map<String, String> parameters) {
  final limit = _limit(parameters);
  final found = <({DateTime time, int order, Json json})>[];
  for (final (order, log) in logs.indexed) {
    final step = _stepOf(log);
    final time = DateTime.tryParse('${log['time']}');
    if (step == null || time == null) continue;
    final fields = <String, Object?>{
      'logId': log['id'],
      'time': time.toIso8601String(),
      'kind': step.kind,
      'text': step.text.replaceAll(_lineBreaks, ' '),
      'isFailure': step.isFailure,
    };
    found.add((time: time, order: order, json: fields));
  }
  found.sort((a, b) {
    final byTime = a.time.compareTo(b.time);
    return byTime != 0 ? byTime : a.order.compareTo(b.order);
  });
  final hasMore = found.length > limit;
  return {
    'steps': [
      for (final step in found.skip(hasMore ? found.length - limit : 0))
        step.json,
    ],
    'hasMore': hasMore,
  };
}

_Step? _stepOf(Json log) {
  final key = log['key'];
  final message = '${log['message'] ?? ''}';
  if (key == 'route') return _navigationStep(message);
  if (key == 'user-action') {
    return (kind: 'action', text: message, isFailure: false);
  }
  if (key == 'app-lifecycle') {
    return (kind: 'lifecycle', text: message, isFailure: false);
  }
  if (key == 'launch-end') {
    return (kind: 'lifecycle', text: message, isFailure: true);
  }
  if (key == 'app-change') {
    return (kind: 'change', text: message, isFailure: false);
  }
  if (key == 'mark') {
    return (kind: 'mark', text: message, isFailure: false);
  }
  final data = _data(log);
  if (key == 'http-response' ||
      key == 'http-error' ||
      data['category'] == 'network') {
    final meta = _map(data['meta']);
    final status = _status(meta, data);
    if (!_isError(log) && (status == null || status < 400)) return null;
    final url = _url(data);
    if (url != null) {
      return (
        kind: 'request',
        text: _requestText(data, url, status, _map(meta?['network-rule'])),
        isFailure: true,
      );
    }
  }
  if (!_isError(log) || key == 'native-log') return null;
  return (kind: 'error', text: _errorText(log, message), isFailure: true);
}

_Step? _navigationStep(String message) {
  final line = message.split('\n').first;
  final opened = line.startsWith('Push | ') || line.startsWith('Replace | ');
  if (!opened && !line.startsWith('Pop | ')) return null;
  final arrow = line.lastIndexOf(' → ');
  if (arrow < 0) return null;
  final name = line.substring(arrow + 3).replaceFirst(_routeTypeSuffix, '');
  if (name == 'Unknown') return null;
  final verb = opened ? 'Opened' : 'Returned to';
  return (kind: 'navigation', text: '$verb $name', isFailure: false);
}

int? _status(Json? meta, Json data) {
  final code = meta?['status-code'];
  if (code is int) return code;
  final flat = data['statusCode'];
  return flat is int ? flat : null;
}

String? _url(Json data) {
  final target = data['target'];
  if (target is String) return target;
  final nested = _requestData(_map(data['meta']) ?? data)?['url'];
  if (nested is String) return nested;
  final url = data['url'];
  return url is String ? url : null;
}

Json? _requestData(Json payload) {
  final error = _map(payload['error-data']);
  return _map(payload['request-data']) ??
      _map(_map(payload['response-data'])?['request']) ??
      _map(error?['request']) ??
      _map(_map(error?['response'])?['request']);
}

String _requestText(Json data, String url, int? status, Json? rule) {
  final operation = data['operation'];
  final method = operation is String ? operation : data['method'];
  final path = url.split(_queryStart).first.replaceFirst(_authority, '').trim();
  final ruleName = rule?['name'] ?? rule?['id'];
  return [
    if (method is String) method else 'Request',
    if (path.isEmpty) '/' else path,
    'failed',
    if (status != null) '($status)',
    if (ruleName != null) '(caused by ISpect rule "$ruleName")',
  ].join(' ');
}

String _errorText(Json log, String message) {
  final data = _data(log);
  final diagnostic = _string(log['exception']) ?? _string(log['error']);
  final operation = _string(data['operation']);
  final traced = operation == null ? null : _string(data['error']);
  final type = _typeOf(diagnostic) ?? _typeOf(traced);
  if (type != null) return type;

  final trimmed = message.trim();
  var source = trimmed.isNotEmpty ? trimmed : diagnostic?.trim() ?? '';
  if (operation != null &&
      _isBareFailure(source.split(_lineBreaks).first, operation)) {
    final target = _string(data['target']);
    source = [operation, if (target != null) target, 'failed'].join(' ');
  }
  final line = source.split(_lineBreaks).first;
  if (line.isEmpty) return _string(log['key']) ?? 'error';
  return String.fromCharCodes(line.runes.take(_maxStepError));
}

bool _isBareFailure(String line, String operation) =>
    line == 'FAILED' ||
    line == '$operation FAILED' ||
    line.endsWith(') FAILED') &&
        (line.startsWith('(') || line.startsWith('$operation ('));

String? _typeOf(String? diagnostic) {
  if (diagnostic == null) return null;
  final match = _typeName.firstMatch(diagnostic);
  final name = match?.group(1) ?? match?.group(2) ?? match?.group(3);
  final isFamilyOnly =
      (name == 'Exception' || name == 'Error') && name == diagnostic;
  return isFamilyOnly ? null : name;
}

String? _string(Object? value) => value is String ? value : null;

Json? _map(Object? value) => value is Json ? value : null;

Json _full(Json log) => {
  'id': log['id'],
  if (_level(log) case final level?) 'level': level,
  'log': log,
};

Json _compact(Json log) {
  final data = _data(log);
  final failure = log['exception'] ?? log['error'];
  return {
    'id': log['id'],
    'time': log['time'],
    if (_level(log) case final level?) 'level': level,
    if (log['key'] case final String key) 'key': _cut(key, _maxField),
    if (log['message'] case final String text) 'message': _cut(text, _maxText),
    if (failure is String) 'error': _cut(failure, _maxText),
    for (final field in _traceFields)
      if (data[field] case final value? when value is! Map && value is! List)
        field: value is String ? _cut(value, _maxField) : value,
  };
}

bool _isError(Json log) {
  final key = log['key'];
  final level = _level(log);
  return level == 'error' ||
      level == 'critical' ||
      _data(log)['success'] == false ||
      key is String && (_errorKeys.contains(key) || key.endsWith('-error'));
}

String? _level(Json log) {
  final index = int.tryParse('${log['log-level']}');
  return index == null || index < 0 || index >= _levels.length
      ? null
      : _levels[index];
}

Json _data(Json log) => switch (log['additional-data']) {
  final Json data => data,
  _ => const {},
};

String _cut(String text, int length) =>
    text.length <= length ? text : '${text.substring(0, length)}…';

int _indexOf(List<Json> logs, String id) {
  final index = logs.lastIndexWhere((log) => log['id'] == id);
  if (index < 0) {
    throw FormatException('No log with id $id; take ids from getLogs.');
  }
  return index;
}

String? _optional(Map<String, String> parameters, String name) {
  final value = parameters[name];
  return value == null || value.isEmpty ? null : value;
}

String _required(Map<String, String> parameters, String name) =>
    _optional(parameters, name) ??
    (throw FormatException('Missing required parameter "$name".'));

Object? _tryDecode(String text) {
  try {
    return jsonDecode(text);
  } on FormatException {
    return null;
  }
}

void _fail(String message, {int code = 1}) {
  stderr.writeln(message);
  exitCode = code;
}
