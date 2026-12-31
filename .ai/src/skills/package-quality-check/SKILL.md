---
name: package-quality-check
description: Use this skill when asked to test, verify, validate, run checks, fix analyzer failures, or confirm CI readiness for an ISpect package, including vague requests like "check this package", "проверь тесты", "why CI fails", or "make it green". It chooses the correct Dart vs Flutter commands and adds README/version checks only when relevant.
---

# Package Quality Check

Run the correct package-scoped analyzer, tests, and repo consistency checks for ISpect.

## Steps

1. Identify the affected target from changed files or the user's package name.
2. Use pure Dart commands for `packages/ispectify`, `packages/ispectify_db`, `packages/ispectify_dio`, `packages/ispectify_http`, `packages/ispectify_io`, `packages/ispectify_ws`, `packages/ispectify_bloc`, `packages/ispectify_riverpod`, and `packages/ispectify_grpc`:
   - `cd packages/<package> && dart pub get` (`dart pub get --no-example` for `ispectify_db`)
   - `cd packages/<package> && dart analyze --fatal-infos`
   - `cd packages/<package> && flutter test --dart-define=ISPECT_ENABLED=true --coverage` (add `--no-pub` for `ispectify_db`)
   - `cd packages/<package> && dart test --run-skipped test/production_safety_test.dart`
3. Use Flutter commands for `packages/ispect`, `packages/ispect_layout`, `packages/ispect_list` and `packages/ispect_native` (`ispect_list` has no `production_safety_test.dart`):
   - `cd packages/<package> && flutter pub get`
   - `cd packages/<package> && flutter analyze --fatal-infos`
   - `cd packages/<package> && flutter test --dart-define=ISPECT_ENABLED=true --coverage`
   - `cd packages/<package> && flutter test --run-skipped test/production_safety_test.dart`
4. Use Flutter web demo commands for `web_logs_viewer`:
   - `cd web_logs_viewer && flutter pub get`
   - `cd web_logs_viewer && flutter analyze`
   - `cd web_logs_viewer && flutter test --dart-define=ISPECT_ENABLED=true`
   For `integrations_example`: `flutter pub get`, `flutter analyze --fatal-infos` and `flutter test --dart-define=ISPECT_ENABLED=true`.
5. If docs, changelogs, `version.config`, or package pubspecs changed, also run:
   - `dart run tool/bin/ispect_tool.dart version check`
   - `dart run tool/bin/ispect_tool.dart deps`
   - `dart run tool/bin/ispect_tool.dart readme --check`
6. If failures occur, fix the first root-cause failure before rerunning the smallest relevant command.
7. Summarize the exact commands run and any remaining failures.

## Gotchas

- The repo root is not a Melos workspace; root-level `dart test` does not validate all packages.
- `ispectify_dio`, `ispectify_http`, `ispectify_io`, `ispectify_ws`, `ispectify_bloc`, `ispectify_riverpod`, and `ispectify_grpc` run in the Flutter-package CI job (`test-flutter` in `.github/workflows/test.yml`) even though their code is non-UI; only `ispectify` and `ispectify_db` run in `test-dart`.
- Coverage directories are generated output; do not commit them.
- The required Flutter CI signal is the release `.fvmrc` pins; latest stable is advisory.
