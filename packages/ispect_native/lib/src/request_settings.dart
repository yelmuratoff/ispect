import 'package:ispectify/ispectify.dart';

/// Settings for the requests of native clients.
final class ISpectNativeRequestSettings extends BaseNetworkInterceptorSettings {
  /// Creates the settings. Every request is logged and redacted by default.
  const ISpectNativeRequestSettings({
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
  });

  @override
  ISpectNativeRequestSettings copyWith({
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
  }) => ISpectNativeRequestSettings(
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
  );
}
