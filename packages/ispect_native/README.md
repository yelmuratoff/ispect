<!--
  GENERATED FILE - do not edit by hand.
  Source:     docs/readme/ispect_native.md
  Regenerate: dart run tool/bin/ispect_tool.dart readme
-->

<div align="center">
  <img src="https://raw.githubusercontent.com/yelmuratoff/ispect/main/assets/brand/logo-plate.png" width="380" alt="ISpect, diagnostics for Flutter">

  <p>
    <a href="https://pub.dev/packages/ispect_native">
      <img src="https://img.shields.io/pub/v/ispect_native?include_prereleases&style=flat-square&labelColor=1b1b1f&color=2f6fe0" alt="pub version">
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

`ispect_native` tells the [ISpect toolkit](#the-ispect-toolkit) what no Dart code can see: why the last launch of your app ended, such as an ANR, a native crash or a low-memory kill, which requests your native clients made, and what native code writes to its log.

- Requests of OkHttp and `URLSession` appear in the ISpect network log after you add one hook to your own client, see [Native requests](#native-requests).
- A tester turns on the native log of the app in the ISpect Tools screen, see [Native logs](#native-logs).
- Each new end is logged once with the key `launch-end`, as a failed step of the current session.
- `ISpectNative` is a `LaunchEndSource`, so the ISpect log viewer can show the reason and open the logs of the launch that ended.
- Ordinary exits stay quiet: a swipe from recents, a force stop, `exit()`, an update and a low-memory kill of an app in the background.

Android and iOS. On other platforms and on web, `start` does nothing.

## Install

```yaml
dependencies:
  ispect: ^8.0.0
  ispectify: ^8.0.0
  ispect_native: ^8.0.0
```

## Quick start

Keep one instance, start it after the Flutter binding is initialized and do not await it before `runApp`:

```dart
import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect_native/ispect_native.dart';

final native = ISpectNative();

unawaited(native.start(ISpect.logger));

final options = ISpectOptions(launchEnds: native);
```

Pass `options` to `ISpectBuilder`. Without the `ispect` UI, read the same data with `native.lastLaunch()` and `native.load()`.

To open the logs of an earlier launch, the logger needs file history (`RollingFileLogHistory`) before `start`. Without it the end is still logged.

Build with `--dart-define=ISPECT_ENABLED=true`. Without it nothing is recorded or captured, no channel is called, and the Android build holds none of the code that does it. On iOS the native code stays in the app, see [iOS footprint](#ios-footprint).

## Native requests

Requests of OkHttp on Android and `URLSession` on iOS are logged as `http-request` and `http-response` or `http-error`, with the network model, redaction, limits and settings of the Dart adapters. Start `ISpectNative` as in [Quick start](#quick-start), then add the hook to each client you want to see. No other client is changed: there is no swizzling and no `URLProtocol`.

### OkHttp

Add the interceptor as an application interceptor, with `addInterceptor`, last in the list, so it sees what your other interceptors added. Your app brings OkHttp 4 or 5. The plugin adds no dependency, and an app without OkHttp builds with R8 and gets nothing extra.

```kotlin
import dev.ispect.ispect_native.ISpectOkHttpInterceptor
import okhttp3.OkHttpClient

val client = OkHttpClient.Builder()
    .addInterceptor(AuthInterceptor())
    .addInterceptor(ISpectOkHttpInterceptor())
    .build()
```

### URLSession

Make the hook the delegate of your session. Pass the delegate the session had to `forwardingTo`, and every call goes on to it. Leave the argument out if there was none.

```swift
import ispect_native

let hook = ISpectURLSessionDelegate(forwardingTo: sessionDelegate)
let session = URLSession(configuration: .default, delegate: hook, delegateQueue: nil)
```

A session delegate does not get the response body of a completion handler or an `async` call. Use the two calls of the hook, on a session whose delegate is that hook, to log it:

```swift
let (data, response) = try await hook.data(in: session, for: request)

let task = hook.dataTask(in: session, with: request) { data, response, error in }
task.resume()
```

| Call | Request body | Response body |
| --- | --- | --- |
| A data task whose data arrives at the session delegate | `httpBody` | Yes |
| `hook.data(in:for:)` and `hook.dataTask(in:with:completionHandler:)` | `httpBody` | Yes |
| `data(for:)` and `dataTask(with:completionHandler:)` of the session | `httpBody` | No |
| A download | `httpBody` | No |
| An upload task, from data, a file or a stream | No | Only when it arrives at the session delegate |

A request body is logged only when the request carries it as `httpBody`. A request with `httpBodyStream` and every upload task are logged without it.

### Settings

```dart
final native = ISpectNative(
  requests: const ISpectNativeRequestSettings(printResponseHeaders: false),
);
```

`ISpectNativeRequestSettings` has the switches of the other adapters, with redaction on by default. `enabled: false` captures nothing. Bodies of `text/*`, JSON, XML and `application/x-www-form-urlencoded` are copied, and other types are logged without the body. A body is copied only when a switch prints it, up to `maxNetworkBodyBytes` of the resource limits and at most 4 MB. A longer body is logged as truncated.

### What is held

Events wait in memory for Dart: at most 256 events and 4 MB of bodies. A burst or a busy Dart isolate never blocks a request: the oldest events leave first, and a warning says how many were lost. A request in flight also holds its own copy of each body up to the limit. Dart keeps up to 256 requests that wait for their outcome.

The capture writes nothing to disk. Dart redacts each entry before the logger gets it, and from there it is kept like any other log entry, so file history saves it redacted.

### Limits of native requests

- Requests before `ISpectNative.start` are not logged. On iOS a request that is still running then can be logged when it ends, without its response body.
- iOS: a response body needs a data task with a delegate, or one of the two calls of the hook, so downloads are logged without it. A request body needs `httpBody`, so upload tasks and requests with `httpBodyStream` are logged without it. On iOS 15 both entries are written when the request ends.
- iOS: a delegate set on a single task can hide it from the session delegate. A client that insists on its own delegate class cannot use the hook, and code that casts `session.delegate` gets the hook.
- A stream is logged when it ends, and only the handshake of a WebSocket is logged.
- An OkHttp response that the app neither reads nor closes gets no outcome entry.
- Headers that the client adds below the hook, such as stored cookies, are not in the request entry.
- Network rules, replay and trace headers do not apply to native requests.
- With several Flutter engines, the last one that started gets the entries.
- Not tested: physical devices, Android below 16, iOS below 27.2, an iOS release run, HTTP/2 and HTTP/3, duplex bodies, Cronet, Ktor, Retrofit and Alamofire.

The hooks were checked on a prototype of this approach: an Android 16 emulator with a release build and OkHttp 4.12.0 and 5.3.2, and an iPhone 18 Pro simulator with iOS 27.2 and a debug build. The app saw the same result with and without the hook for synchronous and asynchronous calls, a one-shot body, multipart, gzip, 3 MB, an unread body, a stream, a redirect, a 500, a refused connection, a cancel and a WebSocket, and on iOS also for uploads, downloads, basic authentication, `async` calls and a background session. Raw events held test secrets and logged entries held none. No event was lost in 300 calls in a row. A small local request took about 0.45 ms without and 1.1 ms with the OkHttp interceptor, and about 1.0 and 1.3 ms with the `URLSession` delegate, where the measurement is noisy.

## Native logs

What Kotlin, Java, Swift and Objective-C code of the app writes to its log appears in the ISpect log viewer with the key `native-log`. Start `ISpectNative` as in [Quick start](#quick-start) and pass it as `nativeLogs`:

```dart
final options = ISpectOptions(launchEnds: native, nativeLogs: native);
```

The user starts it: a tester turns on "Native logs" in the Tools screen of ISpect. Nothing is captured before that, and nothing after a restart of the app. Without the `ispect` UI, call `native.setLogCapture(enabled: true)` after `start`, and on iOS `native.readSystemLog()`.

### What each platform shows

| | Android | iOS, the switch | iOS, "Read system log" |
| --- | --- | --- | --- |
| Source | `Log.*`, `System.out` and `System.err` of the app's own process | `NSLog`, Swift `print` and stderr of the app | `Logger` and `os_log` of the app's own process |
| From | The lines the system still holds for this process, then new ones | The moment the switch is on | The launch, or the last read |
| Level | The level of the line | `info` | `debug`, `info`, `error` or `critical` |
| Source name | The tag | `NSLog`, `stdout` or `stderr` | `subsystem/category`, or the sender |
| Time | Of the line | When it was read | Of the entry |
| Entry | One message, also with several lines | One line. `NSLog` keeps the stderr lines that arrive with it | One entry of the system log |

The lines of Dart `print` and of the ISpect console output are skipped, and a `native-log` entry is not printed to the console, so ISpect's own output causes no new entry. An `ISpectObserver` of yours that writes every entry to stdout can make the iOS capture loop, so skip the `native-log` key there. With the switch off, the output on iOS goes only where it went before. "Read system log" works with the switch on or off, needs iOS 15 or later, and skips the entries of subsystems that start with `com.apple.`, of Flutter and of `NSLog`. It runs outside the main thread and shows progress.

### What is held and redacted

Lines wait in memory for Dart: at most 1,000 entries and 1 MB of text, and a message is cut at 16,384 characters. A burst, a busy Dart isolate or a failing channel never blocks the app: the oldest entries leave first, and a warning says how many were lost. One read of the iOS system log returns at most the newest 1,000 entries. The capture writes nothing to disk.

The lines reach Dart unredacted over a method channel and never leave the process on the way. The logger redacts each entry, so from there it is kept like any other: file history, exports and bug reports can carry it, redacted. Free text is redacted by known patterns, so a secret in an unusual form can stay. In a test with 11 secrets in free text, an email address and `Token(value=...)` stayed.

### Limits of native logs

- Android: the system can drop lines in a burst and cuts long messages.
- Android: lines of the system frameworks in the app's process are included.
- iOS: there is no history before the switch. `Logger` and `os_log` need the separate action, which takes seconds, shows private arguments as `<private>` and has no debug level.
- iOS: the capture replaces stdout and stderr of the process. Turning it off puts back what was there when it was turned on, so an SDK that redirected them in between loses its redirection. If the app crashes, the last lines may not reach the console.
- iOS: `OSLogPreferences` in `Info.plist` can show private arguments in an internal build. Apple advises against it in a release.
- Free text is redacted by known patterns, so a secret in an unusual form can stay.
- With several Flutter engines, the last one that turned the capture on gets the entries.
- Not tested: physical Android devices, Android below 16, iOS below 27.2, a start from the home screen on iOS, other SDKs that redirect the output, and an attached debugger.

The approach was checked on a prototype. On an Android 16 emulator with a release build, an app read the log of its own process without a permission or a dialog, a first read took 7 to 450 ms, and 20 of 20 new lines arrived within about 8 ms. The system cut a message at about 4,059 characters and kept 12 to 36% of a burst of 5,000 lines. The exact binary format with `--pid` and `-T` was checked from `adb shell`, not from an app. On an iPhone 17 with iOS 27.2 and a release build, the redirected output held the full text of `NSLog`, Swift `print` and stderr and nothing of `Logger` and `os_log`, all of 1,000 `NSLog` lines arrived, an `NSLog` call took 15 µs instead of 2 µs, and nothing more arrived after the output was restored. A read of the system log took 1.6 to 4.7 s.

## iOS reports

iOS does not offer a list of earlier exits. It delivers diagnostic reports through MetricKit, usually shortly after the next launch subscribes. iOS 27 and later use `MetricManager`, iOS 15 to 26 use `MXMetricManager`. Each new end is logged when its report arrives.

If your app has a crash SDK that reads MetricKit, create the instance with `useMetricKit: false`:

```dart
final native = ISpectNative(useMetricKit: false);
```

> **Warning:** MetricKit does not promise a report to every subscriber. In a test on iOS 27, when the new API subscribed first and the old one 2 seconds later, the old one got nothing in 4 of 4 runs. A crash SDK that uses the old API can lose its report. With `useMetricKit: false`, ISpect leaves the reports to that SDK and reports no ends on iOS.

## What is stored

A journal in the app's no-backup directory (Android), or in Application Support and excluded from backup (iOS), holds the newest 64 launches (launch id, process id, start time) and the newest 64 bad ends (kind, time, short detail). The detail is a signal name for a native crash, the kind of watchdog such as `scene-update` for an iOS watchdog kill, or, for an ANR, one of a fixed list of system phrases such as `Input dispatching timed out`. Any other ANR message is dropped. No trace, stack or memory map is stored or logged.

`ISpectNative.clear()` forgets the ends.

## Limits

- Exit reasons need Android 11 (API 30) or later.
- iOS reports need iOS 15 or later on a device. The simulator delivers none.
- A kill for memory is reported on iOS 27 and later only.
- An iOS report without a process id is logged but opens no launch.
- An end before `ISpectNative.start` is not matched to a launch.
- Up to one second of the last logs can be missing, because file history saves on a timer.
- A hang that the app survives is not reported.
- Exits of another process of the app are ignored.
- The exit reasons of the system were checked on an Android emulator with API 36, and the MetricKit reports on an iPhone 17 with iOS 27.2.1, both with a prototype of this approach. Vendor firmware, Android 11 to 15, iOS 15 to 26 and real crash SDKs were not tested.

## Android footprint

Measured on a prototype with the same Gradle gate, before request and log capture existed: a release build without `ISPECT_ENABLED` keeps 380 bytes of dex, against 8,352 bytes without the gate. Such a build of an app that uses `ISpectOkHttpInterceptor` also keeps an interceptor that only passes the call on.

## iOS footprint

iOS has no gate. Measured on a prototype, before request and log capture existed, the plugin adds 48,184 bytes to an unsigned release app also without `ISPECT_ENABLED`. The size with request and log capture was not measured. The code does nothing there, because only Dart starts it, and the hook only passes calls on.

Flutter links every plugin that the app depends on. To keep the package out of store builds, build them without the `ispect_native` dependency and without the code that imports it, for example by adding both only in the CI step that makes internal builds.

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
