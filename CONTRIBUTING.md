# Contributing to ISpect

Thanks for the interest. This is the short version of how the monorepo is laid out and what each PR needs.

## Prerequisites

- [FVM](https://fvm.app), which installs the Flutter SDK that `.fvmrc` pins. The pinned SDK brings its own Dart. Without FVM, put that exact Flutter release first on PATH.

## Monorepo structure

```
packages/
  ispectify/          # Core logging engine.
  ispectify_dio/      # Dio HTTP interceptor.
  ispectify_http/     # http package interceptor.
  ispectify_ws/       # WebSocket traffic capture.
  ispectify_db/       # Database operation tracing.
  ispectify_bloc/     # BLoC event and state observer.
  ispectify_riverpod/ # Riverpod provider lifecycle observer.
  ispect/             # Flutter UI: inspector panel, log viewer, widgets.
  ispect_layout/      # Visual layout inspector and color picker.
  ispect_list/        # Lists and slivers for long content.
  ispect_devtools/    # Flutter DevTools tab, built from ispect_devtools_extension/.
```

`ispect`, `ispect_layout`, `ispect_list` and `ispect_devtools` need Flutter. Every `ispectify*` package is pure Dart.

Dependencies: every `ispectify_*` package depends on `ispectify`. `ispect` depends on `ispectify`, `ispect_layout`, `ispect_list`, and `draggable_panel`, not on the `ispectify_*` adapters; apps add those alongside it. `ispect_layout` and `ispect_list` have no internal dependencies.

## Local setup

```bash
git clone https://github.com/yelmuratoff/ispect.git
cd ispect

# Install the Flutter SDK pinned in .fvmrc and link it under .fvm/.
fvm install

# Resolve the tool dependencies; the hook and every ispect_tool command need them.
(cd tool && dart pub get)

# Install the pre-commit hook.
cp tool/hooks/pre-commit .git/hooks/pre-commit && chmod +x .git/hooks/pre-commit

# Validate version and dependency consistency.
dart run tool/bin/ispect_tool.dart check
```

`ispect_tool` runs `flutter` and `dart` from the pinned SDK by itself. For the commands you type, use `fvm flutter` and `fvm dart`, so formatting and analysis match CI. VS Code picks the SDK up from the committed `.vscode/settings.json`. To move to another Flutter release, run `fvm use <release>` and commit `.fvmrc` together with the settings file.

## Running tests and lint

Diagnostics are compiled out unless `ISPECT_ENABLED` is defined, so every suite
needs the define to reach its assertions - including the pure Dart packages:

```bash
# Pure Dart packages.
cd packages/ispectify && flutter test --dart-define=ISPECT_ENABLED=true && dart analyze --fatal-infos

# Flutter packages.
cd packages/ispect && flutter test --dart-define=ISPECT_ENABLED=true && flutter analyze --fatal-infos
```

Packages that ship `test/production_safety_test.dart` assert the opposite and
run without the define:

```bash
# Pure Dart packages.
cd packages/ispectify && dart test --run-skipped test/production_safety_test.dart

# Flutter packages (ispect, ispect_layout), whose tests import flutter_test.
cd packages/ispect && flutter test --run-skipped test/production_safety_test.dart
```

## Documentation

READMEs are generated. Edit `docs/readme/<package>.md` or a shared fragment in
`docs/readme/_partials/`, then regenerate:

```bash
dart run tool/bin/ispect_tool.dart readme
```

CI fails when a README does not match its source. The logo, colors and wording
are described in [docs/BRAND.md](docs/BRAND.md).

## Version management

`version.config` is the single source of truth. Never edit package `pubspec.yaml` versions by hand.

```bash
# Bump the version and regenerate changelogs, READMEs, and llms.txt.
dart run tool/bin/ispect_tool.dart release-prep --bump patch|minor|major

# Validate versions, internal constraints, and generated docs.
dart run tool/bin/ispect_tool.dart check
```

Cutting a stable release from a prerelease needs an explicit `version bump`; see
[Cutting a stable release from a prerelease](docs/VERSION_MANAGEMENT.md#cutting-a-stable-release-from-a-prerelease).
See [docs/VERSION_MANAGEMENT.md](docs/VERSION_MANAGEMENT.md) for the full reference.

## Automation scripts

Build and release tooling is the Dart CLI in `tool/`. See [tool/README.md](tool/README.md) for the command table; run `cd tool && dart pub get` once after a fresh clone. `bash/` keeps the two benchmark scripts and `render_brand.sh`, which renders the icons.

## Pull request requirements

1. Tests pass: `flutter test --dart-define=ISPECT_ENABLED=true` for affected packages, plus the disabled-build check where `test/production_safety_test.dart` exists.
2. Analyzer clean: `dart analyze --fatal-infos` or `flutter analyze --fatal-infos` with zero issues.
3. Versions in sync. Do not edit `pubspec.yaml` versions by hand.
4. Changelog entry in the root `CHANGELOG.md` for user-facing changes.
5. `dependency_overrides` in pubspec files are intentional for monorepo development. Leave them in.

## Code style

- Strict analyzer mode (`strict-casts`, `strict-inference`, `strict-raw-types`).
- Follow [Effective Dart](https://dart.dev/effective-dart) naming and structure.
- No `print` or `debugPrint`. Use `ISpect.logger` for package logging.
