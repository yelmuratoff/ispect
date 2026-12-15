// ignore_for_file: avoid_returning_this
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_ws/ispectify_ws.dart';

/// Builder for [ISpectWSInterceptorSettings] providing fluent API.
class ISpectWSInterceptorSettingsBuilder
    extends BaseNetworkInterceptorSettingsBuilder<
        ISpectWSInterceptorSettingsBuilder,
        ISpectLogData,
        ISpectLogData,
        ISpectLogData> {
  ISpectWSInterceptorSettingsBuilder() {
    printErrorHeaders = ISpectWSInterceptorDefaults.printErrorHeaders;
    printStateData = ISpectWSInterceptorDefaults.printStateData;
  }

  factory ISpectWSInterceptorSettingsBuilder.metadataOnly() =>
      ISpectWSInterceptorSettingsBuilder()
        ..applyMetadataOnlyDefaults()
        ..printStateData = false;

  factory ISpectWSInterceptorSettingsBuilder.development() =>
      ISpectWSInterceptorSettingsBuilder()
        ..applyDevelopmentDefaults()
        ..printErrorHeaders = ISpectWSInterceptorDefaults.printErrorHeaders
        ..printStateData = ISpectWSInterceptorDefaults.printStateData;

  factory ISpectWSInterceptorSettingsBuilder.production() =>
      ISpectWSInterceptorSettingsBuilder()
        ..applyProductionDefaults()
        ..printStateData = false;

  factory ISpectWSInterceptorSettingsBuilder.staging() =>
      ISpectWSInterceptorSettingsBuilder()
        ..applyStagingDefaults()
        ..printStateData = false;

  factory ISpectWSInterceptorSettingsBuilder.disabled() =>
      ISpectWSInterceptorSettingsBuilder()..enabled = false;

  bool printStateData = ISpectWSInterceptorDefaults.printStateData;

  /// Retains raw adapter connection-state details.
  ISpectWSInterceptorSettingsBuilder withStateData() {
    printStateData = true;
    return this;
  }

  /// Omits raw adapter connection-state details.
  ISpectWSInterceptorSettingsBuilder withoutStateData() {
    printStateData = false;
    return this;
  }

  /// Sets a [NetworkFilterChain] for sent message filtering (WS alias).
  ISpectWSInterceptorSettingsBuilder withSentChain(
    NetworkFilterChain<ISpectLogData> chain,
  ) =>
      withRequestChain(chain);

  /// Sets a [NetworkFilterChain] for received message filtering (WS alias).
  ISpectWSInterceptorSettingsBuilder withReceivedChain(
    NetworkFilterChain<ISpectLogData> chain,
  ) =>
      withResponseChain(chain);

  @override
  ISpectWSInterceptorSettings build() => ISpectWSInterceptorSettings(
        enabled: enabled,
        enableRedaction: enableRedaction,
        captureMode: captureMode,
        resourceLimits: resourceLimits,
        logRequests: logRequests,
        logResponses: logResponses,
        printReceivedData: printResponseData,
        printReceivedHeaders: printResponseHeaders,
        printReceivedMessage: printResponseMessage,
        printErrorData: printErrorData,
        printErrorMessage: printErrorMessage,
        printStateData: printStateData,
        printSentData: printRequestData,
        printSentHeaders: printRequestHeaders,
        sentPen: requestPen,
        receivedPen: responsePen,
        errorPen: errorPen,
        sentChain: requestChain,
        receivedChain: responseChain,
        errorChain: errorChain,
      );
}
