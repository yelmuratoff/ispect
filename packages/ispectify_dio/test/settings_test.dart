import 'package:dio/dio.dart';
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_dio/ispectify_dio.dart';
import 'package:test/test.dart';

void main() {
  group('ISpectDioInterceptorSettings', () {
    test('copyWith should create a new instance with the provided values', () {
      const originalSettings = ISpectDioInterceptorSettings();
      final updatedSettings = originalSettings.copyWith(
        logRequests: false,
        logResponses: false,
        printResponseData: false,
        printRequestHeaders: true,
        printErrorHeaders: false,
        captureMode: DiagnosticCaptureMode.strict,
        requestPen: AnsiPen()..yellow(),
      );

      expect(updatedSettings.logRequests, isFalse);
      expect(updatedSettings.logResponses, isFalse);
      expect(updatedSettings.printResponseData, equals(false));
      expect(updatedSettings.printRequestHeaders, equals(true));
      expect(updatedSettings.printErrorHeaders, equals(false));
      expect(updatedSettings.captureMode, DiagnosticCaptureMode.strict);
      expect(
        updatedSettings.requestPen,
        isNot(same(originalSettings.requestPen)),
      );
      expect(updatedSettings.responseChain, isNull);
    });

    test('requestChain logs only allowed paths', () {
      final settings = ISpectDioInterceptorSettings(
        requestChain: NetworkFilterChain<RequestOptions>.fromPredicate(
          (requestOptions) => requestOptions.path == '/allowed',
        ),
      );
      final allowedRequestOptions =
          RequestOptions(path: '/allowed', method: 'GET');
      final disallowedRequestOptions =
          RequestOptions(path: '/disallowed', method: 'GET');

      expect(settings.shouldProcessRequest(allowedRequestOptions), isTrue);
      expect(settings.shouldProcessRequest(disallowedRequestOptions), isFalse);
    });

    test('responseChain logs only successful responses', () {
      final settings = ISpectDioInterceptorSettings(
        responseChain: NetworkFilterChain<Response<dynamic>>.fromPredicate(
          (response) => response.statusCode == 200,
        ),
      );
      final successfulResponse = Response<dynamic>(
        requestOptions: RequestOptions(path: '/test'),
        statusCode: 200,
      );
      final unsuccessfulResponse = Response<dynamic>(
        requestOptions: RequestOptions(path: '/test'),
        statusCode: 404,
      );

      expect(settings.shouldProcessResponse(successfulResponse), isTrue);
      expect(settings.shouldProcessResponse(unsuccessfulResponse), isFalse);
    });

    test('errorChain logs only cancelled requests', () {
      final settings = ISpectDioInterceptorSettings(
        errorChain: NetworkFilterChain<DioException>.fromPredicate(
          (err) => err.type == DioExceptionType.cancel,
        ),
      );
      final cancelledResponse = DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.cancel,
      );
      final timeoutResponse = DioException(
        requestOptions: RequestOptions(path: '/test'),
        type: DioExceptionType.sendTimeout,
      );

      expect(settings.shouldProcessError(cancelledResponse), isTrue);
      expect(settings.shouldProcessError(timeoutResponse), isFalse);
    });

    test('copyWith preserves enabled flag when changing other settings', () {
      // Test with enabled = false
      const disabledSettings = ISpectDioInterceptorSettings(enabled: false);
      final updatedDisabledSettings = disabledSettings.copyWith(
        printResponseData: false,
        printRequestHeaders: true,
      );

      expect(updatedDisabledSettings.enabled, equals(false));
      expect(updatedDisabledSettings.printResponseData, equals(false));
      expect(updatedDisabledSettings.printRequestHeaders, equals(true));

      // Test with enabled = true (default)
      const enabledSettings = ISpectDioInterceptorSettings();
      final updatedEnabledSettings = enabledSettings.copyWith(
        printErrorHeaders: false,
        printRequestData: false,
      );

      expect(updatedEnabledSettings.enabled, equals(true));
      expect(updatedEnabledSettings.printErrorHeaders, equals(false));
      expect(updatedEnabledSettings.printRequestData, equals(false));
    });

    test('copyWith preserves and replaces adapter resource limits', () {
      const original = ISpectDioInterceptorSettings(
        resourceLimits: DiagnosticResourceLimits.constrained,
      );

      expect(
        original.copyWith().resourceLimits,
        same(DiagnosticResourceLimits.constrained),
      );
      expect(
        original
            .copyWith(resourceLimits: DiagnosticResourceLimits.extended)
            .resourceLimits,
        same(DiagnosticResourceLimits.extended),
      );
      expect(
        original
            .copyWith(
              resourceLimits: DiagnosticResourceLimits.extended,
              inheritResourceLimits: true,
            )
            .resourceLimits,
        isNull,
      );
    });
  });
}
