import 'package:dio/dio.dart';
import 'package:ispectify/ispectify.dart';

/// Adds a `traceparent` header to requests for the hosts of a
/// [TraceContextPolicy].
///
/// Add it before `ISpectDioInterceptor`, so the header is visible in the log.
/// A `traceparent` the request already has is kept.
final class ISpectDioTraceContextInterceptor extends Interceptor {
  ISpectDioTraceContextInterceptor(this._policy);

  final TraceContextPolicy _policy;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (kISpectEnabled) _addTraceparent(options);
    handler.next(options);
  }

  void _addTraceparent(RequestOptions options) {
    try {
      if (!_policy.allows(options.uri)) return;
      final present =
          options.headers.keys.any((name) => name.toLowerCase() == _header);
      if (!present) options.headers[_header] = generateTraceparent();
    } on Object {
      return;
    }
  }
}

const _header = 'traceparent';
