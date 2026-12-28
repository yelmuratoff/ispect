import 'dart:convert';

import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

final _requestedAt = DateTime.utc(2026, 1, 2, 3, 4, 5);

ISpectLogData _httpLog(
  ISpectLogType type, {
  required Map<String, dynamic> meta,
  String method = 'GET',
  String target = 'https://api.example.com/users',
  int? durationMs,
  DateTime? time,
  Object? exception,
}) =>
    ISpectLogData(
      '$method $target',
      key: type.key,
      time: time ?? _requestedAt,
      exception: exception,
      additionalData: {
        TraceKeys.category: TraceCategoryIds.network,
        TraceKeys.operation: method,
        TraceKeys.target: target,
        if (durationMs != null) TraceKeys.durationMs: durationMs,
        TraceKeys.meta: meta,
      },
    );

ISpectLogData _request({
  Map<String, Object?> data = const {},
  String method = 'GET',
  String target = 'https://api.example.com/users',
  DateTime? time,
}) =>
    _httpLog(
      ISpectLogType.httpRequest,
      method: method,
      target: target,
      time: time,
      meta: {
        NetworkJsonKeys.requestData: {
          NetworkJsonKeys.method: method,
          NetworkJsonKeys.url: target,
          ...data,
        },
      },
    );

ISpectLogData _response({Map<String, Object?> data = const {}}) => _httpLog(
      ISpectLogType.httpResponse,
      durationMs: 120,
      time: _requestedAt.add(const Duration(milliseconds: 120)),
      meta: {
        NetworkJsonKeys.statusCode: 200,
        NetworkJsonKeys.responseData: {
          NetworkJsonKeys.statusCode: 200,
          ...data,
        },
      },
    );

NetworkTransaction _transaction({
  String id = 'req-1',
  ISpectLogData? request,
  ISpectLogData? response,
  ISpectLogData? error,
}) =>
    NetworkTransaction(
      requestId: id,
      request: request ?? _request(),
      response: response,
      error: error,
    );

Map<String, dynamic> _log(String document) =>
    (jsonDecode(document) as Map<String, dynamic>)['log']
        as Map<String, dynamic>;

List<Map<String, dynamic>> _entries(String document) =>
    (_log(document)['entries'] as List<dynamic>).cast<Map<String, dynamic>>();

Map<String, dynamic> _part(Map<String, dynamic> entry, String key) =>
    entry[key] as Map<String, dynamic>;

ISpectLogData _ruledResponse(String name) => _httpLog(
      ISpectLogType.httpResponse,
      durationMs: 120,
      meta: {
        NetworkJsonKeys.statusCode: 200,
        NetworkJsonKeys.networkRule: {
          'id': 'rule-1',
          'name': name,
          'action': 'respond',
        },
      },
    );

void main() {
  tearDown(ISpectRedaction.reset);

  test('marks only the entries an ISpect rule changed', () async {
    final document = await HarExporter.export([
      _transaction(response: _ruledResponse('Empty list')),
      _transaction(id: 'req-2', response: _response()),
      _transaction(
        id: 'req-3',
        error: _httpLog(
          ISpectLogType.httpError,
          meta: {
            NetworkJsonKeys.networkRule: {
              'id': 'rule-2',
              'name': 'Offline',
              'action': 'fail',
            },
          },
        ),
      ),
    ]);

    final [responded, untouched, failed] = _entries(document);
    expect(responded['_ispectNetworkRule'], {
      'id': 'rule-1',
      'name': 'Empty list',
      'action': 'respond',
    });
    expect(
      responded['comment'],
      'Changed by ISpect rule "Empty list" (respond).',
    );
    expect(untouched, isNot(contains('_ispectNetworkRule')));
    expect(untouched, isNot(contains('comment')));
    expect(failed['comment'], 'Changed by ISpect rule "Offline" (fail).');
  });

  test('masks a secret in a rule name', () async {
    final document = await HarExporter.export([
      _transaction(
        response: _ruledResponse(
          'https://api.example.com/users?token=RULE_NAME_SECRET',
        ),
      ),
    ]);

    expect(document, isNot(contains('RULE_NAME_SECRET')));
    expect(_entries(document).single, contains('_ispectNetworkRule'));
  });

  test('maps a successful request to a HAR 1.2 entry', () async {
    final document = await HarExporter.export([
      _transaction(
        request: _request(
          data: {
            NetworkJsonKeys.queryParameters: {'page': '2'},
            NetworkJsonKeys.headers: {'accept': 'application/json'},
          },
        ),
        response: _response(
          data: {
            NetworkJsonKeys.statusMessage: 'OK',
            NetworkJsonKeys.headers: {
              'Content-Type': ['application/json'],
            },
            NetworkJsonKeys.data: {'total': 3},
          },
        ),
      ),
    ]);

    final log = _log(document);
    expect(log['version'], '1.2');
    expect(log['creator'], {'name': 'ISpect', 'version': '8'});
    expect(_entries(document).single, {
      'startedDateTime': '2026-01-02T03:04:05.000Z',
      'time': 120,
      'request': {
        'method': 'GET',
        'url': 'https://api.example.com/users?page=2',
        'httpVersion': '',
        'cookies': <Object?>[],
        'headers': [
          {'name': 'accept', 'value': 'application/json'},
        ],
        'queryString': [
          {'name': 'page', 'value': '2'},
        ],
        'headersSize': -1,
        'bodySize': -1,
      },
      'response': {
        'status': 200,
        'statusText': 'OK',
        'httpVersion': '',
        'cookies': <Object?>[],
        'headers': [
          {'name': 'Content-Type', 'value': 'application/json'},
        ],
        'content': {
          'size': 11,
          'mimeType': 'application/json',
          'text': '{"total":3}',
        },
        'redirectURL': '',
        'headersSize': -1,
        'bodySize': -1,
      },
      'cache': <String, Object?>{},
      'timings': {'send': 0, 'wait': 120, 'receive': 0},
      '_ispectRequestId': 'req-1',
    });
  });

  group('redaction', () {
    const token = 'Bearer raw-secret-token';
    final transaction = _transaction(
      request: _request(
        data: {
          NetworkJsonKeys.queryParameters: {'access_token': 'raw-secret-query'},
          NetworkJsonKeys.headers: {'Authorization': token},
          NetworkJsonKeys.data: {'password': 'raw-secret-body'},
        },
      ),
      response: _response(
        data: {
          NetworkJsonKeys.headers: {
            'set-cookie': ['sid=raw-secret-cookie'],
          },
        },
      ),
    );

    test('masks headers, query values and bodies', () async {
      final document = await HarExporter.export([transaction]);

      expect(document, isNot(contains('raw-secret')));
      expect(
        document,
        isNot(contains(base64Encode(utf8.encode(token)))),
      );
      final request = _part(_entries(document).single, 'request');
      expect(request['headers'], [
        {'name': 'Authorization', 'value': contains('REDACTED')},
      ]);
      expect(request['queryString'], [
        {'name': 'access_token', 'value': contains('REDACTED')},
      ]);
      expect(Uri.tryParse(request['url'] as String), isNotNull);
    });

    test('masks secrets inside the target URL', () async {
      final document = await HarExporter.export([
        _transaction(
          request: _request(
            target: 'https://user:raw-secret@api.example.com/a'
                '?access_token=raw-secret-query',
          ),
        ),
      ]);

      expect(document, isNot(contains('raw-secret')));
    });

    test('keeps values when it is turned off for the call', () async {
      final document = await HarExporter.export(
        [transaction],
        enableRedaction: false,
      );

      expect(document, contains(token));
      expect(document, contains('raw-secret-query'));
    });

    test('keeps the policy that was active at the call', () async {
      final pending = HarExporter.export([transaction]);
      ISpectRedaction.enabled = false;

      expect(await pending, isNot(contains('raw-secret')));
    });
  });

  test('writes status 0 for a pending request', () async {
    final document = await HarExporter.export([_transaction()]);

    final entry = _entries(document).single;
    expect(entry['time'], 0);
    final response = _part(entry, 'response');
    expect(response['status'], 0);
    expect(response.containsKey('_error'), isFalse);
  });

  test('writes the reason for a request without a response', () async {
    final document = await HarExporter.export([
      _transaction(
        error: _httpLog(
          ISpectLogType.httpError,
          durationMs: 40,
          exception: Exception('Connection refused'),
          meta: {NetworkJsonKeys.errorData: <String, Object?>{}},
        ),
      ),
    ]);

    final entry = _entries(document).single;
    expect(entry['time'], 40);
    expect(entry['_ispectError'], contains('Connection refused'));
    final response = _part(entry, 'response');
    expect(response['status'], 0);
    expect(response['_error'], contains('Connection refused'));
  });

  test('prefers the captured failure message over the error type', () async {
    final document = await HarExporter.export([
      _transaction(
        error: _httpLog(
          ISpectLogType.httpError,
          meta: {
            NetworkJsonKeys.errorData: {
              NetworkJsonKeys.type: 'connectionError',
              NetworkJsonKeys.message: 'Connection refused',
              NetworkJsonKeys.error: 'Exception',
            },
          },
        ),
      ),
    ]);

    expect(_entries(document).single['_ispectError'], 'Connection refused');
  });

  test('keeps the status of an error response', () async {
    final document = await HarExporter.export([
      _transaction(
        error: _httpLog(
          ISpectLogType.httpError,
          durationMs: 40,
          exception: Exception('Bad status'),
          meta: {
            NetworkJsonKeys.statusCode: 404,
            NetworkJsonKeys.errorData: {
              NetworkJsonKeys.response: {
                NetworkJsonKeys.statusMessage: 'Not Found',
                NetworkJsonKeys.data: 'missing',
              },
            },
          },
        ),
      ),
    ]);

    final response = _part(_entries(document).single, 'response');
    expect(response['status'], 404);
    expect(response['statusText'], 'Not Found');
    expect(_part(response, 'content')['text'], 'missing');
    expect(response.containsKey('_error'), isFalse);
  });

  test('converts a local start time to UTC', () async {
    final local = DateTime(2026, 6, 7, 8, 9);
    final document = await HarExporter.export([
      _transaction(request: _request(time: local)),
    ]);

    final started = _entries(document).single['startedDateTime'] as String;
    expect(started, endsWith('Z'));
    expect(DateTime.parse(started), local.toUtc());
  });

  test('counts back from the response without a request log', () async {
    final response = _response();
    final document = await HarExporter.export([
      _transaction(request: response, response: response),
    ]);

    expect(
      _entries(document).single['startedDateTime'],
      '2026-01-02T03:04:05.000Z',
    );
  });

  test('reads bodies captured by Dio and by http', () async {
    final document = await HarExporter.export([
      _transaction(
        id: 'dio',
        request: _request(
          method: 'POST',
          data: {
            NetworkJsonKeys.contentType: 'application/json',
            NetworkJsonKeys.data: {'color': 'green'},
          },
        ),
        response: _response(data: {NetworkJsonKeys.data: 'from dio'}),
      ),
      _transaction(
        id: 'http',
        request: _request(
          method: 'POST',
          data: {
            NetworkJsonKeys.headers: {'content-type': 'text/plain'},
            NetworkJsonKeys.data: 'plain',
          },
        ),
        response: _response(data: {NetworkJsonKeys.body: 'from http'}),
      ),
    ]);

    final [dio, http] = _entries(document);
    expect(_part(dio, 'request')['postData'], {
      'mimeType': 'application/json',
      'text': '{"color":"green"}',
    });
    expect(_part(http, 'request')['postData'], {
      'mimeType': 'text/plain',
      'text': 'plain',
    });
    Object? text(Map<String, dynamic> entry) =>
        _part(_part(entry, 'response'), 'content')['text'];
    expect(text(dio), 'from dio');
    expect(text(http), 'from http');
  });

  test('keeps every value of a repeated query parameter', () async {
    final document = await HarExporter.export([
      _transaction(
        request: _request(
          data: {
            NetworkJsonKeys.queryParameters: {
              'tag': ['a b', 'c&d'],
            },
          },
        ),
      ),
    ]);

    expect(_part(_entries(document).single, 'request')['queryString'], [
      {'name': 'tag', 'value': 'a b'},
      {'name': 'tag', 'value': 'c&d'},
    ]);
  });

  test('exports a URL that cannot be decoded', () async {
    final document = await HarExporter.export([
      _transaction(request: _request(target: 'https://example.com/a?q=%E0%A4')),
      _transaction(id: 'req-2', request: _request(target: 'http://[bad')),
    ]);

    expect(_entries(document), hasLength(2));
  });

  group('limits', () {
    List<NetworkTransaction> transactions(int count) => [
          for (var index = 0; index < count; index++)
            _transaction(id: 'req-$index', response: _response()),
        ];

    test('drops whole entries over the byte limit and counts them', () async {
      const limits = DiagnosticResourceLimits(
        maxExportDocumentBytes: 4096,
        maxLogRecordBytes: 4096,
        maxCapturedValueBytes: 4096,
      );
      final document = await HarExporter.export(
        transactions(30),
        resourceLimits: limits,
      );

      final kept = _entries(document).length;
      expect(utf8.encode(document).length, lessThanOrEqualTo(4096));
      expect(kept, inInclusiveRange(1, 29));
      expect(_log(document)['comment'], contains('${30 - kept} of 30'));
    });

    test('keeps the newest entries when there are too many', () async {
      final document = await HarExporter.export(
        transactions(5),
        maxEntries: 2,
      );

      expect(
        [for (final entry in _entries(document)) entry['_ispectRequestId']],
        ['req-3', 'req-4'],
      );
      expect(_log(document)['comment'], contains('3 of 5'));
    });

    test('rejects an entry limit below one', () {
      expect(
        () => HarExporter.export(transactions(1), maxEntries: 0),
        throwsArgumentError,
      );
    });
  });

  test('writes a valid document without requests', () async {
    expect(_entries(await HarExporter.export(const [])), isEmpty);
  });

  test('does not see transactions added after the call', () async {
    final transactions = [_transaction()];
    final pending = HarExporter.export(transactions);
    transactions.add(_transaction(id: 'later'));

    expect(_entries(await pending), hasLength(1));
  });
}
