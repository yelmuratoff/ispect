import 'package:dio/dio.dart';
import 'package:ispectify/ispectify.dart';

/// `ISpectDioInterceptor` settings and customization.
class ISpectDioInterceptorSettings extends BaseNetworkInterceptorSettings {
  const ISpectDioInterceptorSettings({
    super.enabled,
    super.enableRedaction,
    super.captureMode,
    super.resourceLimits,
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
    super.requestPen,
    super.responsePen,
    super.errorPen,
    this.requestChain,
    this.responseChain,
    this.errorChain,
    this.responseDataConverter,
  });

  /// Filter chain for requests.
  final NetworkFilterChain<RequestOptions>? requestChain;

  /// Filter chain for responses.
  final NetworkFilterChain<Response<dynamic>>? responseChain;

  /// Filter chain for errors.
  final NetworkFilterChain<DioException>? errorChain;

  /// Renders response bodies ISpect cannot read on its own, for both
  /// successful responses and the response of a [DioException]. Without it,
  /// ISpect logs `Response.data` as Dio decoded it.
  final ISpectResponseDataConverter<Response<dynamic>>? responseDataConverter;

  /// Returns `true` when the request should be logged.
  bool shouldProcessRequest(RequestOptions value) =>
      requestChain?.apply(value) ?? true;

  /// Returns `true` when the response should be logged.
  bool shouldProcessResponse(Response<dynamic> value) =>
      responseChain?.apply(value) ?? true;

  /// Returns `true` when the error should be logged.
  bool shouldProcessError(DioException value) =>
      errorChain?.apply(value) ?? true;

  @override
  ISpectDioInterceptorSettings copyWith({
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
    NetworkFilterChain<RequestOptions>? requestChain,
    NetworkFilterChain<Response<dynamic>>? responseChain,
    NetworkFilterChain<DioException>? errorChain,
    ISpectResponseDataConverter<Response<dynamic>>? responseDataConverter,
  }) =>
      ISpectDioInterceptorSettings(
        enabled: enabled ?? this.enabled,
        enableRedaction: enableRedaction ?? this.enableRedaction,
        captureMode: captureMode ?? this.captureMode,
        resourceLimits: inheritResourceLimits
            ? null
            : resourceLimits ?? this.resourceLimits,
        logRequests: logRequests ?? this.logRequests,
        logResponses: logResponses ?? this.logResponses,
        printResponseData: printResponseData ?? this.printResponseData,
        printResponseHeaders: printResponseHeaders ?? this.printResponseHeaders,
        printResponseMessage: printResponseMessage ?? this.printResponseMessage,
        printErrorData: printErrorData ?? this.printErrorData,
        printErrorHeaders: printErrorHeaders ?? this.printErrorHeaders,
        printErrorMessage: printErrorMessage ?? this.printErrorMessage,
        printRequestData: printRequestData ?? this.printRequestData,
        printRequestHeaders: printRequestHeaders ?? this.printRequestHeaders,
        requestPen: requestPen ?? this.requestPen,
        responsePen: responsePen ?? this.responsePen,
        errorPen: errorPen ?? this.errorPen,
        requestChain: requestChain ?? this.requestChain,
        responseChain: responseChain ?? this.responseChain,
        errorChain: errorChain ?? this.errorChain,
        responseDataConverter:
            responseDataConverter ?? this.responseDataConverter,
      );
}
