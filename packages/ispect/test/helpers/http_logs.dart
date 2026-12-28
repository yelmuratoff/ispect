import 'package:ispect/ispect.dart';

/// The request and response (or error, for a failed [statusCode]) logs of one
/// HTTP exchange, with ids `REQUEST-$id` and `RESPONSE-$id`. [body] is the
/// captured response body.
List<ISpectLogData> httpLogs(
  String id, {
  String method = 'GET',
  String url = 'https://api.example.com/v1/orders/status?cart=4821',
  int statusCode = 200,
  int durationMs = 120,
  bool slow = false,
  DateTime? time,
  Object? body,
  Map<String, Object?>? rule,
}) {
  final start = time ?? DateTime(2026, 1, 1, 12);
  final isError = statusCode >= 400;
  Map<String, dynamic> trace(Map<String, dynamic> extra) => {
    TraceKeys.category: TraceCategoryIds.network,
    TraceKeys.operation: method,
    TraceKeys.target: url,
    ...extra,
  };
  return [
    ISpectLogData(
      '$method $url',
      id: 'REQUEST-$id',
      time: start,
      key: ISpectLogType.httpRequest.key,
      additionalData: {
        ...trace({
          TraceKeys.meta: {'requestId': 'request-$id'},
        }),
        'method': method,
        'url': url,
      },
    ),
    ISpectLogData(
      '$method $url',
      id: 'RESPONSE-$id',
      time: start.add(Duration(milliseconds: durationMs)),
      key: isError
          ? ISpectLogType.httpError.key
          : ISpectLogType.httpResponse.key,
      logLevel: isError ? LogLevel.error : LogLevel.info,
      additionalData: trace({
        TraceKeys.durationMs: durationMs,
        if (slow) TraceKeys.slow: true,
        TraceKeys.meta: {
          'requestId': 'request-$id',
          NetworkJsonKeys.statusCode: statusCode,
          if (body != null)
            NetworkJsonKeys.responseData: {NetworkJsonKeys.data: body},
          if (rule != null) NetworkJsonKeys.networkRule: rule,
        },
      }),
    ),
  ];
}
