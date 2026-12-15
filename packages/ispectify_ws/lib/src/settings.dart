import 'package:ispectify/ispectify.dart';

/// WebSocket-specific defaults layered on [NetworkInterceptorDefaults].
abstract final class ISpectWSInterceptorDefaults {
  /// Connection-state diagnostics are retained by default.
  static const printStateData = true;

  /// WebSocket errors have no header collection.
  static const printErrorHeaders = false;
}

/// WebSocket interceptor settings.
///
/// Extends [BaseNetworkInterceptorSettings] to reuse shared fields
/// (`enabled`, `enableRedaction`, pens, print toggles) while providing
/// WS-specific convenience aliases (`printSentData`, `sentPen`, etc.).
class ISpectWSInterceptorSettings extends BaseNetworkInterceptorSettings {
  const ISpectWSInterceptorSettings({
    super.enabled,
    super.enableRedaction,
    super.captureMode,
    super.resourceLimits,
    super.logRequests,
    super.logResponses,
    bool printReceivedData = NetworkInterceptorDefaults.printResponseData,
    bool printReceivedMessage = NetworkInterceptorDefaults.printResponseMessage,
    super.printErrorData,
    super.printErrorMessage,
    bool printSentData = NetworkInterceptorDefaults.printRequestData,
    this.printStateData = ISpectWSInterceptorDefaults.printStateData,
    bool printReceivedHeaders = NetworkInterceptorDefaults.printResponseHeaders,
    bool printSentHeaders = NetworkInterceptorDefaults.printRequestHeaders,
    AnsiPen? sentPen,
    AnsiPen? receivedPen,
    super.errorPen,
    this.sentChain,
    this.receivedChain,
    this.errorChain,
  }) : super(
          printRequestData: printSentData,
          printRequestHeaders: printSentHeaders,
          printResponseData: printReceivedData,
          printResponseHeaders: printReceivedHeaders,
          printResponseMessage: printReceivedMessage,
          printErrorHeaders: ISpectWSInterceptorDefaults.printErrorHeaders,
          requestPen: sentPen,
          responsePen: receivedPen,
        );

  /// Filter chain for sent messages.
  final NetworkFilterChain<ISpectLogData>? sentChain;

  /// Filter chain for received messages.
  final NetworkFilterChain<ISpectLogData>? receivedChain;

  /// Filter chain for errors.
  final NetworkFilterChain<ISpectLogData>? errorChain;

  /// Whether raw client connection-state details are retained.
  ///
  /// Values are bounded and redacted by default.
  final bool printStateData;

  /// Returns `true` when the sent message should be logged.
  bool shouldProcessSent(ISpectLogData value) =>
      sentChain?.apply(value) ?? true;

  /// Returns `true` when the received message should be logged.
  bool shouldProcessReceived(ISpectLogData value) =>
      receivedChain?.apply(value) ?? true;

  /// Returns `true` when the error should be logged.
  bool shouldProcessError(ISpectLogData value) =>
      errorChain?.apply(value) ?? true;

  bool get printSentData => printRequestData;

  /// Accepted for interface compatibility; WebSocket frames carry no headers,
  /// so it has no effect.
  bool get printSentHeaders => printRequestHeaders;
  bool get printReceivedData => printResponseData;

  /// Accepted for interface compatibility; WebSocket frames carry no headers,
  /// so it has no effect.
  bool get printReceivedHeaders => printResponseHeaders;

  /// Accepted for interface compatibility; WebSocket frames carry no status
  /// message, so it has no effect.
  bool get printReceivedMessage => printResponseMessage;
  AnsiPen? get sentPen => requestPen;
  AnsiPen? get receivedPen => responsePen;

  /// Creates a copy with updated values.
  ///
  /// Accepts both WS-specific names (`printSentData`, `printReceivedData`,
  /// `sentPen`, `receivedPen`, etc.) and the base-interface aliases
  /// (`printRequestData`, `printResponseData`, `requestPen`, `responsePen`).
  /// WS-specific names take precedence when both are provided.
  ///
  /// `printErrorHeaders` is accepted for interface compatibility but has no
  /// effect - WebSocket logging never prints error headers.
  @override
  ISpectWSInterceptorSettings copyWith({
    bool? enabled,
    bool? enableRedaction,
    DiagnosticCaptureMode? captureMode,
    DiagnosticResourceLimits? resourceLimits,
    bool inheritResourceLimits = false,
    bool? logRequests,
    bool? logResponses,
    // WS-specific names (preferred)
    bool? printSentData,
    bool? printSentHeaders,
    bool? printReceivedData,
    bool? printReceivedHeaders,
    bool? printReceivedMessage,
    bool? printErrorData,
    bool? printErrorMessage,
    bool? printStateData,
    AnsiPen? sentPen,
    AnsiPen? receivedPen,
    AnsiPen? errorPen,
    // Base-interface aliases (used by BaseNetworkInterceptor.configure)
    bool? printRequestData,
    bool? printRequestHeaders,
    bool? printResponseData,
    bool? printResponseHeaders,
    bool? printResponseMessage,
    AnsiPen? requestPen,
    AnsiPen? responsePen,
    // Accepted for interface compatibility; has no effect on WS.
    // ignore: avoid_unused_constructor_parameters
    bool? printErrorHeaders,
    NetworkFilterChain<ISpectLogData>? sentChain,
    NetworkFilterChain<ISpectLogData>? receivedChain,
    NetworkFilterChain<ISpectLogData>? errorChain,
  }) =>
      ISpectWSInterceptorSettings(
        enabled: enabled ?? this.enabled,
        enableRedaction: enableRedaction ?? this.enableRedaction,
        captureMode: captureMode ?? this.captureMode,
        resourceLimits: inheritResourceLimits
            ? null
            : resourceLimits ?? this.resourceLimits,
        logRequests: logRequests ?? this.logRequests,
        logResponses: logResponses ?? this.logResponses,
        printSentData: printSentData ?? printRequestData ?? this.printSentData,
        printSentHeaders:
            printSentHeaders ?? printRequestHeaders ?? this.printSentHeaders,
        printReceivedData:
            printReceivedData ?? printResponseData ?? this.printReceivedData,
        printReceivedHeaders: printReceivedHeaders ??
            printResponseHeaders ??
            this.printReceivedHeaders,
        printReceivedMessage: printReceivedMessage ??
            printResponseMessage ??
            this.printReceivedMessage,
        printErrorData: printErrorData ?? this.printErrorData,
        printErrorMessage: printErrorMessage ?? this.printErrorMessage,
        printStateData: printStateData ?? this.printStateData,
        sentPen: sentPen ?? requestPen ?? this.sentPen,
        receivedPen: receivedPen ?? responsePen ?? this.receivedPen,
        errorPen: errorPen ?? this.errorPen,
        sentChain: sentChain ?? this.sentChain,
        receivedChain: receivedChain ?? this.receivedChain,
        errorChain: errorChain ?? this.errorChain,
      );
}
