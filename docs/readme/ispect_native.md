<!-- partial:header -->

`ispect_native` tells the [ISpect toolkit](#the-ispect-toolkit) why the last launch of your app ended: an ANR, a native crash or a low-memory kill that no Dart code could see.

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

Build with `--dart-define=ISPECT_ENABLED=true`. Without it nothing is recorded, no channel is called, and the Android build compiles an empty plugin. On iOS the native code stays in the app, see [iOS footprint](#ios-footprint).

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

Measured on a prototype with the same Gradle gate: a release build without `ISPECT_ENABLED` keeps 380 bytes of dex, against 8,352 bytes without the gate.

## iOS footprint

iOS has no gate. Measured on a prototype, the plugin adds 48,184 bytes to an unsigned release app also without `ISPECT_ENABLED`. It does nothing there, because only Dart starts it.

Flutter links every plugin that the app depends on. To keep the package out of store builds, build them without the `ispect_native` dependency and without the code that imports it, for example by adding both only in the CI step that makes internal builds.

<!-- partial:redaction_short -->

<!-- partial:install_matrix -->

<!-- partial:footer -->
