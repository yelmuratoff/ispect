import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect_native/ispect_native.dart';
import 'package:ispectify/ispectify.dart';

import 'support/fake_platform.dart';

const _secrets = [
  'synthetic-secret-query',
  'synthetic-secret-token',
  'synthetic-secret-cookie',
  'synthetic-secret-password',
  'synthetic-secret-error',
];

Uint8List _json(Map<String, Object?> value) =>
    Uint8List.fromList(utf8.encode(jsonEncode(value)));

Map<String, Object?> _request(String id, {String path = 'login'}) {
  final body = _json(const {
    'password': 'synthetic-secret-password',
    'harmless': 'harmless-field',
  });
  return {
    'event': 'request',
    'id': id,
    'source': 'okhttp',
    'method': 'POST',
    'url': 'https://api.example.com/$path?token=synthetic-secret-query&page=2',
    'headers': [
      ['Authorization', 'Bearer synthetic-secret-token'],
      ['X-Harmless', 'first-value'],
      ['X-Harmless', 'second-value'],
    ],
    'contentType': 'application/json',
    'body': body,
    'overflowed': false,
    'length': body.length,
  };
}

Map<String, Object?> _response(
  String id, {
  int status = 200,
  bool complete = true,
  bool overflowed = false,
}) {
  final body = _json(const {'result': 'harmless-result'});
  return {
    'event': 'response',
    'id': id,
    'status': status,
    'message': 'Reason',
    'headers': [
      ['Set-Cookie', 'session=synthetic-secret-cookie'],
    ],
    'contentType': 'application/json',
    if (!overflowed) 'body': body,
    'overflowed': overflowed,
    'length': body.length,
    'complete': complete,
    'micros': 5000,
  };
}

Map<String, Object?> _failure(String id, {int? status, String? message}) => {
  'event': 'failure',
  'id': id,
  if (status != null) 'status': status,
  'error': 'java.net.ConnectException',
  if (message != null) 'message': message,
  'micros': 5000,
};

List<ISpectLogData> _entries(ISpectLogger logger, ISpectLogType type) =>
    logger.history.where((entry) => entry.key == type.key).toList();

Map<String, dynamic> _meta(ISpectLogData entry) =>
    entry.additionalData![TraceKeys.meta] as Map<String, dynamic>;

Map<dynamic, dynamic> _data(
  ISpectLogger logger,
  ISpectLogType type,
  String key,
) => _meta(_entries(logger, type).single)[key] as Map;

Map<dynamic, dynamic> _requestData(ISpectLogger logger) =>
    _data(logger, ISpectLogType.httpRequest, NetworkJsonKeys.requestData);

Map<dynamic, dynamic> _responseData(ISpectLogger logger) =>
    _data(logger, ISpectLogType.httpResponse, NetworkJsonKeys.responseData);

Map<dynamic, dynamic> _errorData(ISpectLogger logger) =>
    _data(logger, ISpectLogType.httpError, NetworkJsonKeys.errorData);

String _logged(ISpectLogger logger) => logger.history
    .map((entry) => '${entry.message} ${entry.additionalData}')
    .join();

void main() {
  late FakePlatform platform;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    platform = FakePlatform()..respond(pid: 1);
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Future<ISpectLogger> start([
    ISpectNativeRequestSettings settings = const ISpectNativeRequestSettings(),
  ]) async {
    final logger = platform.newLogger();
    await ISpectNative.testing(
      clock: () => DateTime.fromMillisecondsSinceEpoch(anrTime),
      requests: settings,
    ).start(logger);
    return logger;
  }

  group('logs', () {
    test('a request with its 200', () async {
      final logger = await start();

      await platform.sendRequestEvents([_request('1'), _response('1')]);

      final request = _meta(_entries(logger, ISpectLogType.httpRequest).single);
      final response = _meta(
        _entries(logger, ISpectLogType.httpResponse).single,
      );
      expect(
        response[NetworkJsonKeys.requestId],
        request[NetworkJsonKeys.requestId],
      );
      expect(response[NetworkJsonKeys.statusCode], 200);
      expect(_entries(logger, ISpectLogType.httpError), isEmpty);
      final headers = _requestData(logger)[NetworkJsonKeys.headers] as Map;
      expect(headers['X-Harmless'], 'first-value, second-value');
    });

    test('a 500 as an error', () async {
      final logger = await start();

      await platform.sendRequestEvents([
        _request('1'),
        _response('1', status: 500),
      ]);

      final error = _meta(_entries(logger, ISpectLogType.httpError).single);
      expect(error[NetworkJsonKeys.statusCode], 500);
      expect(_entries(logger, ISpectLogType.httpResponse), isEmpty);
    });

    for (final status in [null, 200]) {
      test('a failure with status $status', () async {
        final logger = await start();

        await platform.sendRequestEvents([
          _request('1'),
          _failure('1', status: status, message: 'Refused'),
        ]);

        final error = _meta(_entries(logger, ISpectLogType.httpError).single);
        expect(error[NetworkJsonKeys.statusCode], status);
        expect(
          _errorData(logger)[NetworkJsonKeys.message],
          'java.net.ConnectException: Refused',
        );
      });
    }

    test('a failure without a message', () async {
      final logger = await start();

      await platform.sendRequestEvents([_request('1'), _failure('1')]);

      expect(
        _errorData(logger)[NetworkJsonKeys.message],
        'java.net.ConnectException',
      );
    });

    test('a partly read body as a response without a body', () async {
      final logger = await start();

      await platform.sendRequestEvents([
        _request('1'),
        _response('1', complete: false),
      ]);

      expect(_responseData(logger).containsKey(NetworkJsonKeys.body), isFalse);
      expect(_entries(logger, ISpectLogType.httpError), isEmpty);
    });

    test('an overflowed body as truncated', () async {
      final logger = await start();

      await platform.sendRequestEvents([
        _request('1'),
        _response('1', overflowed: true),
      ]);

      expect(
        _responseData(logger)[NetworkJsonKeys.body],
        LogExportOutput.truncatedMarker,
      );
    });

    test('two requests answered in reverse order', () async {
      final logger = await start();

      await platform.sendRequestEvents([
        _request('1', path: 'first'),
        _request('2', path: 'second'),
      ]);
      await platform.sendRequestEvents([_response('2'), _response('1')]);

      final requests = _entries(logger, ISpectLogType.httpRequest);
      final responses = _entries(logger, ISpectLogType.httpResponse);
      expect(
        responses.map((entry) => _meta(entry)[NetworkJsonKeys.requestId]),
        requests.reversed.map(
          (entry) => _meta(entry)[NetworkJsonKeys.requestId],
        ),
      );
    });

    test('the same native id with different request ids', () async {
      final first = await start();
      await platform.sendRequestEvents([_request('1')]);
      final second = await start();
      await platform.sendRequestEvents([_request('1')]);

      expect(
        _meta(
          _entries(first, ISpectLogType.httpRequest).single,
        )[NetworkJsonKeys.requestId],
        isNot(
          _meta(
            _entries(second, ISpectLogType.httpRequest).single,
          )[NetworkJsonKeys.requestId],
        ),
      );
    });

    test('nothing for an outcome without a request', () async {
      final logger = await start();

      await platform.sendRequestEvents([_response('1'), _failure('2')]);

      expect(logger.history, isEmpty);
    });

    test('no outcome of the oldest of 257 open requests', () async {
      final logger = await start();

      await platform.sendRequestEvents([
        for (var id = 0; id < 257; id++) _request('$id'),
      ]);
      await platform.sendRequestEvents([_response('0')]);
      expect(_entries(logger, ISpectLogType.httpResponse), isEmpty);

      await platform.sendRequestEvents([_response('1')]);
      expect(_entries(logger, ISpectLogType.httpResponse), hasLength(1));
    });

    test('the rest of a batch with a malformed event, once', () async {
      final logger = await start();
      final malformed = {..._request('2'), 'headers': 'synthetic-secret-token'};

      final reply = await platform.sendRequestEvents([
        _request('1'),
        malformed,
        _response('1'),
      ]);
      await platform.sendRequestEvents([malformed]);

      expect(reply, isNotNull);
      expect(_entries(logger, ISpectLogType.httpResponse), hasLength(1));
      expect(logger.history, hasLength(3));
      for (final secret in _secrets) {
        expect(_logged(logger), isNot(contains(secret)));
      }
    });

    test('nothing for a batch of another session, and answers it', () async {
      await start();
      final earlier = platform.requestSession;
      final current = await start();

      final reply = await platform.sendRequestEvents(
        [_request('1')],
        dropped: 3,
        session: earlier,
      );

      expect(reply, isNotNull);
      expect(_entries(current, ISpectLogType.httpRequest), isEmpty);
      expect(_entries(current, ISpectLogType.warning), isEmpty);
      expect(_entries(current, ISpectLogType.error), isEmpty);

      await platform.sendRequestEvents([_request('1')]);

      expect(_entries(current, ISpectLogType.httpRequest), hasLength(1));
    });

    test('a batch without a session as malformed', () async {
      final logger = await start();

      final reply = await platform.sendRequestBatch({
        'events': [_request('1')],
        'dropped': 0,
      });

      expect(reply, isNotNull);
      expect(_entries(logger, ISpectLogType.httpRequest), isEmpty);
      expect(logger.history, hasLength(1));
    });

    test('a warning for lost events', () async {
      final logger = await start();

      await platform.sendRequestEvents(const [], dropped: 3);

      expect(
        _entries(logger, ISpectLogType.warning).single.message,
        contains('ispect_native lost 3 events of native requests'),
      );
    });
  });

  group('redaction', () {
    Future<ISpectLogger> exchange(ISpectNativeRequestSettings settings) async {
      final logger = await start(settings);
      await platform.sendRequestEvents([
        _request('1'),
        _response('1'),
        _request('2'),
        _failure(
          '2',
          message:
              'Refused https://api.example.com/?token=synthetic-secret-error',
        ),
      ]);
      return logger;
    }

    test('masks secrets and keeps harmless values', () async {
      final logger = await exchange(const ISpectNativeRequestSettings());

      for (final secret in _secrets) {
        expect(_logged(logger), isNot(contains(secret)));
      }
      expect(_logged(logger), contains('first-value'));
      expect(_logged(logger), contains('harmless-field'));
      expect(_logged(logger), contains('harmless-result'));
    });

    test('keeps every value when off', () async {
      final logger = await exchange(
        const ISpectNativeRequestSettings(enableRedaction: false),
      );

      for (final secret in _secrets) {
        expect(_logged(logger), contains(secret));
      }
    });
  });

  group('listen', () {
    final limit = DiagnosticResourceLimits.balanced.maxNetworkBodyBytes;
    final cases = <String, (ISpectNativeRequestSettings, int, int)>{
      'by default': (const ISpectNativeRequestSettings(), limit, limit),
      'with its own limit': (
        const ISpectNativeRequestSettings(
          resourceLimits: DiagnosticResourceLimits(maxNetworkBodyBytes: 64),
        ),
        64,
        64,
      ),
      'without printed bodies': (
        const ISpectNativeRequestSettings(
          printRequestData: false,
          printResponseData: false,
          printErrorData: false,
        ),
        0,
        0,
      ),
    };

    for (final MapEntry(key: name, value: (settings, request, response))
        in cases.entries) {
      test('asks for bodies $name', () async {
        await start(settings);

        final call = platform.requestCalls.single;
        expect(call.method, 'listen');
        expect(call.arguments, {
          'session': isA<String>(),
          'requestBodyBytes': request,
          'responseBodyBytes': response,
        });
      });
    }

    test('carries a new session on each start', () async {
      await start();
      final first = platform.requestSession;
      await start();

      expect(platform.requestSession, isNot(first));
    });

    test('is not called when requests are disabled', () async {
      await start(const ISpectNativeRequestSettings(enabled: false));

      expect(platform.requestCalls, isEmpty);
    });

    test('happens once', () async {
      final native = platform.nativeAt(anrTime);
      final logger = platform.newLogger();

      await native.start(logger);
      await native.start(logger);

      expect(platform.requestCalls, hasLength(1));
    });

    final failures = <String, void Function()>{
      'a missing plugin': () => platform.unregisterRequests(),
      'a failing listen': () => platform.answerRequests(fails: true),
    };

    for (final MapEntry(key: name, value: sabotage) in failures.entries) {
      test('after $name still reports launch ends', () async {
        await platform.launch(pid: 9027, at: anrTime - 60000);
        sabotage();

        final (native, logger) = await platform.launch(
          pid: 9100,
          at: anrTime + 60000,
          exits: [anrExit],
        );

        expect(await native.load(), hasLength(1));
        expect(ends(logger), hasLength(1));
        expect(errors(logger), hasLength(1));
      });
    }

    test('still logs requests after a failing open', () async {
      platform.fail();
      final logger = await start();

      await platform.sendRequestEvents([_request('1'), _response('1')]);

      expect(_entries(logger, ISpectLogType.httpResponse), hasLength(1));
    });
  });
}
