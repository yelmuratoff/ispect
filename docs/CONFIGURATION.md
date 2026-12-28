# Configuration

How to change what ISpect captures, how much it keeps and where it stores it. The
defaults need no setup.

## Size limits and processing

An exported JSON session keeps up to 256 KiB per structured value, 1 MiB per record, and
32 MiB per export. Its metadata reports `totalLogs`, `exportedLogs`, and
`truncated`. To find out how many invalid entries an import skipped, call
`LogsJsonService.importFromJsonWithReport(...)`.

Pick another profile on the logger:

```dart
final logger = ISpectFlutter.init(
  options: ISpectLoggerOptions(
    resourceLimits: DiagnosticResourceLimits.constrained,
    processingPolicy: DiagnosticProcessingPolicy.responsive,
  ),
);
```

| Need | Resource limits | Processing policy |
| --- | --- | --- |
| Normal debugging | `balanced` (default) | `balanced` (default) |
| Less memory, smoother UI | `constrained` | `responsive` |
| A long session in a controlled internal build | `extended` | `throughput` |

`copyWith` changes a single value. The chosen limits apply everywhere: capture,
redaction, observers, saved files, the clipboard and export. Every profile has
an upper bound, and none of them turns redaction off.

In a Flutter app, testers can switch the same profiles in the settings sheet
under Advanced. A change applies at once and is part of
`ISpectSettingsState.toJson()`, so you can save it and pass it back through
`ISpectOptions.initialSettings`. Values that match no profile show as `Custom`.

## Capture less on shared builds

Use these when a shared build does not need payload values:

- `metadataOnly()` on the Dio and `http` settings builders keeps method, URL,
  status and duration, without bodies and headers. On the WebSocket builder it
  leaves out frame contents and raw connection state.
- `compact` on the BLoC and Riverpod settings keeps lifecycle events and
  replaces values with type labels.
- `DiagnosticCaptureMode.strict` stops ISpect from calling your own `toJson()`
  and `toString()`. The presets above turn it on. The logger, adapters,
  observers and database settings accept it directly.

Add your project's redaction keys before you share sessions outside the team.
[Security and data handling](SECURITY.md) has the full checklist.

## Keep logs between launches

Internal Flutter builds can keep a bounded, daily history across app launches:

```dart
final logger = ISpectFlutter.init(
  options: ISpectLoggerOptions(maxHistoryItems: 10_000),
  fileHistory: const FileLogHistoryOptions(
    maxSessionDays: 7,
    maxFileSize: 5 * 1024 * 1024,
    maxTotalSize: 50 * 1024 * 1024,
  ),
);

ISpect.run(() => runApp(const App()), logger: logger);
```

ISpect writes JSON Lines files to the application cache and starts a new file when one reaches `maxFileSize`. It deletes old files to stay within `maxSessionDays` and `maxTotalSize`. On web the history stays in memory. Without `ISPECT_ENABLED` nothing is written.

With `fileHistory:` set, the log viewer shows a **Daily Sessions** browser. Open it from the settings sheet or by tapping the app bar title. Each saved day opens in the same viewer. To add buttons that open or share a saved file, set `onOpenFile`/`onShare` in `ISpectOptions`.

Saved files are redacted. `ISpectRedaction.enabled = false` turns that off too, so raw values reach the disk. Leave it on for any build you share.
