<!-- partial:header -->

`ispect_native` tells the [ISpect toolkit](#the-ispect-toolkit) why the last launch of your app ended: an ANR, a native crash or a low-memory kill that no Dart code could see.

- Each new end is logged once with the key `launch-end`, as a failed step of the current session.
- `ISpectNative` is a `LaunchEndSource`, so the ISpect log viewer can show the reason and open the logs of the launch that ended.
- Ordinary exits stay quiet: a swipe from recents, a force stop, `exit()`, an update and a low-memory kill of an app in the background.

Android only for now. On other platforms and on web, `start` does nothing.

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

Build with `--dart-define=ISPECT_ENABLED=true`. Without it nothing is recorded, no channel is called, and the Android build compiles an empty plugin.

## What is stored

A journal in the app's no-backup directory holds the newest 64 launches (launch id, process id, start time) and the newest 64 bad ends (kind, time, short detail). The detail is a signal name for a native crash, or, for an ANR, one of a fixed list of system phrases such as `Input dispatching timed out`. Any other ANR message is dropped. No trace, stack or memory map is read or stored.

`ISpectNative.clear()` forgets the ends.

## Limits

- Exit reasons need Android 11 (API 30) or later.
- An end before `ISpectNative.start` is not matched to a launch.
- Up to one second of the last logs can be missing, because file history saves on a timer.
- A hang that the app survives is not reported.
- Exits of another process of the app are ignored.
- The exit reasons of the system were checked on an Android emulator with API 36, with a prototype of this approach. Vendor firmware and Android 11 to 15 were not tested.

## Android footprint

Measured on a prototype with the same Gradle gate: a release build without `ISPECT_ENABLED` keeps 380 bytes of dex, against 8,352 bytes without the gate.

<!-- partial:redaction_short -->

<!-- partial:install_matrix -->

<!-- partial:footer -->
