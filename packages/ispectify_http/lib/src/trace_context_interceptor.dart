import 'dart:async';

import 'package:http_interceptor/http_interceptor.dart';
import 'package:ispectify/ispectify.dart';

/// Adds a `traceparent` header to requests for the hosts of a
/// [TraceContextPolicy].
///
/// List it before `ISpectHttpInterceptor`, so the header is visible in the log.
/// A `traceparent` the request already has is kept.
final class ISpectHttpTraceContextInterceptor implements HttpInterceptor {
  ISpectHttpTraceContextInterceptor(this._policy);

  final TraceContextPolicy _policy;

  @override
  FutureOr<bool> shouldInterceptRequest({required BaseRequest request}) =>
      kISpectEnabled;

  @override
  FutureOr<bool> shouldInterceptResponse({required BaseResponse response}) =>
      false;

  @override
  FutureOr<BaseRequest> interceptRequest({required BaseRequest request}) {
    if (kISpectEnabled) _addTraceparent(request);
    return request;
  }

  @override
  FutureOr<BaseResponse> interceptResponse({required BaseResponse response}) =>
      response;

  void _addTraceparent(BaseRequest request) {
    try {
      if (!_policy.allows(request.url)) return;
      request.headers.putIfAbsent(_header, generateTraceparent);
    } on Object {
      return;
    }
  }
}

const _header = 'traceparent';
