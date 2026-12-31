# Compatibility

The compatibility policy for the ISpect monorepo.

## SDK policy

Current package constraints:

- Dart: `>=3.6.0 <4.0.0`; `ispectify_grpc` declares Dart `3.8.0+`, which `grpc` 5 needs; `ispect_native` declares Dart `3.8.0+` and Flutter `3.47.0+`; `ispect` and `ispect_layout` declare Dart `3.8.0+`, and in practice need Dart `3.13.0+`, which `material_ui` 1.11 requires and Flutter 3.47 ships with; `ispect_list` declares Dart `3.10.0+`.
- Flutter: `ispect` and `ispect_layout` require Flutter `3.47.0+`, the first release with the standalone `material_ui` package they build on. The host app's `MaterialApp` and Material/Cupertino localization delegates must come from `material_ui` and `cupertino_ui` as well. `ispect_list` requires Flutter `3.47.0+` but has no Material dependency.

CI runs against the Flutter SDK that `.fvmrc` pins as the required signal, and against the latest stable Flutter channel as an advisory signal. The pinned SDK is the compatibility baseline for the current development line.

## Package matrix

| Package          | Runtime                                      | Notes                                                                       |
| ---------------- | -------------------------------------------- | --------------------------------------------------------------------------- |
| `ispect`         | Flutter                                      | UI overlay, log viewer, navigator observer, exports, layout integration.    |
| `ispect_layout`  | Flutter                                      | Visual layout inspector and color picker.                                   |
| `ispect_list`    | Flutter                                      | List and sliver widgets for long content. Not gated by `ISPECT_ENABLED`.    |
| `ispect_devtools` | Flutter DevTools                            | DevTools tab for debug and profile builds. A dev dependency with no Dart API. |
| `ispect_native`  | Flutter on Android and iOS                   | Why the last launch ended, and OkHttp and `URLSession` requests. Launch ends need Android 11, or iOS 15 on a device. Requests are not tested below Android 16 or iOS 27.2. A no-op on other platforms. |
| `ispectify`      | Dart                                         | Logging, tracing, filters, observers, redaction, history, export.           |
| `ispectify_dio`  | Dart / Flutter apps using Dio                | Dio interceptor with redaction.                                             |
| `ispectify_http` | Dart / Flutter apps using `http_interceptor` | HTTP interceptor with redaction.                                            |
| `ispectify_io`   | Dart / Flutter outside the web               | `dart:io` `HttpClient` capture with redaction.                              |
| `ispectify_ws`   | Dart / Flutter, any WebSocket client         | Provider-agnostic WebSocket diagnostics with redaction.                     |
| `ispectify_grpc` | Dart / Flutter apps using `grpc` 5           | gRPC client interceptor with redaction. Needs `protobuf` 6. Web is not tested. |
| `ispectify_db`   | Dart                                         | Passive DB operation tracing through explicit wrappers and extensions.      |
| `ispectify_bloc` | Dart / Flutter apps using `bloc`             | BLoC and Cubit observer.                                                    |
| `ispectify_riverpod` | Dart / Flutter apps using `riverpod`     | Riverpod `ProviderObserver` for add, update, dispose, and failure events.   |

## Release channels

`8.x` is the stable line. It builds on `material_ui` and needs Flutter 3.47.
`7.x` and older lines get no more fixes; `7.2.0` is the last stable one for apps
that stay on the framework Material library. Upgrade notes live in `CHANGELOG.md`
and `docs/DEPRECATIONS.md`.

## Compatibility changes

Breaking changes are documented in `CHANGELOG.md`. When migration is needed, they also land in `docs/DEPRECATIONS.md`.
