<!-- partial:header -->

`ispectify_io` records the traffic of `dart:io` `HttpClient` for the [ISpect toolkit](#the-ispect-toolkit): requests made directly and by libraries that have no ISpect adapter.

- One request id for the request, response and error entries, with duration, headers and status.
- Bodies of text, JSON, XML and form media types are copied while your app reads them, up to `maxNetworkBodyBytes`. Other bodies record their size.
- Requests already recorded by `ispectify_dio` or `ispectify_http` are not recorded again.
- Same redaction engine as the HTTP interceptors.

Not supported on web, where `dart:io` is unavailable. Traffic of native clients, which do not go through `HttpClient`, is not seen. Network rules do not apply here; they need the Dio or `http` rules adapter.

## Install

```yaml
dependencies:
  ispect: ^{{version}}
  ispectify: ^{{version}}
  ispectify_io: ^{{version}}
```

## Quick start

Install the override before the clients you want to record are created:

```dart
import 'package:ispect/ispect.dart';
import 'package:ispectify_io/ispectify_io.dart';

ISpectHttpOverrides.install(logger: ISpect.logger);
```

`install` wraps `HttpOverrides.current`, so an override you already set keeps creating the clients and choosing the proxy. It does nothing on a second call or without `ISPECT_ENABLED`.

## Settings

```dart
ISpectHttpOverrides.install(
  logger: ISpect.logger,
  settings: ISpectIoSettings(
    printResponseData: false,
    requestChain: NetworkFilterChain.fromPredicate(
      (request) => request.uri.host != 'metrics.example.com',
    ),
  ),
);
```

<!-- partial:redaction_short -->

<!-- partial:install_matrix -->

<!-- partial:footer -->
