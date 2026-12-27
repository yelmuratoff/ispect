import 'dart:io';

import 'package:ispectify/ispectify.dart';
import 'package:ispectify_io/src/client.dart';
import 'package:ispectify_io/src/recorder.dart';
import 'package:ispectify_io/src/settings.dart';

/// Records the traffic of every `HttpClient` created through `dart:io`.
///
/// Client creation and proxy lookup go to [HttpOverrides] passed as `previous`
/// when there is one. Without `ISPECT_ENABLED` the clients are returned as they
/// are.
final class ISpectHttpOverrides extends HttpOverrides {
  ISpectHttpOverrides({
    ISpectLogger? logger,
    ISpectIoSettings settings = const ISpectIoSettings(),
    HttpOverrides? previous,
  })  : _previous = previous,
        _recorder = kISpectEnabled
            ? IoRecorder(logger: logger ?? ISpectLogger(), settings: settings)
            : null {
    settings.resourceLimits?.validate();
  }

  final HttpOverrides? _previous;
  final IoRecorder? _recorder;

  static bool _installed = false;

  /// Wraps [HttpOverrides.current] and makes the result the global override.
  ///
  /// Does nothing on a second call or without `ISPECT_ENABLED`. Call it before
  /// the clients to record are created.
  static void install({
    ISpectLogger? logger,
    ISpectIoSettings settings = const ISpectIoSettings(),
  }) {
    if (!kISpectEnabled || _installed) return;
    HttpOverrides.global = ISpectHttpOverrides(
      logger: logger,
      settings: settings,
      previous: HttpOverrides.current,
    );
    _installed = true;
  }

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client =
        _previous?.createHttpClient(context) ?? super.createHttpClient(context);
    final recorder = _recorder;
    if (recorder == null || client is ISpectIoClient) return client;
    return ISpectIoClient(client, recorder);
  }

  @override
  String findProxyFromEnvironment(
    Uri url,
    Map<String, String>? environment,
  ) =>
      _previous?.findProxyFromEnvironment(url, environment) ??
      super.findProxyFromEnvironment(url, environment);
}
