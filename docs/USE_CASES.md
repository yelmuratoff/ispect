# Use Cases

ISpect runs inside internal builds where attaching a debugger is inconvenient or impossible: dev machines, QA devices, staging, dogfood and design-review builds. It is not for public production releases.

## QA reproduction

A tester reproduces a bug in a QA build with `ISPECT_ENABLED=true`, opens the in-app panel, filters the logs around the failing flow, and exports a diagnostic session. Network, BLoC, Riverpod, navigation, and database entries appear together in one viewer instead of having to be reconstructed from separate console logs.

## Sending a bug report

With `ISpectOptions(recordUserActions: true)` and an `onShare` callback, a tester picks "Report a bug" in the panel, writes what went wrong and sends the file. A developer pastes or loads it in the log viewer, or opens it in the web viewer, and sees the description, then the steps: screens, taps, failed requests and errors in order. Tap steps carry no labels or typed text. Error steps can show the first line of a log message, and request steps show the URL path, both after redaction. ISpect 7.2.0 imports the file but does not show the report.

For a visual bug, the tester also taps "Add screenshot", marks the problem and hides anything that should not be sent. With `recordScreen: true`, the report carries a short replay, and the developer plays it next to the steps. Text and images are masked in both.

## Checking bad network states

A tester opens "Tools" from the panel and switches on "Offline" or "Slow network", or picks "Mock this request" on a captured call to replay an error response. ISpect marks every result it caused, and "Reset all" removes the rules. Rules end with the launch unless the tester pins one, and reach only clients that have the ISpect rules adapter.

To see a reported bug again, a developer opens the session file in their own build and taps "Repeat server responses". The app then gets the responses that the tester got. Values that were masked in the file have to be filled in by hand.

## Trying the app in another state

With controls, display overrides, storages and `onOpenLink` registered in `ISpectOptions`, a tester switches a feature flag, raises the text size, edits a stored value or opens a deep link without a developer. ISpect lists what it changed, "Reset all" puts it back, and the bug report names the active changes.

## Finding the request that delayed a screen

A developer switches the log viewer to the timeline to see requests on one time axis. "Frequent calls" lists a method and path called at least 5 times within 3 seconds, with the screen it came from when `ISpectNavigatorObserver` recorded it.

## Finding out why the app closed

A tester says the app closed or froze. With `ispect_native` started and `ISpectOptions(launchEnds: native)`, the next launch shows "Last launch" on the Sessions screen with the reason, such as "Crashed in native code" or "Stopped responding (ANR)", and one tap opens the logs of that launch. There is no stack trace: use a crash reporter for that.

## Seeing what native code sends

A part of the app, or an SDK client that the app builds itself, calls the server from Kotlin or Swift. With `ispect_native` started and its hook on that OkHttp client or `URLSession`, those requests appear in the same network log and timeline as the Dart requests, after the same redaction. Requests before `ISpectNative.start` are missing, except that on iOS a request that is still running then can appear when it ends, without its response body. Network rules do not reach native requests.

## Reading what native code logs

A tester reproduces a problem in a payment SDK or another native part of the app. With `ispect_native` started and `ISpectOptions(nativeLogs: native)`, they turn on "Native logs" in Tools, and what native code writes to its log appears in the log viewer, redacted, with no cable and no IDE. Android shows the lines the system still holds for the app's process and then new ones, and the system can drop lines in a burst. iOS shows `NSLog`, `print` and stderr from that moment on, and "Read system log" adds `Logger` and `os_log`.

## Staging verification

A team validates a staging release with metadata-only network capture, redaction on, and project-specific keys configured. Body capture stays off until a payload-level issue needs investigation.

## Internal handoff

A tester, designer, QA engineer, or developer exports a diagnostic session from an internal build and shares it through the team's approved channel. Supported export paths apply the shared redaction pipeline before writing data out.

## Local development

ISpect runs alongside Flutter DevTools. DevTools handles profiling, memory, CPU, and debugger workflows. ISpect adds an in-app view of logs, requests, state transitions, navigation, and exported sessions.

## Not for

- Replacing production crash reporting or release-health systems.
- Capturing every payload by default.
- Bypassing an organization's policy for diagnostic files.
- Enabling diagnostics in public production release builds.
