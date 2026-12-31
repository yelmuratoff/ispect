---
description: Run the correct analyzer and tests for one ISpect package
argument-hint: "<package-name>"
---

Package: `$ARGUMENTS`

Determine whether `$ARGUMENTS` is a pure Dart package or Flutter package:

- Pure Dart: `ispectify`, `ispectify_db`, `ispectify_dio`, `ispectify_http`, `ispectify_io`, `ispectify_ws`, `ispectify_bloc`, `ispectify_riverpod`, `ispectify_grpc`
- Flutter: `ispect`, `ispect_layout`, `ispect_list`, `ispect_native`

Run the matching commands:

- Pure Dart:
  - `cd packages/$ARGUMENTS && dart pub get` (`dart pub get --no-example` for `ispectify_db`)
  - `cd packages/$ARGUMENTS && dart analyze --fatal-infos`
  - `cd packages/$ARGUMENTS && flutter test --dart-define=ISPECT_ENABLED=true --coverage` (add `--no-pub` for `ispectify_db`)
- Flutter:
  - `cd packages/$ARGUMENTS && flutter pub get`
  - `cd packages/$ARGUMENTS && flutter analyze --fatal-infos`
  - `cd packages/$ARGUMENTS && flutter test --dart-define=ISPECT_ENABLED=true --coverage`

Also run `test/production_safety_test.dart` without the define (`ispect_list` has none):

- Pure Dart: `cd packages/$ARGUMENTS && dart test --run-skipped test/production_safety_test.dart`
- Flutter: `cd packages/$ARGUMENTS && flutter test --run-skipped test/production_safety_test.dart`

If `$ARGUMENTS` is `web_logs_viewer`, run:

- `cd web_logs_viewer && flutter pub get`
- `cd web_logs_viewer && flutter analyze`
- `cd web_logs_viewer && flutter test --dart-define=ISPECT_ENABLED=true`

If `$ARGUMENTS` is `integrations_example`, run:

- `cd integrations_example && flutter pub get`
- `cd integrations_example && flutter analyze --fatal-infos`
- `cd integrations_example && flutter test --dart-define=ISPECT_ENABLED=true`

Summarize pass/fail output and point to the first actionable failure.
