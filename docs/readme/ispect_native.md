<!-- partial:header -->

`ispect_native` tells the [ISpect toolkit](#the-ispect-toolkit) what no Dart code can see: why the last launch of your app ended, such as an ANR, a native crash or a low-memory kill, and which requests your native clients made.

- Requests of OkHttp and `URLSession` appear in the ISpect network log after you add one hook to your own client, see [Native requests](#native-requests).
- Each new end is logged once with the key `launch-end`, as a failed step of the current session.
- `ISpectNative` is a `LaunchEndSource`, so the ISpect log viewer can show the reason and open the logs of the launch that ended.
- Ordinary exits stay quiet: a swipe from recents, a force stop, `exit()`, an update and a low-memory kill of an app in the background.

Android and iOS. On other platforms and on web, `start` does nothing.

## Install

```yaml
dependencies:
  ispect: ^{{version}}
  ispectify: ^{{version}}
  ispect_native: ^{{version}}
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

Measured on a prototype with the same Gradle gate, before request capture existed: a release build without `ISPECT_ENABLED` keeps 380 bytes of dex, against 8,352 bytes without the gate. Such a build of an app that uses `ISpectOkHttpInterceptor` also keeps an interceptor that only passes the call on.

## iOS footprint

iOS has no gate. Measured on a prototype, before request capture existed, the plugin adds 48,184 bytes to an unsigned release app also without `ISPECT_ENABLED`. The size with request capture was not measured. The code does nothing there, because only Dart starts it, and the hook only passes calls on.

Flutter links every plugin that the app depends on. To keep the package out of store builds, build them without the `ispect_native` dependency and without the code that imports it, for example by adding both only in the CI step that makes internal builds.

<!-- partial:redaction_short -->

<!-- partial:install_matrix -->

<!-- partial:footer -->
