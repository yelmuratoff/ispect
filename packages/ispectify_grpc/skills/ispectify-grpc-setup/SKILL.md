---
name: ispectify-grpc-setup
description: Use when adding ISpect logging of gRPC client calls to a Dart or Flutter app.
---

# Set up ispectify_grpc

1. Add `ispectify` and `ispectify_grpc` to the app's dependencies.
2. Pass `ISpectGrpcInterceptor(logger: ...)` in the `interceptors` of each generated client.
3. Build with `--dart-define=ISPECT_ENABLED=true`. Without it the interceptor does nothing.
4. Leave redaction on. Use `ISpectGrpcSettings` to drop messages or metadata.

Calls that skip interceptors are not logged. gRPC on web is not tested.
