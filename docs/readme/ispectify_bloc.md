<!-- partial:header -->

`ispectify_bloc` plugs the [`bloc`](https://pub.dev/packages/bloc) and [`flutter_bloc`](https://pub.dev/packages/flutter_bloc) ecosystem into the [ISpect toolkit](#the-ispect-toolkit). One `BlocObserver` forwards every event, state change, transition, and error through the log pipeline, so the whole state-management timeline shows up in the log viewer.

- Events, transitions, errors, and create/close lifecycle hooks.
- Family and typed-predicate filtering. Mute BLoCs without formatting caller-owned objects.
- One line of setup: set `Bloc.observer`.

## Install

```yaml
dependencies:
  flutter_bloc: ^9.1.0
  ispect: ^{{version}}
  ispectify: ^{{version}}
  ispectify_bloc: ^{{version}}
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

<!-- partial:redaction_short -->

<!-- partial:install_matrix -->

<!-- partial:footer -->
