import 'package:http_interceptor/http_interceptor.dart';
import 'package:ispectify/ispectify.dart';

/// `ISpectHttpInterceptor` settings and customization.
class ISpectHttpInterceptorSettings extends BaseNetworkInterceptorSettings {
  const ISpectHttpInterceptorSettings({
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
  final NetworkFilterChain<BaseRequest>? requestChain;

  /// Filter chain for responses.
  final NetworkFilterChain<BaseResponse>? responseChain;

  /// Filter chain for errors.
  final NetworkFilterChain<BaseResponse>? errorChain;

  /// Renders response bodies ISpect cannot read on its own, for successful
  /// and error responses. It receives the response with its captured
  /// [Response.bodyBytes]. Without it, ISpect decodes the body as text or
  /// JSON.
  final ISpectResponseDataConverter<Response>? responseDataConverter;

  /// Returns `true` when the request should be logged.
  bool shouldProcessRequest(BaseRequest value) =>
      requestChain?.apply(value) ?? true;

  /// Returns `true` when the response should be logged.
  bool shouldProcessResponse(BaseResponse value) =>
      responseChain?.apply(value) ?? true;

  /// Returns `true` when the error should be logged.
  bool shouldProcessError(BaseResponse value) =>
      errorChain?.apply(value) ?? true;

  @override
  ISpectHttpInterceptorSettings copyWith({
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
    NetworkFilterChain<BaseRequest>? requestChain,
    NetworkFilterChain<BaseResponse>? responseChain,
    NetworkFilterChain<BaseResponse>? errorChain,
    ISpectResponseDataConverter<Response>? responseDataConverter,
  }) =>
      ISpectHttpInterceptorSettings(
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
