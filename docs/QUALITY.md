# Quality Gates

Signals expected before a change is merged.

## Local checks

Run from the affected package directory:

```bash
dart analyze --fatal-infos
flutter test --dart-define=ISPECT_ENABLED=true --coverage
```

For Flutter packages:

```bash
flutter analyze --fatal-infos
flutter test --dart-define=ISPECT_ENABLED=true --coverage
```

Diagnostics are compiled out unless `ISPECT_ENABLED` is defined, so the suites
need the define to reach their assertions. Packages that ship
`test/production_safety_test.dart` assert the opposite and run without it:

```bash
# Pure Dart packages (ispectify*).
dart test --run-skipped test/production_safety_test.dart

# Flutter packages (ispect, ispect_layout, ispect_native), whose tests import flutter_test.
flutter test --run-skipped test/production_safety_test.dart
```

Generated README files must match `docs/readme/`:

```bash
dart run tool/bin/ispect_tool.dart readme --check
```

Package versions and internal dependencies must stay synchronized:

```bash
dart run tool/bin/ispect_tool.dart version check
dart run tool/bin/ispect_tool.dart deps
```

## CI signals

| Signal                                          | Required | Notes                                                                     |
| ----------------------------------------------- | -------- | ------------------------------------------------------------------------- |
| Dart package analyze and tests                  | Yes      | Covers `ispectify` and `ispectify_db`.                                    |
| Flutter package analyze and tests, pinned SDK   | Yes      | Compatibility baseline. Covers `ispect`, `ispect_layout`, `ispect_list`, `ispect_native`, and the other `ispectify_*` packages. |
| Integration adapters analyze and tests          | Yes      | Covers the unpublished `integrations_example` project.                    |
| Flutter package analyze and tests, latest stable | Advisory | Tracks future breakage without blocking unrelated work.                   |
| README generation check                         | Yes      | Catches drift in generated READMEs.                                       |
| Version and dependency sync                     | Yes      | Keeps monorepo package versions aligned.                                  |
| Production-safety API matrix                    | Yes      | Calls every package's public diagnostics entry points with `ISPECT_ENABLED` omitted. |
| Production-safety AOT check                     | Yes      | Requires exact implementation sentinels to be absent when disabled and present in an enabled control build. |

## Production safety

CI verifies both behavior and release reachability:

- The disabled API matrix calls public entry points directly in `ispectify`,
  `ispectify_db`, `ispectify_riverpod`, `ispect`, `ispect_layout`,
  `ispect_native`, `ispectify_bloc`, `ispectify_dio`, `ispectify_grpc`, `ispectify_http`,
  `ispectify_io`, and `ispectify_ws` without defining `ISPECT_ENABLED`.
- The release job builds the same arm64 probe twice: once with the flag omitted
  and once with it enabled as a positive control. The probe calls the UI, layout,
  database, Dio, HTTP, WebSocket, BLoC, and Riverpod APIs without an outer flag
  branch. It also starts `ISpectNative`.
- The Android code that reads exit reasons and the code that captures native
  requests must be missing from `classes*.dex` of the disabled APK and present in
  the enabled one.
- The `ios-build` job builds the enabled probe for iOS without signing.
- Exact implementation sentinels must be absent from disabled extracted AOT and
  present in the enabled control: `ISpect Log Screen`,
  `ISpectScopeNotFoundError`, `[ISpect] Console logging failed safely.`,
  `Select a widget first, then press Compare.`, `statementDigest`,
  `_ispect_started_at`, `ispect_sw`,
  `ISpect WebSocket frame capture failed safely.`, `bloc_event_ids`,
  `provider-name`, `launches.json`, and `ispect_native/requests`.

Raw occurrences of the package name are reported only as diagnostic context;
they are not used as a security threshold because compiler and dependency
metadata can change independently of reachable diagnostics implementations.

## Coverage policy

Coverage is reported to Codecov per package flag. It does not gate merges: the project and patch statuses in `codecov.yml` are informational, and it defines no `ispectify_riverpod` flag yet.

Gates are planned to land package by package, starting with the business-critical core packages:

- `ispectify`
- `ispectify_dio`
- `ispectify_http`
- `ispectify_io`
- `ispectify_grpc`
- `ispectify_db`
- `ispectify_ws`
- `ispectify_bloc`
- `ispectify_riverpod`

A repository-wide threshold will not land until generated code, examples, and UI-heavy packages are either excluded or measured separately.
