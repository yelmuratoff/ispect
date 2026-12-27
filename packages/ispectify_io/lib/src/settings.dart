import 'dart:io';

import 'package:ispectify/ispectify.dart';

/// `ISpectHttpOverrides` settings and customization.
class ISpectIoSettings extends BaseNetworkInterceptorSettings {
  const ISpectIoSettings({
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
  });

  /// Filter chain for requests.
  final NetworkFilterChain<HttpClientRequest>? requestChain;

  /// Filter chain for responses.
  final NetworkFilterChain<HttpClientResponse>? responseChain;

  /// Filter chain for error responses.
  final NetworkFilterChain<HttpClientResponse>? errorChain;

  /// Returns `true` when the request should be logged.
  bool shouldProcessRequest(HttpClientRequest value) =>
      requestChain?.apply(value) ?? true;

  /// Returns `true` when the response should be logged.
  bool shouldProcessResponse(HttpClientResponse value) =>
      responseChain?.apply(value) ?? true;

  /// Returns `true` when the error should be logged.
  bool shouldProcessError(HttpClientResponse value) =>
      errorChain?.apply(value) ?? true;

  @override
  ISpectIoSettings copyWith({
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
    NetworkFilterChain<HttpClientRequest>? requestChain,
    NetworkFilterChain<HttpClientResponse>? responseChain,
    NetworkFilterChain<HttpClientResponse>? errorChain,
  }) =>
      ISpectIoSettings(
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
      );
}
