---
name: dual-sdk-verification
description: Since 2026-11-23 `.fvmrc` pins Flutter (3.47.5) for local work, CI and ispect_tool; run fvm flutter/fvm dart, never PATH flutter (3.44.2); flutter test needs sandbox off
metadata: 
  node_type: memory
  type: project
  originSessionId: 8c032bbe-a029-4c85-a8f8-e03bce03fe7e
  modified: 2026-11-23T12:08:16.212Z
---

Since 2026-11-23 the repo root `.fvmrc` is the single source of the Flutter release (3.47.5 at the time). Every CI workflow reads it through `subosito/flutter-action` `flutter-version-file: .fvmrc`. `ispect_tool` (`PinnedFlutterRunner` in `tool/lib/src/core/flutter_sdk.dart`) runs `flutter`/`dart` from `.fvm/versions/<pin>/bin`, and the publish preflight refuses a Flutter that differs from the pin. The default `flutter` on PATH on this machine is still 3.44.2 (Dart 3.12), so run commands as `fvm flutter` / `fvm dart`, or `<repo>/.fvm/versions/3.47.5/bin/...`. Dart 3.12 and 3.13 format some files differently: e7825bdf, formatted on 3.44.2, had to be reverted in e660b7f7 before publishing.

`flutter test` needs `dangerouslyDisableSandbox` (the tester binds a local socket), and so does pub resolution against pub.dev. Inside `packages/ispect`, `flutter analyze` and `flutter test` first resolve `./example`, which fails under the sandbox proxy with `CERTIFICATE_VERIFY_FAILED`; pass `--no-pub` so the analyzer can stay sandboxed. Switching SDKs rewrites `.dart_tool`, so re-run `pub get` on the pinned SDK afterwards. Stale shaders in an ignored `build/` cause "Unsupported runtime stages format version"; `flutter clean && flutter pub get` fixes it. Diff `web_logs_viewer/pubspec.lock` after sessions where subagents ran `pub get` there, and relock it only with the pinned SDK.

**Why:** a publish run with PATH Flutter 3.44.2 half-failed on 2026-11-23 (the Flutter packages need >=3.47.0), and the formatter difference between SDKs dirtied the tree.

**How to apply:** to bump the SDK, run `fvm use <release> --skip-pub-get` and commit `.fvmrc` together with `.vscode/settings.json`; CI, the tool and the IDE all follow it. See [[project_audit_fences]] for designs that look like defects but are deliberate.
