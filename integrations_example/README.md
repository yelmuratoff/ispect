# ISpect integrations

Adapters to copy into an app. Each file in `lib/` holds one adapter, with its setup
in the doc comment at the top, and has a test in `test/`. This project is not
published.

| File | Sends |
|---|---|
| `lib/go_router.dart` | tab switches of a `StatefulShellRoute` to ISpect |
| `lib/auto_route.dart` | nested routes and tab switches of AutoRoute to ISpect |
| `lib/sentry.dart` | ISpect logs to Sentry as breadcrumbs |
| `lib/crashlytics.dart` | ISpect logs to Crashlytics |

```sh
flutter test --dart-define=ISPECT_ENABLED=true
```

The tests use fakes for Sentry and Crashlytics. Neither was checked against a live
project.
