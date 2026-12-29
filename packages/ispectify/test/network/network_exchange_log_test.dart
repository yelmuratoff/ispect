import 'dart:convert';
import 'dart:typed_data';

import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

final class _Settings extends BaseNetworkInterceptorSettings {
  const _Settings({
    super.enableRedaction,
    super.logRequests,
    super.logResponses,
    super.printResponseData,
    super.printResponseHeaders,
    super.printResponseMessage,
    super.printErrorData,
    super.printErrorHeaders,
    super.printErrorMessage,
    super.printRequestData,
    super.printRequestHeaders,
  });

  @override
  BaseNetworkInterceptorSettings copyWith({
    bool? enabled,
    bool? enableRedaction,
    DiagnosticCaptureMode? captureMode,
    DiagnosticResourceLimits? resourceLimits,
    bool inheritResourceLimits = false,
    bool? logRequests,
    bool? logResponses,
    bool? printResponseData,
    bool? printResponseHeaders,
    bool? printResponseMessage,
    bool? printErrorData,
    bool? printErrorHeaders,
    bool? printErrorMessage,
    bool? printRequestData,
    bool? printRequestHeaders,
    AnsiPen? requestPen,
    AnsiPen? responsePen,
    AnsiPen? errorPen,
  }) =>
      this;
}

const _secrets = [
  'synthetic-secret-query',
  'synthetic-secret-token',
  'synthetic-secret-cookie',
  'synthetic-secret-password',
  'synthetic-secret-error',
];

CapturedBody _json(Map<String, Object?> value) {
  final bytes = Uint8List.fromList(utf8.encode(jsonEncode(value)));
  return CapturedBody(
    contentType: 'application/json',
    length: bytes.length,
    bytes: bytes,
  );
}

void main() {
  late ISpectLogger logger;

  setUp(() {
    logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
  });

  tearDown(() => logger.dispose());

  NetworkExchangeLog exchange([_Settings settings = const _Settings()]) =>
      NetworkExchangeLog(
        logger: logger,
        settings: settings,
        source: 'test-client',
        method: 'post',
        uri: Uri.parse(
          'https://api.example.com/login?token=synthetic-secret-query&page=2',
        ),
      );

  void send(NetworkExchangeLog log) => log.request(
        headers: const {
          'Authorization': 'Bearer synthetic-secret-token',
          'X-Harmless': 'harmless-header',
        },
        body: _json(const {
          'password': 'synthetic-secret-password',
          'harmless': 'harmless-field',
        }),
      );

  void answer(NetworkExchangeLog log, int status, {bool complete = true}) =>
      log.response(
        statusCode: status,
        statusMessage: 'Reason',
        duration: const Duration(milliseconds: 5),
        headers: const {'Set-Cookie': 'session=synthetic-secret-cookie'},
        body: _json(const {'result': 'harmless-result'}),
        complete: complete,
      );

  void fail(NetworkExchangeLog log) => log.failure(
        'Refused https://api.example.com/?token=synthetic-secret-error',
        duration: const Duration(milliseconds: 5),
      );

  List<ISpectLogData> entries(ISpectLogType type) =>
      logger.history.where((entry) => entry.key == type.key).toList();

  Map<String, dynamic> meta(ISpectLogData entry) =>
      entry.additionalData![TraceKeys.meta] as Map<String, dynamic>;

  Map<dynamic, dynamic> requestData() =>
      meta(entries(ISpectLogType.httpRequest).single)[
          NetworkJsonKeys.requestData] as Map;

  Map<dynamic, dynamic> responseData() =>
      meta(entries(ISpectLogType.httpResponse).single)[
          NetworkJsonKeys.responseData] as Map;

  Map<dynamic, dynamic> errorData() =>
      meta(entries(ISpectLogType.httpError).single)[NetworkJsonKeys.errorData]
          as Map;

  String logged() => logger.history
      .map((entry) => '${entry.message} ${entry.additionalData}')
      .join();

  test('a 200 is a response paired with its request', () {
    final log = exchange();
    send(log);
    answer(log, 200);

    final response = meta(entries(ISpectLogType.httpResponse).single);
    expect(response[NetworkJsonKeys.requestId], log.requestId);
    final request = meta(entries(ISpectLogType.httpRequest).single);
    expect(request[NetworkJsonKeys.requestId], log.requestId);
    expect(response[NetworkJsonKeys.statusCode], 200);
    expect(
      responseData()[NetworkJsonKeys.request],
      isA<Map<dynamic, dynamic>>(),
    );
    expect(entries(ISpectLogType.httpError), isEmpty);
  });

  test('a 404 is an error with its status', () {
    final log = exchange();
    send(log);
    answer(log, 404);

    final error = meta(entries(ISpectLogType.httpError).single);
    expect(error[NetworkJsonKeys.requestId], log.requestId);
    expect(error[NetworkJsonKeys.statusCode], 404);
    expect(entries(ISpectLogType.httpResponse), isEmpty);
  });

  test('a failure is an error without a status', () {
    final log = exchange();
    send(log);
    fail(log);

    final error = meta(entries(ISpectLogType.httpError).single);
    expect(error[NetworkJsonKeys.requestId], log.requestId);
    expect(error.containsKey(NetworkJsonKeys.statusCode), isFalse);
    expect(errorData()[NetworkJsonKeys.message], contains('Refused'));
  });

  test('a failed read of a response is an error with its status', () {
    final log = exchange();
    send(log);
    log.failure(
      'Reading failed',
      duration: const Duration(milliseconds: 5),
      statusCode: 200,
    );

    final error = meta(entries(ISpectLogType.httpError).single);
    expect(error[NetworkJsonKeys.requestId], log.requestId);
    expect(error[NetworkJsonKeys.statusCode], 200);
    expect(entries(ISpectLogType.httpResponse), isEmpty);
  });

  test('secrets are masked and harmless values stay', () {
    final ok = exchange();
    send(ok);
    answer(ok, 200);
    final failed = exchange();
    send(failed);
    fail(failed);

    for (final secret in _secrets) {
      expect(logged(), isNot(contains(secret)));
    }
    expect(logged(), contains('harmless-header'));
    expect(logged(), contains('harmless-field'));
    expect(logged(), contains('harmless-result'));
  });

  test('every value stays with redaction off', () {
    const settings = _Settings(enableRedaction: false);
    final ok = exchange(settings);
    send(ok);
    answer(ok, 200);
    final failed = exchange(settings);
    send(failed);
    fail(failed);

    for (final secret in _secrets) {
      expect(logged(), contains(secret));
    }
  });

  test('a second request is ignored', () {
    final log = exchange();
    send(log);
    log.request(headers: const {'X-Second': 'second-header'});
    answer(log, 200);

    expect(entries(ISpectLogType.httpRequest), hasLength(1));
    final request = responseData()[NetworkJsonKeys.request] as Map;
    final headers = request[NetworkJsonKeys.headers] as Map;
    expect(headers['X-Harmless'], 'harmless-header');
    expect(headers.containsKey('X-Second'), isFalse);
  });

  test('details are part of the request', () {
    exchange().request(
      details: const {NetworkJsonKeys.persistentConnection: true},
    );

    expect(requestData()[NetworkJsonKeys.persistentConnection], isTrue);
  });

  test('logRequests off keeps the request for the response', () {
    final log = exchange(const _Settings(logRequests: false));
    send(log);
    answer(log, 200);

    expect(entries(ISpectLogType.httpRequest), isEmpty);
    final request = responseData()[NetworkJsonKeys.request] as Map;
    expect(request[NetworkJsonKeys.data], contains('harmless'));
  });

  test('logResponses off drops responses and keeps errors', () {
    const settings = _Settings(logResponses: false);
    final ok = exchange(settings);
    send(ok);
    answer(ok, 200);
    final missing = exchange(settings);
    send(missing);
    answer(missing, 404);

    expect(entries(ISpectLogType.httpResponse), isEmpty);
    expect(entries(ISpectLogType.httpError), hasLength(1));
  });

  test('the request switches leave out data and headers', () {
    send(
      exchange(
        const _Settings(printRequestData: false, printRequestHeaders: false),
      ),
    );

    expect(requestData().containsKey(NetworkJsonKeys.data), isFalse);
    expect(requestData().containsKey(NetworkJsonKeys.headers), isFalse);
  });

  test('the response switches leave out data, headers and message', () {
    final log = exchange(
      const _Settings(
        printResponseData: false,
        printResponseHeaders: false,
        printResponseMessage: false,
      ),
    );
    answer(log, 200);

    expect(responseData().containsKey(NetworkJsonKeys.body), isFalse);
    expect(responseData().containsKey(NetworkJsonKeys.headers), isFalse);
    expect(responseData().containsKey(NetworkJsonKeys.statusMessage), isFalse);
  });

  test('the error switches leave out data, headers and message', () {
    const settings = _Settings(
      printErrorData: false,
      printErrorHeaders: false,
      printErrorMessage: false,
    );
    answer(exchange(settings), 500);

    expect(errorData().containsKey(NetworkJsonKeys.body), isFalse);
    expect(errorData().containsKey(NetworkJsonKeys.headers), isFalse);
    expect(errorData().containsKey(NetworkJsonKeys.statusMessage), isFalse);

    logger.clearHistory();
    fail(exchange(settings));

    expect(errorData().containsKey(NetworkJsonKeys.message), isFalse);
  });

  test('an incomplete response has no body', () {
    answer(exchange(), 200, complete: false);

    expect(responseData().containsKey(NetworkJsonKeys.body), isFalse);
  });
}
