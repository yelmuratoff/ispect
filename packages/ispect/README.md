<!--
  GENERATED FILE - do not edit by hand.
  Source:     docs/readme/ispect.md
  Regenerate: dart run tool/bin/ispect_tool.dart readme
-->

<div align="center">
  <img src="https://raw.githubusercontent.com/yelmuratoff/ispect/main/assets/brand/logo-plate.png" width="380" alt="ISpect, diagnostics for Flutter">

  <p>
    <a href="https://pub.dev/packages/ispect">
      <img src="https://img.shields.io/pub/v/ispect?include_prereleases&style=flat-square&labelColor=1b1b1f&color=2f6fe0" alt="pub version">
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

**The whole bug, in one file.**

ISpect shows logs, network calls, database operations, state changes, navigation and layout inside your running Flutter app, with no debugger attached. When something breaks, a tester saves the session as one file and an engineer opens it with the steps and logs in order.

It is made for internal builds: development, QA and staging. ISpect runs only with `--dart-define=ISPECT_ENABLED=true`. Without the flag every entry point is a `const`-guarded no-op that Dart's tree-shaker can drop from release builds.

[Live web demo](https://yelmuratoff.github.io/ispect/) (drop an exported log file in to walk through a session) · [Benchmarks](https://github.com/yelmuratoff/ispect/blob/benchmark-data/report.md)

<div align="center">
  <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/desktop.png?raw=true" width="760" alt="ISpect desktop log viewer" />
  <p><em>Desktop log viewer and standalone web demo.</em></p>
</div>

## Start here

Add the Flutter panel, paste this setup, and run an internal build. It is the
smallest complete `ispect` integration: guarded startup, in-app panel, and
navigation diagnostics.

```yaml
dependencies:
  flutter_localizations:
    sdk: flutter
  material_ui: ^1.11.0
  cupertino_ui: ^1.1.6
  ispect: ^8.0.0
```

ISpect builds on `material_ui`, the standalone Material package that Flutter
3.47 introduced, so the app's `MaterialApp` and localization delegates come
from `material_ui` and `cupertino_ui` too.

```dart
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:ispect/ispect.dart';
import 'package:material_ui/material_ui.dart';

void main() => ISpect.run(() => runApp(const MyApp()));

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _observer = ISpectNavigatorObserver();

  @override
  Widget build(BuildContext context) => MaterialApp(
        localizationsDelegates: [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          ...ISpectLocalizations.delegate(),
        ],
        navigatorObservers: ISpectNavigatorObserver.observers(
          observer: _observer,
        ),
        builder: (_, child) => ISpectBuilder.wrap(
          child: child!,
          options: ISpectOptions(observer: _observer),
        ),
        home: const Scaffold(body: Center(child: Text('My app'))),
      );
}
```

```bash
# Internal build: diagnostics active.
flutter run --dart-define=ISPECT_ENABLED=true

# Public release: omit the flag so the toolkit is inactive.
flutter build apk
```

### Choose the package you need

| Need | Package |
| --- | --- |
| In-app panel, log viewer and inspector | [`ispect`](https://pub.dev/packages/ispect) |
| Logs only, with no Flutter UI | [`ispectify`](https://pub.dev/packages/ispectify) |
| Dio or `http` requests | [`ispectify_dio`](https://pub.dev/packages/ispectify_dio) or [`ispectify_http`](https://pub.dev/packages/ispectify_http) |
| Plain `dart:io` `HttpClient` requests | [`ispectify_io`](https://pub.dev/packages/ispectify_io) |
| WebSocket frames | [`ispectify_ws`](https://pub.dev/packages/ispectify_ws) |
| gRPC calls | [`ispectify_grpc`](https://pub.dev/packages/ispectify_grpc) |
| Why the last launch ended (Android, iOS) | [`ispect_native`](https://pub.dev/packages/ispect_native) |
| OkHttp and `URLSession` requests (Android, iOS) | [`ispect_native`](https://pub.dev/packages/ispect_native) |
| What native code writes to its log (Android, iOS) | [`ispect_native`](https://pub.dev/packages/ispect_native) |
| Database or storage calls | [`ispectify_db`](https://pub.dev/packages/ispectify_db) |
| BLoC and Cubit events | [`ispectify_bloc`](https://pub.dev/packages/ispectify_bloc) |
| Riverpod providers | [`ispectify_riverpod`](https://pub.dev/packages/ispectify_riverpod) |
| Layout inspector only | [`ispect_layout`](https://pub.dev/packages/ispect_layout) |
| Long lists with a jump to any index | [`ispect_list`](https://pub.dev/packages/ispect_list) |
| The log viewer as a Flutter DevTools tab | [`ispect_devtools`](https://pub.dev/packages/ispect_devtools) |

Each adapter depends on `ispectify`; add `ispect` only when the Flutter UI is
useful. See the package README for the focused setup.

For GoRouter, AutoRoute, Supabase, Firebase Auth, push notifications, MQTT,
background tasks, Sentry and Crashlytics, copy a tested adapter from
[`integrations_example`](https://github.com/yelmuratoff/ispect/tree/main/integrations_example).
The [integration walkthroughs](https://github.com/yelmuratoff/ispect/blob/main/docs/INTEGRATION_GUIDES.md)
say what each one logs and where it stops.

### Focused runnable examples

The `ispect` showcase keeps one target per integration, alongside the full
`complex_example.dart` tour:

```bash
cd packages/ispect/example
flutter run -t lib/network/main.dart --dart-define=ISPECT_ENABLED=true
flutter run -t lib/ws/main.dart --dart-define=ISPECT_ENABLED=true
flutter run -t lib/db/main.dart --dart-define=ISPECT_ENABLED=true
flutter run -t lib/bloc/main.dart --dart-define=ISPECT_ENABLED=true
flutter run -t lib/riverpod/main.dart --dart-define=ISPECT_ENABLED=true
flutter run -t lib/routing/main.dart --dart-define=ISPECT_ENABLED=true
```

The standalone BLoC and Riverpod observer examples run without Flutter:

```bash
cd packages/ispectify_bloc/example && dart run -DISPECT_ENABLED=true main.dart
cd packages/ispectify_riverpod/example && dart run -DISPECT_ENABLED=true main.dart
```

## Preview

<table>
  <tr>
    <td align="center" width="33%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspector.png?raw=true" width="240" alt="Inspector panel" /><br />
      <sub><strong>Inspector</strong><br />Render tree, layout, spacing, transforms.</sub>
    </td>
    <td align="center" width="33%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/color_picker.png?raw=true" width="240" alt="Color picker" /><br />
      <sub><strong>Color picker</strong><br />Read on-screen colors and compare values.</sub>
    </td>
    <td align="center" width="34%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/json_viewer.png?raw=true" width="240" alt="JSON viewer" /><br />
      <sub><strong>JSON viewer</strong><br />Inspect structured payloads without leaving the app.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/settings.png?raw=true" width="240" alt="Settings panel" /><br />
      <sub><strong>Settings</strong><br />Tune capture, resources, processing, history, and filters.</sub>
    </td>
    <td align="center" width="33%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/share.png?raw=true" width="240" alt="Share sheet" /><br />
      <sub><strong>Export and share</strong><br />Send sessions and logs for debugging or QA.</sub>
    </td>
    <td align="center" width="34%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/performance.png?raw=true" width="240" alt="Performance overlay" /><br />
      <sub><strong>Performance overlay</strong><br />Live frame misses and dropped-frame counts.</sub>
    </td>
  </tr>
</table>

<div align="center">
  <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/http_composer.png?raw=true" width="240" alt="HTTP composer" />
  <p><em>HTTP composer - replay a captured request or build one from scratch, then send it through your registered client.</em></p>
</div>

<table>
  <tr>
    <td align="center" width="25%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/text.png?raw=true" width="180" alt="Typography inspector" /><br />
      <sub><strong>Typography</strong><br />Style, scaler, and overflow.</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/rich_text.png?raw=true" width="180" alt="Rich text inspector" /><br />
      <sub><strong>Rich text</strong><br />Span-by-span style breakdown.</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/borders.png?raw=true" width="180" alt="Borders and radii inspector" /><br />
      <sub><strong>Borders &amp; radii</strong><br />Per-side borders and corner formatting.</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/gradient.png?raw=true" width="180" alt="Gradient inspector" /><br />
      <sub><strong>Gradients</strong><br />Stops, <code>begin</code>/<code>end</code>, tile mode.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="25%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/dark_gradient.png?raw=true" width="180" alt="Dark theme gradient inspector" /><br />
      <sub><strong>Dark themes</strong><br />Decoration against dark backgrounds.</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/shadow_blur.png?raw=true" width="180" alt="Shadow and blur inspector" /><br />
      <sub><strong>Shadows &amp; blur</strong><br />Box shadows and backdrop filters.</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/network_image.png?raw=true" width="180" alt="Network image inspector" /><br />
      <sub><strong>Images</strong><br />Source, raw pixels, fit, and alignment.</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/rotated_box.png?raw=true" width="180" alt="Transform and clip inspector" /><br />
      <sub><strong>Transform &amp; clip</strong><br />Matrix decomposition and clip shape.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="25%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/compare.png?raw=true" width="180" alt="Compare two widgets" /><br />
      <sub><strong>Compare</strong><br />Pixel gaps between two widgets.</sub>
    </td>
    <td align="center" width="25%">
      <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/zoom.png?raw=true" width="180" alt="Zoom magnifier overlay" /><br />
      <sub><strong>Zoom</strong><br />Pixel-level magnifier overlay.</sub>
    </td>
  </tr>
</table>

## What it covers

| Capability        | What it does                                                                                                                                                                                                                                                                 |
| ----------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Release gating    | `kISpectEnabled` is a compile-time constant. Disabled builds tree-shake the toolkit out, so production binaries do not carry it.                                                                                                                                             |
| Debug panel       | Draggable in-app overlay with the log viewer, custom actions, and badges.                                                                                                                                                                                                    |
| Widget inspector  | Tap a widget to read its render box, decoration, constraints, padding, transforms, and text style.                                                                                                                                                                           |
| Structured logs   | Typed entries with severity, log-type keys, filters, bounded history, and JSON export/import.                                                                                                                                                                                |
| Network capture   | Request/response/error capture for Dio, the `http` package, gRPC, and WebSocket clients. Requests and responses are paired by correlation ID. |
| HTTP composer     | Replay a captured request or build one from scratch and send it through your registered `Dio`/`http` client, reusing its base URL, auth interceptors, and retries. Opt in with `ISpect.registerSender`; redacted values are re-added by the client at send time, not resent. |
| Database tracing  | One `dbTrace` extension wraps any storage call with timing, redaction, optional sampling, and a slow-query threshold.                                                                                                                                                        |
| BLoC observer     | Events, transitions, state changes, errors, and create/close hooks routed through the log pipeline.                                                                                                                                                                          |
| Riverpod observer | Provider add, update, dispose, and failure events routed through the log pipeline with the same redaction surface.                                                                                                                                                           |
| Redaction         | Auth headers, tokens, passwords, PII, and financial data masked before they reach logs, exports, observers, or the cURL helper.                                                                                                                                              |
| Observer hooks    | Forward selected log categories to your own sink through an `ISpectObserver` adapter.                                                                                                                                                                                        |
| Agent access      | Read-only `ext.ispect.*` VM service extensions let DevTools, scripts, and AI agents query the redacted log history of a running debug build.                                                                                                                                 |
| Localization      | 14 UI languages: en, ru, kk, zh, es, fr, de, pt, ar, ko, ja, hi, ckb, ku.                                                                                                                                                                                                    |

## Network workspace

- **Network rules:** switch the app "Offline" or to a "Slow network" from the panel, turn a captured request into a mock with "Mock this request", or pause a request and edit it before it continues. ISpect marks every result it caused, and "Reset all" removes the rules.
- **Repeat server responses:** open a session file or a stored day, tap "Repeat server responses", and the app gets the recorded responses in the same order. Each endpoint keeps its last response. Responses with masked or missing values are added turned off, so fill them in first. Query values are not compared, and the app has to use the same host as the recording.
- **Timeline:** the log viewer lists requests, GraphQL operations, database entries, WebSocket and SSE messages and app errors under the screen that was open, newest first, with a bar for each duration. A screen folds to one row. It also lists frequent calls, at least 5 of the same method and path within 3 seconds.
- **Capture:** server-sent events through `ispectify_dio` and `ispectify_http`, and `HttpClient` traffic through `ispectify_io`.
- **Trace context:** `traceparent` for the hosts you list, none by default.
- **gRPC:** with [`ispectify_grpc`](https://pub.dev/packages/ispectify_grpc), a call is one row in the grouped list and the timeline. It is not exported to HAR or replayed.

Rules need `ISpectDioRulesInterceptor` or `ISpectHttpRulesClient` in the client and end with the launch, unless you pin them. Native clients, gRPC and WebSocket traffic are not changed by rules, and `ispectify_io` does not run on web.

## App tools

A tester changes how the app behaves from "Tools" in the panel. Each tool is off until you register it:

```dart
ISpectOptions(
  displayOverrides: true,
  controls: [
    ISpectToggleControl(
      id: 'new_checkout',
      label: 'New checkout',
      read: () => flags.newCheckout,
      write: (value) => flags.newCheckout = value,
    ),
  ],
  storages: [preferencesStorage],
  onOpenLink: (link) => router.go(link.toString()),
)
```

- **Controls:** `ISpectToggleControl`, `ISpectChoiceControl`, `ISpectNumberControl` and `ISpectActionControl` cover flags, environments and other switches. Your app owns the value: ISpect reads it back after a write.
- **Display:** text size, theme, direction, bold text and reduced motion of the app. The ISpect screens stay as they are.
- **Storage:** extend `ISpectStorage` to list keys and read a value, masked, when the tester opens it. Editing and deleting need `allowsChanges`, and `hidesValues` keeps values unread. Adapters for SharedPreferences, Hive and secure storage are in [`ispectify_db/example/lib/storages`](https://github.com/yelmuratoff/ispect/tree/main/packages/ispectify_db/example/lib/storages).
- **Links:** open a deep link through your callback. Recent links show their parameters, with sensitive ones masked.
- **Pinned rules:** call `await ISpectNetworkRules.shared.restorePinned(storage)` before the app sends its first request, and a tester can keep a network rule after a restart.
- **Native logs:** pass `ISpectOptions(nativeLogs: native)`, and a tester turns on the native log of the app, see [Native logs](#native-logs). It changes nothing in the app, so it is not listed as a change.

What ISpect changed is listed in the panel, the log viewer, the session steps and the bug report, and "Reset all" puts it back. Stored values are in none of them. An opened link or a run action cannot be undone. See [App tools](https://github.com/yelmuratoff/ispect/blob/main/docs/SECURITY.md#app-tools) for the limits.

## Steps and bug reports

```dart
ISpectOptions(
  observer: observer,
  recordUserActions: true,
  recordScreen: true,
  onShare: (request) async {
    // Send request.filePaths, for example with package:share_plus.
  },
  onSendReport: (request) async {
    // Send request.markdown and request.sessionJson to your tracker.
    // Return a link or a ticket key, and throw when sending fails.
    return null;
  },
  reportDestination: 'Jira',
)
```

- **Steps:** the log viewer lists screens, taps, app state changes, failed requests and errors in order. The share button sends, saves or copies them as Markdown. A tap keeps the widget type, a string `ValueKey` or `Semantics.identifier` and the route, never a label, typed text or position.
- **Report a bug:** from the panel, a tester writes what went wrong, checks what will be included and shares it through `onShare`, for example to a team chat. `request.filePaths` starts with the session file, followed by the masked pictures as PNG files, and `request.text` is the report as Markdown. Without `onShare`, and on web, the file is saved. "Copy text" copies the Markdown.
- **Send to a tracker:** with `onSendReport`, a second button passes the redacted title, Markdown, report and session file to your code, on web too. `reportDestination` names it, as in "Send to Jira". It becomes the main button when the app cannot share. See the GitLab and Jira versions in [`integrations_example`](https://github.com/yelmuratoff/ispect/tree/main/integrations_example).
- **No second ticket:** a report that seemed to fail may have arrived. `request.id` stays the same when the same report is sent again, so write it into the ticket and look for it before you create one. The GitLab and Jira versions do that.
- **Your own fields:** `reportFields` adds choices and text fields to the form, such as the severity or a ticket number. A required field has to be filled in before the report is sent.
- **Send later:** with `reportStore: ISpectFileReportStore()`, a report that `onSendReport` could not send can be kept on the device and sent again from the form. An unfinished text returns after a restart. Redacted data of at most five reports is stored and deleted after seven days. Nothing is stored without the option or on web. Implement `ISpectReportStore` to keep it somewhere else, for example encrypted.
- **Failed requests:** the ticket lists the last failed requests with the status, duration and a masked cURL command.
- **Error code:** a report about an error carries a short code that stays the same when the same failure happens again. Search your tracker for it to find duplicates.
- **Open from anywhere:** call `ISpect.openBugReport()`, or pick "Report a bug" on a failed log of this session. It returns false when ISpect is disabled, turned off or not mounted.
- **Mark a moment:** "Mark moment" in the panel keeps the time, the open screen and a masked picture, so that the tester can go on and describe the bug later. `ISpect.markMoment(note: '…')` does the same in code. The next report carries up to ten moments. Tap one in the form to see its picture and the steps around it.
- **Screenshot:** the tester can add a picture of the screen that was open, draw on it and hide more of it, or choose a frame of the replay. Text, images and custom painting are masked.
- **Replay:** with `recordScreen`, the report carries masked frames of what led to the bug, at most one per second.
- **Open a report:** paste or load the file in the log viewer, open it in the web viewer, or show it with `ISpectSessionScreen`. The replay plays next to the steps when you press "Play". ISpect 7.2.0 imports the file but does not show the report or its pictures.

Cover sensitive regions with `ISpectMask`, and show static content with `ISpectMask(masked: false)`. Colors, icons and the size of covered areas stay visible; see [Screenshots and replay](https://github.com/yelmuratoff/ispect/blob/main/docs/SECURITY.md#screenshots-and-replay).

Recording is off by default. Clicks inside an `iframe` on web and activation by a hardware keyboard are not recorded, a custom widget appears as `InkWell` or `GestureDetector`, and an identifier that contains a person's name in plain letters is kept.

## Why the last launch ended

Dart code cannot see an ANR, a native crash or a kill for memory. Add [`ispect_native`](https://pub.dev/packages/ispect_native), and the next launch says what happened:

```dart
final native = ISpectNative();

void main() => ISpect.run(
      () {
        WidgetsFlutterBinding.ensureInitialized();
        unawaited(native.start(ISpect.logger));
        runApp(const MyApp());
      },
      logger: ISpectFlutter.init(fileHistory: const FileLogHistoryOptions()),
    );
```

Then pass `ISpectOptions(launchEnds: native)` to `ISpectBuilder.wrap`.

- **Log viewer:** the Sessions screen shows "Last launch" with the reason, and one tap opens the logs of that launch. This needs file history.
- **Bug report:** after a crash or a hang, the bug button has a dot, and the form offers to report the last launch with its reason and logs.
- **Log:** each new end is logged once as `launch-end`, a failed step of the current session.
- **Quiet exits:** a swipe from recents, a force stop, `exit()`, an update and a low-memory kill of an app in the background report nothing.
- **Platforms:** Android 11 or later, and iOS 15 or later on a device. A kill for memory is reported on iOS 27 and later only.

The [`ispect_native` README](https://pub.dev/packages/ispect_native) lists what is stored, the limits and the footprint.

## Requests of native clients

With `ispect_native` started, add one hook to your own native client, and its requests appear in the same network log as your Dart requests:

```kotlin
OkHttpClient.Builder().addInterceptor(ISpectOkHttpInterceptor())
```

```swift
URLSession(configuration: .default, delegate: ISpectURLSessionDelegate(), delegateQueue: nil)
```

Requests before `start` are not logged, except that on iOS a request that is still running then can be logged when it ends, without its response body. Network rules and replay do not apply to native requests. The [`ispect_native` README](https://pub.dev/packages/ispect_native#native-requests) says which `URLSession` calls give a body and lists the other limits.

## Native logs

With `ispect_native` started and `ISpectOptions(nativeLogs: native)`, a tester turns on "Native logs" in Tools, and what native code of the app writes to its log appears in the log viewer as `native-log`, redacted. Nothing is captured before that or after a restart of the app.

- **Android:** `Log.*`, `System.out` and `System.err` of the app's own process, starting with the lines the system still holds.
- **iOS:** `NSLog`, Swift `print` and stderr from that moment on. "Read system log" adds what `Logger` and `os_log` wrote since the launch or the last read.

The [`ispect_native` README](https://pub.dev/packages/ispect_native#native-logs) says what is held in memory and lists the limits.

## Compared to the obvious alternatives

| Tool                    | What it does well                                                            | Where ISpect fits                                                                                                                   |
| ----------------------- | ---------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| Flutter DevTools        | Profiling, memory, CPU, debugger, widget inspector when the IDE is attached. | DevTools needs an IDE connection. ISpect runs inside the app and lets a QA build export a session for offline inspection.           |
| Sentry, Crashlytics     | Production crash reporting, release health, alerts, retention.               | ISpect captures detail before the app ships. It is not a production telemetry replacement.                                          |
| Per-client interceptors | Logging request bodies to the console.                                       | ISpect correlates network, logs, database calls, BLoC events, and navigation in one viewer that shares a single redaction pipeline. |

## Data handling

ISpect captures only the integrations you add. By default they record full
values, such as bodies, headers and states, within size limits and after
redaction.

Redaction is on by default for every supported network and database interceptor. The shared engine masks auth headers, cookies, bearer tokens, passwords, API keys, common PII (emails, phone numbers, SSN-class IDs), and financial fields. Application-specific keys (tenant IDs, internal tokens, account numbers) belong in the global policy, because only your team knows what counts as sensitive in your data model:

```dart
ISpectRedaction.configure(
  service: RedactionService(
    additionalSensitiveKeys: {'tenant_id', 'internal_token'},
  ),
);
```

Logs, traces, saved files, interceptors, exports, the clipboard and cURL commands all use this policy. Flutter apps can pass the same service through `ISpect.run(redactionService: ...)` for a policy that is restored by `ISpect.dispose()`. An explicit service supplied to one integration remains a local override. `ISpectRedaction.enabled` remains the global masking switch.

A few habits that pay off on shared internal builds:

- Use `metadataOnly()` or `compact` presets when a shared build needs stronger data minimization.
- Use `DiagnosticCaptureMode.strict` when application-defined `toJson()` and
  `toString()` methods must never run; balanced capture is the useful default.
- Register your domain-specific redaction keys before sharing exported sessions outside the engineering team.
- Treat exported `.json` sessions according to the data class they contain. They are plain-text artifacts and travel through the same channels as any internal log.
- Review observer adapters before pointing them at a centralized sink. An observer sees whatever category you choose to forward.
- Keep release pipelines free of `--dart-define=ISPECT_ENABLED=true`. The flag is the only thing that turns the toolkit on.

[Security and data handling](https://github.com/yelmuratoff/ispect/blob/main/docs/SECURITY.md) has the full policy and a rollout checklist.

## Configuration

The defaults suit a normal debugging session. [Configuration](https://github.com/yelmuratoff/ispect/blob/main/docs/CONFIGURATION.md) explains how to change them:

- keep less data, or only metadata, on shared builds;
- raise or lower size limits for logs, bodies and exports;
- keep logs on disk between launches.

## DevTools and coding agents

Add `ispect_devtools` to `dev_dependencies` to read the running app's logs in a
Flutter DevTools tab, with the same search, filters and network details as the
in-app panel. See the [`ispect_devtools` README](https://pub.dev/packages/ispect_devtools).

Scripts and coding agents can read the same redacted logs from a debug or
profile build through [VM service extensions](https://github.com/yelmuratoff/ispect/blob/main/packages/ispectify/README.md#vm-service-extensions).

## Production safety

ISpect is flag-gated at compile time. When `ISPECT_ENABLED` is not defined, `ISpect.run()`, `ISpectBuilder.wrap(...)`, and `ISpectLocalizations.delegate()` resolve to `const`-guarded no-ops. Because the disabled path is a compile-time constant, release builds let Dart's tree-shaker drop the inactive toolkit code.

The flag is a build-time decision, not a runtime toggle. ISpect does not enable itself in production. A release pipeline opts in only if it explicitly passes `--dart-define=ISPECT_ENABLED=true`.

```bash
# Internal build, toolkit active.
flutter run --dart-define=ISPECT_ENABLED=true

# Release build, toolkit inactive.
flutter build apk
```

Release checklist:

- Keep production jobs free of `--dart-define=ISPECT_ENABLED=true`.
- Keep debug-only setup inside `ISpect.run(...)` and `ISpectBuilder.wrap(...)` entry points.
- Check the generated artifact if your compliance process needs binary evidence.

CI builds the same release twice, with and without the flag, and fails if the
disabled build still contains ISpect code. [Quality gates](https://github.com/yelmuratoff/ispect/blob/main/docs/QUALITY.md#production-safety) lists what it checks.

Native code is different. With `ispect_native`, an Android release without the
flag has none of the code that reads exit reasons or captures requests. iOS has no such gate: the
plugin's native code stays in the app and subscribes to nothing. The
[`ispect_native` README](https://pub.dev/packages/ispect_native) says how to keep
it out of store builds.

## Requirements and policies

`ispect` and `ispect_layout` need Flutter 3.47 or newer, the first release with
`material_ui`. The `ispectify*` packages are pure Dart and need Dart 3.6.

- [Compatibility](https://github.com/yelmuratoff/ispect/blob/main/docs/COMPATIBILITY.md): supported SDKs and release lines
- [Security and data handling](https://github.com/yelmuratoff/ispect/blob/main/docs/SECURITY.md): redaction and a rollout checklist
- [Deprecations](https://github.com/yelmuratoff/ispect/blob/main/docs/DEPRECATIONS.md): what changed and how to migrate
- [Performance](https://github.com/yelmuratoff/ispect/blob/main/docs/PERFORMANCE.md): what is measured and the latest [benchmark report](https://github.com/yelmuratoff/ispect/blob/benchmark-data/report.md)
- [Integration walkthroughs](https://github.com/yelmuratoff/ispect/blob/main/docs/INTEGRATION_GUIDES.md): Clean Architecture, BLoC, Riverpod, routing, gRPC and other integrations
- [Use cases](https://github.com/yelmuratoff/ispect/blob/main/docs/USE_CASES.md): what ISpect is for and what it is not
- [Setup prompt for AI assistants](https://github.com/yelmuratoff/ispect/blob/main/docs/prompt.md)
- [Roadmap](https://github.com/yelmuratoff/ispect/blob/main/ROADMAP.md)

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
