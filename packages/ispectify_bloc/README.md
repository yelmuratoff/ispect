<!--
  GENERATED FILE - do not edit by hand.
  Source:     docs/readme/ispectify_bloc.md
  Regenerate: dart run tool/bin/ispect_tool.dart readme
-->

<div align="center">
  <img src="https://raw.githubusercontent.com/yelmuratoff/ispect/main/assets/brand/logo-plate.png" width="380" alt="ISpect, diagnostics for Flutter">

  <p>
    <a href="https://pub.dev/packages/ispectify_bloc">
      <img src="https://img.shields.io/pub/v/ispectify_bloc?include_prereleases&style=flat-square&labelColor=1b1b1f&color=2f6fe0" alt="pub version">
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

`ispectify_bloc` plugs the [`bloc`](https://pub.dev/packages/bloc) and [`flutter_bloc`](https://pub.dev/packages/flutter_bloc) ecosystem into the [ISpect toolkit](#the-ispect-toolkit). One `BlocObserver` forwards every event, state change, transition, and error through the log pipeline, so the whole state-management timeline shows up in the log viewer.

- Events, transitions, errors, and create/close lifecycle hooks.
- Family and typed-predicate filtering. Mute BLoCs without formatting caller-owned objects.
- One line of setup: set `Bloc.observer`.

## Install

```yaml
dependencies:
  flutter_bloc: ^9.1.0
  ispect: ^8.0.0
  ispectify: ^8.0.0
  ispectify_bloc: ^8.0.0
  material_ui: ^1.11.0
```

## Quick start

```dart
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:ispect/ispect.dart';
import 'package:ispectify_bloc/ispectify_bloc.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  ISpect.run(
    () => runApp(const MyApp()),
    onInit: () {
      Bloc.observer = ISpectBlocObserver(logger: ISpect.logger);
    },
  );
}
```

The observer emits logs under the `bloc-event`, `bloc-transition`, `bloc-state`, `bloc-create`, `bloc-close`, `bloc-done`, and `bloc-error` log-type keys, each with a dedicated icon, palette entry, and localized description in the log viewer. Filter them in the debug panel or through `ISpectSettingsState.disabledLogTypes`.

## Settings

`ISpectBlocSettings` controls which lifecycle events are captured and whether event/state payloads are written to trace meta. Full bounded payloads are captured and redacted by default. The `compact` preset keeps lifecycle visibility while replacing values with coarse structural labels such as `String`, `int`, `List`, or `Map`.

```dart
const settings = ISpectBlocSettings(
  printEvents: true,
  printTransitions: true,
  printChanges: true,
  printCreations: true,
  printClosings: true,
  printCompletions: true,
  printErrors: true,
  printEventFullData: true,
  printStateFullData: true,
  enableRedaction: true,
  captureMode: DiagnosticCaptureMode.balanced,
  resourceLimits: DiagnosticResourceLimits.constrained,
);
```

Balanced capture retains guarded, bounded `toJson()` or `toString()` output
before redaction. Set `captureMode: DiagnosticCaptureMode.strict` when
application-defined formatters must never run.

### Presets

```dart
// Logs disabled entirely.
ISpectBlocObserver(settings: ISpectBlocSettings.silent);

// Skip per-change / per-completion noise - keeps events, transitions,
// creations, closings, errors.
ISpectBlocObserver(settings: ISpectBlocSettings.minimal);

ISpectBlocObserver(settings: ISpectBlocSettings.compact);
```

`compact` uses strict capture automatically.
Omit `resourceLimits` to inherit the logger policy; set it locally to tune
state payload and pending-correlation budgets for this observer.
For an existing customized settings object,
`copyWith(inheritResourceLimits: true)` restores logger-owned budgets and
`copyWith(inheritRedactionService: true)` restores the global
`ISpectRedaction.service`.

### Filtering noisy blocs

```dart
ISpectBlocObserver(
  // Pattern filters see only Bloc, Cubit, or BlocBase.
  filters: ['Cubit'],

  // Use explicit type checks when an exact application class must be muted.
  filterPredicate: (candidate) =>
      candidate is AnalyticsBloc || candidate is MetricsCubit,

  settings: ISpectBlocSettings(
    // Or skip individual events / transitions / changes by inspecting them.
    eventFilter: (bloc, event) => event is! HeartbeatEvent,
  ),
);
```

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
