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

`ispect_native` tells the [ISpect toolkit](#the-ispect-toolkit) why the last launch of your app ended: an ANR, a native crash or a low-memory kill that no Dart code could see.

- Each new end is logged once with the key `launch-end`, as a failed step of the current session.
- `ISpectNative` is a `LaunchEndSource`, so the ISpect log viewer can show the reason and open the logs of the launch that ended.
- Ordinary exits stay quiet: a swipe from recents, a force stop, `exit()`, an update and a low-memory kill of an app in the background.

Android only for now. On other platforms and on web, `start` does nothing.

## Install

```yaml
dependencies:
  ispect: ^8.0.0-dev.13
  ispectify: ^8.0.0-dev.13
  ispect_native: ^8.0.0-dev.13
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
| [`ispect_native`](https://pub.dev/packages/ispect_native)           | Why the last launch ended: ANR, native crash, low-memory kill. Android.                         |
| [`ispectify`](https://pub.dev/packages/ispectify)                   | Pure-Dart logging core: typed log entries, filtering, tracing, observers.                       |
| [`ispectify_dio`](https://pub.dev/packages/ispectify_dio)           | Dio HTTP interceptor with automatic redaction.                                                  |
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
