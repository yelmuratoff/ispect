<!--
  GENERATED FILE - do not edit by hand.
  Source:     docs/readme/ispectify_dio.md
  Regenerate: dart run tool/bin/ispect_tool.dart readme
-->

<div align="center">
  <img src="https://raw.githubusercontent.com/yelmuratoff/ispect/main/assets/brand/logo-plate.png" width="380" alt="ISpect, diagnostics for Flutter">

  <p>
    <a href="https://pub.dev/packages/ispectify_dio">
      <img src="https://img.shields.io/pub/v/ispectify_dio?include_prereleases&style=flat-square&labelColor=1b1b1f&color=2f6fe0" alt="pub version">
    </a>
    <a href="https://github.com/yelmuratoff/ispect/actions/workflows/test.yml">
      <img src="https://img.shields.io/github/actions/workflow/status/yelmuratoff/ispect/test.yml?branch=main&style=flat-square&labelColor=1b1b1f&label=Test%20%26%20Analyze" alt="Test and Analyze workflow">
    </a>
    <a href="https://github.com/yelmuratoff/ispect/actions/workflows/production_safety.yml">
      <img src="https://img.shields.io/github/actions/workflow/status/yelmuratoff/ispect/production_safety.yml?branch=main&style=flat-square&labelColor=1b1b1f&label=Production%20Safety" alt="Production Safety workflow">
    </a>
    <a href="https://github.com/yelmuratoff/ispect/blob/main/LICENSE">
      <img src="https://img.shields.io/badge/license-MIT-2f6fe0?style=flat-square&labelColor=1b1b1f" alt="MIT license">
    </a>
  </p>
</div>

`ispectify_dio` is a [Dio](https://pub.dev/packages/dio) interceptor for the [ISpect toolkit](#the-ispect-toolkit). It captures requests and responses, pairs them into correlated transactions by a request ID, and redacts sensitive data before logging.

- Request, response, and error capture with headers, body, status, and duration.
- Per-call redaction of auth headers, tokens, PII, and credit-card data. On by default.
- Builder and factory presets for development, staging, and production setups.
- Works with any `Dio` instance. Attach one interceptor.

## Install

```yaml
dependencies:
  dio: ^5.8.0+1
  ispect: ^8.0.0
  ispectify: ^8.0.0
  ispectify_dio: ^8.0.0
  material_ui: ^1.11.0
```

## Quick start

```dart
import 'package:dio/dio.dart';
import 'package:ispect/ispect.dart';
import 'package:ispectify_dio/ispectify_dio.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final logger = ISpectFlutter.init();
  final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'));

  ISpect.run(
    () => runApp(MyApp(dio: dio)),
    logger: logger,
    onInit: () {
      dio.interceptors.add(
        ISpectDioInterceptor(
          logger: logger,
        ),
      );
    },
  );
}
```

## Network rules, trace context and SSE

Rules change what the app gets; the logging interceptor only records it. Keep
this order: trace context, logging, rules.

```dart
if (kISpectEnabled) {
  dio.interceptors.addAll([
    ISpectDioTraceContextInterceptor(
      const TraceContextPolicy(hosts: ['api.example.com']),
    ),
    ISpectDioInterceptor(logger: logger),
    ISpectDioRulesInterceptor(),
  ]);
}
```

With the rules interceptor added, "Tools" in the ISpect panel offers network
rules. Rules live in memory and are gone after a restart unless pinned.

The trace context interceptor is optional. It adds `traceparent` only for the
listed hosts, none by default.

A `text/event-stream` response requested with `ResponseType.stream` is recorded
event by event while your app reads it.

## Settings

`ISpectDioInterceptorSettings` captures headers, bodies, messages, and errors by default so the first diagnostic session is useful without extra configuration. Captured values are bounded and redacted before logging; `enableRedaction` defaults to `true` on every constructor.

```dart
const settings = ISpectDioInterceptorSettings(
  logRequests: true,
  logResponses: true,
  printRequestHeaders: true,
  printRequestData: true,
  printResponseHeaders: true,
  printResponseData: true,
  enableRedaction: true,
  captureMode: DiagnosticCaptureMode.balanced,
  resourceLimits: DiagnosticResourceLimits.constrained,
);
```

Balanced capture lets typed request and response values contribute a guarded,
bounded `toJson()` snapshot before redaction. Set
`captureMode: DiagnosticCaptureMode.strict` when application-defined
formatters must never run.

### Preset factories

```dart
// Verbose payload capture with redaction still enabled.
final dev = ISpectDioInterceptorSettingsBuilder.development().build();

final hardened =
    ISpectDioInterceptorSettingsBuilder.metadataOnly().build();

// Redacted errors only. Routine request/response records are not retained.
final prod = ISpectDioInterceptorSettingsBuilder.production().build();

// Middle ground for staging environments.
final staging = ISpectDioInterceptorSettingsBuilder.staging().build();
```

`metadataOnly()` and `production()` select strict capture. `development()` and
`staging()` keep balanced capture. A custom builder can switch explicitly with
`withStrictCapture()` or `withBalancedCapture()`.
Use `withResourceLimits(...)` for an interceptor-local budget, or
`withInheritedResourceLimits()` to return to the logger policy.
`NetworkInterceptorDefaults` is the shared source of truth used by direct
settings construction and every network settings builder.

### Builder

```dart
final settings = ISpectDioInterceptorSettingsBuilder()
    .withoutResponses()
    .withoutRequestHeaders()
    .withoutRequestData()
    .withoutRedaction() // not recommended, see "Data redaction" below.
    .build();
```

`logRequests` and `logResponses` decide whether routine records are retained.
Body and header capture is on by default and passes through the active
redaction policy. The `print*` fields can omit specific retained fields, while
the `metadataOnly()` preset opts into stronger data minimization without
disabling request/response visibility.
Concrete settings `copyWith` methods and builders expose the retention
controls. Pass `inheritResourceLimits: true` to `copyWith` to clear a local
budget. An attached Dio interceptor can update the same shared fields at
runtime with `configure(...)`, including `enabled`, retention, capture mode,
resource limits, and individual payload fields.

## Data redaction

Redaction is on by default. It masks auth headers, tokens, passwords, API keys, cookies, common personal data and financial data before an entry reaches logs or observers.

Add the keys that only your app knows about. One call covers every ISpect integration in the current isolate, except an integration that you gave its own `RedactionService`. Add the keys to that service too.

```dart
import 'package:ispectify/ispectify.dart';

ISpectRedaction.configure(
  service: RedactionService(
    additionalSensitiveKeys: {'tenant_id', 'internal_token'},
  ),
);
```

The [redaction reference](https://github.com/yelmuratoff/ispect/blob/main/packages/ispectify/README.md#data-redaction) covers key patterns, exceptions and how to turn masking off.

Disable redaction on a single interceptor instance (only for deterministic replay in test environments):

```dart
ISpectDioInterceptor(
  logger: logger,
  settings: const ISpectDioInterceptorSettings(enableRedaction: false),
);
```

Supply a custom `RedactionService`:

```dart
ISpectDioInterceptor(
  logger: logger,
  redactor: RedactionService(
    additionalSensitiveKeys: {'x-tenant-token'},
  ),
);
```

## The ISpect toolkit

ISpect is a modular monorepo. Pick the packages your project needs. Each one works on its own.

| Package                                                             | What it does                                                                                    |
| ------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| [`ispect`](https://pub.dev/packages/ispect)                         | Flutter UI: debug panel, log viewer, navigation observer, inspector integration.                |
| [`ispect_devtools`](https://pub.dev/packages/ispect_devtools)       | Flutter DevTools tab with the running app's logs in ISpect's log viewer.                        |
| [`ispect_layout`](https://pub.dev/packages/ispect_layout)           | Visual layout inspector with sizes, constraints, decorations, compare mode, and a color picker. |
| [`ispect_list`](https://pub.dev/packages/ispect_list)               | Lists and slivers for long content: jump to any index, keep the position, stick to the end.     |
| [`ispect_native`](https://pub.dev/packages/ispect_native)           | Why the last launch ended, `OkHttp` and `URLSession` requests, native logs. Android and iOS.    |
| [`ispectify`](https://pub.dev/packages/ispectify)                   | Pure-Dart logging core: typed log entries, filtering, tracing, observers.                       |
| [`ispectify_dio`](https://pub.dev/packages/ispectify_dio)           | Dio HTTP interceptor with automatic redaction.                                                  |
| [`ispectify_grpc`](https://pub.dev/packages/ispectify_grpc)         | gRPC client interceptor with automatic redaction.                                               |
| [`ispectify_http`](https://pub.dev/packages/ispectify_http)         | `http` package interceptor with automatic redaction.                                            |
| [`ispectify_io`](https://pub.dev/packages/ispectify_io)             | `dart:io` `HttpClient` capture with automatic redaction.                                        |
| [`ispectify_ws`](https://pub.dev/packages/ispectify_ws)             | Provider-agnostic WebSocket capture (any client) with automatic redaction.                      |
| [`ispectify_db`](https://pub.dev/packages/ispectify_db)             | Database operation tracing for SQL, ORMs, and KV stores.                                        |
| [`ispectify_bloc`](https://pub.dev/packages/ispectify_bloc)         | BLoC event, state, transition, and error observer.                                              |
| [`ispectify_riverpod`](https://pub.dev/packages/ispectify_riverpod) | Riverpod provider add, update, dispose, and failure observer.                                   |

## AI package skills

Each ISpect package bundles a focused setup skill for coding agents. From your
application directory, after resolving dependencies, install skills for your
direct dependencies with:

```bash
dart run skills@ get
```

For a single package, use `dart run skills@ get -p <package_name>` (for example,
`-p ispectify_dio`). The skills cover public integration APIs, compile-time
gating, and safe capture settings. `ispect` and `ispectify` also ship
`ispect-read-logs` and `ispectify-read-logs`, which let an agent read redacted
logs from a running debug build through the `ext.ispect` VM service extensions,
or from an exported log file.
Run the same `get` command after upgrading to refresh installed skills. See
[Dart package skills](https://dart.dev/ai/package-skills) for installation and
update options. These consumer skills are separate from
the repository's contributor skills.

## Contributing

Contributions are welcome. See [CONTRIBUTING.md](https://github.com/yelmuratoff/ispect/blob/main/CONTRIBUTING.md) for guidelines, and open issues or pull requests at the [ISpect repository](https://github.com/yelmuratoff/ispect).

## License

MIT. See [LICENSE](https://github.com/yelmuratoff/ispect/blob/main/LICENSE).

---

<div align="center">
  <a href="https://github.com/yelmuratoff/ispect/graphs/contributors">
    <img src="https://contrib.rocks/image?repo=yelmuratoff/ispect" alt="Contributors" />
  </a>
</div>
