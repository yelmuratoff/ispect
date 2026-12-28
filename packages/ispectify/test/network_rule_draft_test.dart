import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

ISpectLogData _log({
  required int? statusCode,
  Object? body,
  Map<String, Object?>? headers,
  bool isError = false,
  String url = 'https://api.example.com/users/42',
}) {
  final response = <String, dynamic>{
    if (statusCode != null) NetworkJsonKeys.statusCode: statusCode,
    if (body != null) NetworkJsonKeys.data: body,
    if (headers != null) NetworkJsonKeys.headers: headers,
  };
  return ISpectLogData(
    'GET $url',
    additionalData: {
      TraceKeys.operation: 'GET',
      TraceKeys.target: url,
      TraceKeys.meta: <String, dynamic>{
        if (statusCode != null) NetworkJsonKeys.statusCode: statusCode,
        if (isError)
          NetworkJsonKeys.errorData: {NetworkJsonKeys.response: response}
        else
          NetworkJsonKeys.responseData: response,
      },
    },
  );
}

NetworkRuleDraft? _draft(ISpectLogData log, {bool isError = false}) =>
    NetworkRuleDraft.fromTransaction(
      NetworkTransaction(
        requestId: 'id',
        request: log,
        response: isError ? null : log,
        error: isError ? log : null,
      ),
    );

void main() {
  test('copies a 200 response into a mock rule', () {
    final rule = _draft(_log(statusCode: 200, body: '{"name":"Ann"}'))!.rule;

    expect(rule.enabled, isTrue);
    expect(
      rule.match,
      const NetworkRuleMatch(
        method: 'GET',
        host: 'api.example.com',
        pathPattern: '/users/{id}',
      ),
    );
    expect(rule.action, const NetworkRespondAction(body: {'name': 'Ann'}));
  });

  test('copies the response of a failed call', () {
    final draft = _draft(
      _log(statusCode: 422, body: {'field': 'email'}, isError: true),
      isError: true,
    )!;

    expect(
      draft.rule.action,
      const NetworkRespondAction(statusCode: 422, body: {'field': 'email'}),
    );
  });

  test('lists the masked and cut body values', () {
    final draft = _draft(
      _log(
        statusCode: 200,
        body: {
          'user': {'email': '[REDACTED]', 'name': 'Ann'},
          'items': ['<export-output-truncated>'],
          'discount': '100%',
        },
      ),
    )!;

    expect(draft.maskedPaths, ['data.user.email', 'data.items.0']);
  });

  test('leaves out masked and transport headers', () {
    final draft = _draft(
      _log(
        statusCode: 200,
        headers: {
          'content-type': ['application/json'],
          'content-length': '12',
          'Content-Encoding': 'gzip',
          'transfer-encoding': 'chunked',
          'set-cookie': 'a=b',
          'x-api-key': '[REDACTED]',
        },
      ),
    )!;

    expect(
      (draft.rule.action as NetworkRespondAction).headers,
      {'content-type': 'application/json'},
    );
  });

  test('is null without a response', () {
    expect(_draft(_log(statusCode: null)), isNull);
  });
}
