---
name: ispect-native-setup
description: Use when a Flutter app with ISpect should say why its last launch ended, such as an ANR, a native crash or a low-memory kill on Android or iOS, should log the requests of its OkHttp or URLSession clients, or should let a tester see what its native code writes to the log.
---

# Set up ispect_native

1. Add `ispectify` and `ispect_native` to the app's dependencies.
2. Create one `ISpectNative` instance. After the Flutter binding is initialized, call `unawaited(native.start(logger))` with the app's logger. Do not await it before `runApp`.
3. With the `ispect` UI, pass the same instance as `ISpectOptions(launchEnds: native)`.
4. To open the logs of the launch that ended, give the logger a `RollingFileLogHistory` before `start`.
5. If a crash SDK in the app reads MetricKit, create the instance with `ISpectNative(useMetricKit: false)`, or that SDK can lose its report. ISpect then reports no ends on iOS.
6. Build with `--dart-define=ISPECT_ENABLED=true`. Without it nothing is recorded or captured and the Android build leaves the native code out.

## Native requests

Only for the native clients the app owns. `start` already listens, so add the hook and nothing else.

- OkHttp, in Kotlin: `import dev.ispect.ispect_native.ISpectOkHttpInterceptor`, then `.addInterceptor(ISpectOkHttpInterceptor())` as the last application interceptor. Do not use `addNetworkInterceptor`.
- `URLSession`, in Swift: `import ispect_native`, then create the session with `delegate: ISpectURLSessionDelegate(forwardingTo: oldDelegate)`. A delegate cannot be changed after the session is created.
- For the response body of a completion handler or an `async` call, keep the hook and call `hook.dataTask(in: session, with: request) { ... }` or `try await hook.data(in: session, for: request)`.
- Settings: `ISpectNative(requests: const ISpectNativeRequestSettings(...))`. `enabled: false` captures nothing.

## Native logs

- With the `ispect` UI, pass the instance as `ISpectOptions(nativeLogs: native)`. The user starts the capture with "Native logs" in Tools. Do not turn it on for them.
- Without the UI, call `native.setLogCapture(enabled: true)` after `start`, and on iOS `native.readSystemLog()`.
- Android shows `Log.*`, `System.out` and `System.err` of the app's own process, starting with the lines the system still holds. iOS shows `NSLog`, Swift `print` and stderr from the moment the switch is on. `Logger` and `os_log` need "Read system log".
- Do not add `READ_LOGS` or change `Info.plist` for it.
- Lines wait in memory, at most 1,000 entries and 1 MB, and lost ones are reported. The logger redacts them by known patterns, so a secret in an unusual form can stay.
- Android: the system can drop lines in a burst and cuts long messages, and lines of system frameworks in the app's process are included.
- iOS: no history before the switch. A read of the system log takes seconds, shows private arguments as `<private>` and has no debug level. The capture replaces stdout and stderr, so turning it off drops a redirection that another SDK made in between, and a crash can lose the last console lines. `OSLogPreferences` can show private arguments in an internal build; Apple advises against it in a release.
- With several Flutter engines, the last one that turned the capture on gets the entries.
- Not tested: physical Android devices, Android below 16, iOS below 27.2, a start from the home screen on iOS, other SDKs that redirect the output, and an attached debugger.

## Limits

- Requests before `start` are not logged, except that on iOS a request that is still running then can be logged when it ends, without its response body. Network rules, replay and trace headers do not apply to native requests.
- iOS: downloads are logged without a response body. A request body is logged only when set as `httpBody`, so upload tasks and requests with `httpBodyStream` are logged without it. A delegate set on a single task can hide it from the hook.
- A stream is logged when it ends, only the handshake of a WebSocket is logged, and an OkHttp response that is neither read nor closed gets no outcome.

- Android: exit reasons need Android 11 (API 30) or later.
- iOS: reports need iOS 15 or later on a device. The simulator delivers none.
- iOS: a kill for memory is reported on iOS 27 or later only.
- iOS footprint: there is no gate. The native code stays in the app also without `ISPECT_ENABLED`, where it does nothing. To keep it out of a store build, build without the `ispect_native` dependency and the code that imports it.
