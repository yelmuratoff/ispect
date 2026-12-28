---
name: ispectify-io-setup
description: Use when adding ISpect capture for dart:io HttpClient traffic to a Dart or Flutter app that runs outside the web.
---

# Set up ispectify_io

1. Add `ispectify` and `ispectify_io` to the app's dependencies.
2. Call `ISpectHttpOverrides.install(logger: ...)` once, before the `HttpClient` instances to record are created. It keeps the current `HttpOverrides`.
3. Build with `--dart-define=ISPECT_ENABLED=true`. Without it nothing is installed.
4. Keep `ispectify_dio` or `ispectify_http` where they are used; their requests are not recorded twice.
5. Leave redaction on. Use `ISpectIoSettings` to filter requests or drop bodies and headers.

Do not import the package in web builds.
