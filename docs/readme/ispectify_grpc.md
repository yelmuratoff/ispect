<!-- partial:header -->

`ispectify_grpc` logs the calls of a gRPC client for the [ISpect toolkit](#the-ispect-toolkit).

- Unary, client, server and bidirectional calls, with method, metadata, status and duration.
- Protobuf messages are logged as proto3 JSON, so redaction sees field names. Other messages are logged as their type.
- Each message of a stream is its own entry. The last entry of a call holds its status and message counts.
- A call that your app cancels is not an error.

In the `ispect` log viewer a call is one row in the grouped list and one row in the timeline, and a failed call is a failed step of the session.

gRPC on web is not tested. Calls that skip interceptors are not logged. gRPC calls are not exported to HAR, replayed or changed by network rules.

## Install

```yaml
dependencies:
  ispect: ^{{version}}
  ispectify: ^{{version}}
  ispectify_grpc: ^{{version}}
```

## Quick start

Pass the interceptor to your generated client:

```dart
import 'package:ispect/ispect.dart';
import 'package:ispectify_grpc/ispectify_grpc.dart';

final client = GreeterClient(
  channel,
  interceptors: [ISpectGrpcInterceptor(logger: ISpect.logger)],
);
```

It does nothing without `ISPECT_ENABLED`.

## Settings

```dart
ISpectGrpcInterceptor(
  logger: ISpect.logger,
  settings: const ISpectGrpcSettings(
    logStreamMessages: false,
    printResponseData: false,
  ),
);
```

<!-- partial:redaction_short -->

<!-- partial:install_matrix -->

<!-- partial:footer -->
