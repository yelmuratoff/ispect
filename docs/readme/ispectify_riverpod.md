<!-- partial:header -->

`ispectify_riverpod` plugs the [`riverpod`](https://pub.dev/packages/riverpod) and [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) ecosystem into the [ISpect toolkit](#the-ispect-toolkit). One `ProviderObserver` forwards every provider add, update, dispose, and failure through the log pipeline, so the whole provider lifecycle shows up in the log viewer.

- Adds, updates, disposes, and failures with full redacted values by default.
- Per-provider filtering. Mute noisy providers without touching their code.
- One line of setup: pass the observer to `ProviderScope` or `ProviderContainer`.

## Install

```yaml
dependencies:
  flutter_riverpod: ^2.5.0
  ispect: ^{{version}}
  ispectify: ^{{version}}
  ispectify_riverpod: ^{{version}}
  material_ui: ^1.11.0
```

## Quick start

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ispect/ispect.dart';
import 'package:ispectify_riverpod/ispectify_riverpod.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  ISpect.run(
    () => runApp(
      ProviderScope(
        observers: [ISpectRiverpodObserver(logger: ISpect.logger)],
        child: const MyApp(),
      ),
    ),
  );
}
```

The observer emits logs under the `riverpod-add`, `riverpod-update`, `riverpod-dispose`, and `riverpod-fail` log-type keys, each with a dedicated icon, palette entry, and localized description in the log viewer. Filter them in the debug panel or through `ISpectSettingsState.disabledLogTypes`.

## Settings

`ISpectRiverpodSettings` controls which lifecycle events are captured and
whether provider values are written to trace meta. `printValues` defaults to
`true`, so bounded provider values are retained after redaction. The `compact`
preset replaces them with coarse structural labels such as `String`, `int`,
`List`, or `Map`. Unnamed providers use the family label `Provider`.

```dart
const settings = ISpectRiverpodSettings(
  printAdds: true,
  printUpdates: true,
  printDisposes: true,
  printFails: true,
  printValues: true,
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
ISpectRiverpodObserver(settings: ISpectRiverpodSettings.silent);

// Lifecycle creation, disposal, and failures - updates are muted.
ISpectRiverpodObserver(settings: ISpectRiverpodSettings.minimal);

// Reduces values to coarse structural labels. Use when provider state may
// carry PII and you still want lifecycle visibility.
ISpectRiverpodObserver(settings: ISpectRiverpodSettings.compact);

```

`compact` uses strict capture automatically.
Omit `resourceLimits` to inherit the logger policy; set it locally to tune
provider-value and state-trace budgets for this observer.
For an existing customized settings object,
`copyWith(inheritResourceLimits: true)` restores logger-owned budgets and
`copyWith(inheritRedactionService: true)` restores the global
`ISpectRedaction.service`.

### Filtering noisy providers

```dart
ISpectRiverpodObserver(
  // Drop everything for providers whose name matches one of these patterns.
  filters: [RegExp(r'cache'), 'metrics'],
  settings: ISpectRiverpodSettings(
    // Or skip individual updates by inspecting the values.
    updateFilter: (provider, previous, next) =>
        previous != next,
  ),
);
```

<!-- partial:redaction_short -->

Supply a custom `RedactionService` to mask sensitive provider state:

```dart
ISpectRiverpodObserver(
  logger: ISpect.logger,
  settings: ISpectRiverpodSettings(
    redactor: RedactionService(
      additionalSensitiveKeys: {'access-token'},
    ),
  ),
);
```

<!-- partial:install_matrix -->

<!-- partial:footer -->
