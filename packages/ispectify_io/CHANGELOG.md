# Changelog

## 8.0.0-dev.9

### Improvements

- **HTTP capture for `dart:io`:** `ISpectHttpOverrides.install()` records the requests of `HttpClient` with redaction. Requests that the Dio or `http` adapter already records are not repeated.
