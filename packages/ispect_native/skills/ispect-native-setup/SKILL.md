---
name: ispect-native-setup
description: Use when a Flutter app with ISpect should say why its last launch ended, such as an ANR, a native crash or a low-memory kill on Android.
---

# Set up ispect_native

1. Add `ispectify` and `ispect_native` to the app's dependencies.
2. Create one `ISpectNative` instance. After the Flutter binding is initialized, call `unawaited(native.start(logger))` with the app's logger. Do not await it before `runApp`.
3. With the `ispect` UI, pass the same instance as `ISpectOptions(launchEnds: native)`.
4. To open the logs of the launch that ended, give the logger a `RollingFileLogHistory` before `start`.
5. Build with `--dart-define=ISPECT_ENABLED=true`. Without it nothing is recorded and the Android build leaves the native code out.

Exit reasons need Android 11 or later.
