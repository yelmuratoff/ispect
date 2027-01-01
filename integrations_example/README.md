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
| `lib/supabase.dart` | Supabase requests and realtime frames to ISpect |
| `lib/mqtt.dart` | MQTT messages and connection changes to ISpect |
| `lib/firebase_auth.dart` | Firebase Auth sign in, sign out and user changes to ISpect |
| `lib/firebase_messaging.dart` | push messages to ISpect |
| `lib/background.dart` | logs of background isolates to the app's ISpect |
| `lib/gitlab_report.dart` | bug reports to GitLab as issues with the session file |
| `lib/jira_report.dart` | bug reports to Jira as issues with the session file |

```sh
flutter test --dart-define=ISPECT_ENABLED=true
```

The tests use fakes for Sentry, Crashlytics, MQTT, Firebase Auth and push messages,
a local server for Supabase, and a mock HTTP client for GitLab and Jira. None was
checked against a live project or tracker, a public broker, a real push message or
a background task started by the system.
