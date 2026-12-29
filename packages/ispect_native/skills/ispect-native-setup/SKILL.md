---
name: ispect-native-setup
description: Use when a Flutter app with ISpect should say why its last launch ended, such as an ANR, a native crash or a low-memory kill on Android or iOS.
---

# Set up ispect_native

1. Add `ispectify` and `ispect_native` to the app's dependencies.
2. Create one `ISpectNative` instance. After the Flutter binding is initialized, call `unawaited(native.start(logger))` with the app's logger. Do not await it before `runApp`.
3. With the `ispect` UI, pass the same instance as `ISpectOptions(launchEnds: native)`.
4. To open the logs of the launch that ended, give the logger a `RollingFileLogHistory` before `start`.
5. If a crash SDK in the app reads MetricKit, create the instance with `ISpectNative(useMetricKit: false)`, or that SDK can lose its report. ISpect then reports no ends on iOS.
6. Build with `--dart-define=ISPECT_ENABLED=true`. Without it nothing is recorded and the Android build leaves the native code out.

## Limits

- Android: exit reasons need Android 11 (API 30) or later.
- iOS: reports need iOS 15 or later on a device. The simulator delivers none.
- iOS: a kill for memory is reported on iOS 27 or later only.
- iOS footprint: there is no gate. The native code stays in the app also without `ISPECT_ENABLED`, where it does nothing. To keep it out of a store build, build without the `ispect_native` dependency and the code that imports it.
