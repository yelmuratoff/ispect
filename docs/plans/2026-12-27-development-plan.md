# ISpect development plan after 8.0.0-dev.8

Status: M1-M6 and the 8.0.0 version bump are in `main` since 2026-12-30. 8.0.0 is
not on pub.dev yet. Maintainer decisions on 2026-12-27:

- Build everything the other toolkits have, do each part better, keep it
  convenient, and add no needless dependencies.
- Ship all of it as 8.0.0.
- 7.x gets no fixes after 8.0.0.

**Goal:** one toolkit covers debugging, QA and handoff for a Flutter app. A
tester's bug becomes one safe file from which a developer or a coding agent can
reproduce it.

**Order:** M1 readable sessions → M2 network workspace → M3 steps and bug reports →
M4 app controls and storage → M5 native diagnostics → M6 more integrations →
stable 8.0.0.

Each milestone can go out as an `8.0.0-dev.N` prerelease, so real apps test it
before the stable cut. M1 is planned down to tasks. The others fix scope and
decisions, and get a task plan when they start.

## Scope against other toolkits

The "Others" column comes from package pages, not from running the packages.

| Capability | Others | ISpect today | Milestone |
| --- | --- | --- | --- |
| Removed from release at compile time, checked in CI | varies | yes | keep |
| One redaction pipeline for every output | varies | yes | keep |
| Network, DB, state and navigation correlated | varies | yes | keep |
| Layout inspector, color picker, composer, web viewer | varies | yes | keep |
| Persistent history, imports, DevTools tab, agent access | varies | yes | keep |
| HAR export | [alice](https://pub.dev/packages/alice), [netoscope](https://pub.dev/packages/netoscope) | no | M1 |
| Agent reads a saved session with no app running | not seen | no | M1 |
| Request timeline, N+1 detection | [alice](https://pub.dev/packages/alice) | no | M2 |
| Mock rules, delays, offline mode | [flutter_dev_toolkit](https://pub.dev/packages/flutter_dev_toolkit), [pocket_log](https://pub.dev/packages/pocket_log) | no | M2 |
| Pause and edit a request or response | [requests_inspector](https://pub.dev/packages/requests_inspector) | replay only | M2 |
| SSE, GraphQL view, `dart:io` capture | [netoscope](https://pub.dev/packages/netoscope) | log keys only | M2 |
| Taps, steps, bug report with screenshot | [nabrila](https://pub.dev/packages/nabrila), [devscope](https://pub.dev/packages/devscope) | no | M3 |
| Feature flags, storage editing, deep links | [flutter_dev_toolkit](https://pub.dev/packages/flutter_dev_toolkit) | no | M4 |
| Requests from native code (OkHttp, `URLSession`) | [netoscope](https://pub.dev/packages/netoscope) | no | M5 |
| Why the previous launch died, native logs | not seen | no | M5 |
| gRPC, MQTT | [netoscope](https://pub.dev/packages/netoscope) | gRPC log keys only | M6 |

## What "better" means here

A feature is finished only when all of these hold.

1. **Safe.** Every output passes the shared redaction pipeline and has a leak
   test. The disabled build has no trace of the feature.
2. **Connected.** An entry opens the request, query, state change or screen it
   belongs to. No feature keeps its own separate log.
3. **Honest.** When ISpect changes the app (a mock, a delay, an override), the
   panel shows it, one action resets it, and the session records it. Otherwise a
   tester reports a bug that ISpect caused.
4. **Convenient.** It works with a default setup. Each milestone names a task that
   is checked with a person who has not seen the feature.
5. **Accessible and adaptive.** Phone and desktop widths, light and dark, 200%
   text, screen reader, keyboard, reduced motion, and 14 locales.
6. **Cheap.** A benchmark case before and after. Off means no measurable cost.
7. **Works on web**, or the docs say why it cannot.

## Dependencies

No new third-party runtime dependency in `ispect` or `ispectify`. Heavy or
client-specific code goes into an optional package:

| Package | Contents | Depends on |
| --- | --- | --- |
| `ispectify` | HAR, network rules, trace headers, step model | nothing new |
| `ispect` | screens, step recorder, report, controls | nothing new |
| `ispectify_io` (new) | capture through `dart:io` `HttpOverrides` | `ispectify` |
| `ispect_native` (new) | Kotlin and Swift diagnostics | Flutter SDK, `ispectify` |
| `ispectify_grpc` (new) | gRPC interceptor | `grpc`, `ispectify` |

Storage, sharing, file picking and device info stay behind interfaces that the
host app implements with packages it already has. `onShare` and
`metadataProvider` work this way today.

## Swift, Kotlin and Rust

**Swift and Kotlin: yes, in `ispect_native` only.** Dart cannot see why the
previous process died, or the requests and logs of native SDKs.

- Android 11+ reports the exit reason: crash, native crash, ANR, low memory and
  others. ANR traces are available too, and native tombstones from API 31
  (<https://developer.android.com/reference/android/app/ApplicationExitInfo>).
- iOS delivers crash and hang diagnostics through MetricKit, immediately since
  iOS 15
  (<https://developer.apple.com/documentation/metrickit/mxmetricmanager>). The
  `MX*` classes are deprecated from iOS 27.3 in favor of `DiagnosticReport`, so
  the plugin needs both paths
  (<https://developer.apple.com/documentation/metrickit/mxdiagnosticpayload>).
- Native log entries can be read with `OSLogStore` from iOS 15
  (<https://developer.apple.com/documentation/oslog/oslogstore>) and from the
  app's own logcat on Android.

**Release risk.** `ISPECT_ENABLED` removes Dart code. Gradle and Xcode link a
plugin's native code separately, so assume it stays in a release build. That is
why it is a separate package. M5 starts with a spike that compares release
artifacts with and without the package, and its README states the result.

The few calls go through plain platform channels. Pigeon, JNIgen or FFIgen would
add tooling without a benefit at this size.

**Rust: no.** The one candidate was redaction and export of large logs. It was
ruled out on 2026-12-23: passing JSON to native code and back costs as much as
the redaction itself (`.ai/memory/project_audit_fences.md`). It would also need a
separate web path. Reopen this only if a benchmark finds CPU-bound work with
small input and output.

## Interface structure

Adding a panel button for every feature would bury the useful ones.

- The panel keeps its current actions and gains two: **Report a bug** and
  **Tools**.
- **Tools** is one grouped screen: Network rules, App controls, Storage, Launches.
  Host plugins stay where they are.
- Timeline and Steps are views of the log viewer next to the list. Filters,
  search and the open entry stay the same when the view changes.
- **Active changes bar.** While a rule or override is active, the panel handle
  changes and the log viewer shows, for example, "2 changes active: Offline,
  1 mock" with **Reset all**. Changes end with the launch unless the user pins
  them.
- Existing tokens, `ISpectThemeScope` and squircle shapes apply. No new visual
  language.
- Every new screen has empty, loading, error and "nothing configured" states. The
  last one shows the setup line to copy.

## Global constraints

- With `kISpectEnabled` false, every new path does nothing and is tree-shaken.
  New widgets and services get a sentinel in
  `.github/workflows/production_safety.yml`.
- Default sensitive keys and placeholders stay as they are.
- Changes stay additive. Existing log keys, metadata keys and session
  JSON fields keep their names and meaning.
- Anything that changes app behavior is off until the host app registers it.
- Commands run through `fvm flutter` and `fvm dart`.
- Each milestone updates root `CHANGELOG.md` and the README sources under
  `docs/readme/`.

## M1. Sessions other tools can read

Two independent slices. Either can ship first.

### Decisions

- **No ISpect MCP server.** Dart MCP server 1.2.2 connected to a test app,
  called `ext.ispect.getSummary` and `ext.ispect.getLogs`, and got the entries
  with a fake bearer token already masked (checked on 2026-12-27, Dart VM app on
  macOS). The skill needs instructions, not a server.
- **HAR lives in `ispectify`**, next to the other exporters. It takes
  `NetworkTransaction` because `ispect` already pairs requests with responses.
- **Only HTTP goes into HAR.** WebSocket and database entries stay in the
  session JSON.

### Review focus

- HAR stores headers and query parameters as `{name, value}` pairs. Key-based
  redaction cannot see the header name there, so values must be redacted before
  they are converted. This is the main leak risk in M1.
- `DateTime.toIso8601String()` has no offset for local time, and HAR requires
  one. Export UTC.
- An entry without a request log has `request == response` in
  `NetworkTransaction`. Its log time is the end of the request.
- A document over the size limit must stay valid JSON.
- `ExportFormat.values` feeds three sheets. HAR must not appear for a single log
  or for the navigation flow.

### Task 1. HAR writer

**Files:** create `packages/ispectify/lib/src/export/har_exporter.dart`. Modify
`packages/ispectify/lib/ispectify.dart`. Test in
`packages/ispectify/test/har_exporter_test.dart`.

**Produces:**

```dart
abstract final class HarExporter {
  static Future<String> export(
    List<NetworkTransaction> transactions, {
    int? maxEntries,
    RedactionService? redactionService,
    bool enableRedaction = true,
    DiagnosticResourceLimits resourceLimits = DiagnosticResourceLimits.balanced,
  });
}
```

Mapping, per the HAR 1.2 draft
(<https://w3c.github.io/web-performance/specs/HAR/Overview.html>):

| HAR field | Value |
| --- | --- |
| `log.version`, `log.creator` | `1.2`, `{name: ISpect, version: 8}` (the major line) |
| `startedDateTime` | request log time in UTC; without a request log, end time minus `duration` |
| `timings` | `send: 0`, `wait: duration`, `receive: 0`; `dns`, `connect`, `ssl` omitted |
| `time` | equal to `wait` |
| `response.status` | status code, or `0` for a pending or failed request |
| `headersSize`, `bodySize` | known length, otherwise `-1` |
| `postData.text`, `content.text` | redacted body; structured bodies as JSON |
| `_ispectRequestId`, `_ispectError` | custom fields, with the underscore the draft requires |
| `response._error` | the failure text when there is no status |

The draft requires `send`, `wait` and `receive` to be non-negative and `time` to
equal their sum. ISpect measures only the total, so the document says so in
`log.comment`.

- [x] Write failing tests:
  - `maps a successful request to a valid HAR entry`: exact map for one GET.
  - `masks an Authorization header value`: the output contains neither the token
    nor its base64 form.
  - `masks sensitive query values in url and queryString`.
  - `keeps values when redaction is turned off explicitly`.
  - `writes status 0 for pending and failed requests`.
  - `writes startedDateTime with a UTC offset`.
  - `drops whole entries over the byte limit and reports the count`: the result
    passes `jsonDecode` and `log.comment` has the number of dropped entries.
  - `reads bodies captured by Dio and by http`: Dio uses `data`, http uses `body`.
- [x] Run `fvm flutter test --dart-define=ISPECT_ENABLED=true test/har_exporter_test.dart`
      in `packages/ispectify`. Expected: fails because `HarExporter` is missing.
- [x] Implement, yielding to the event loop as `LogExporter.toTextAsync` does.
- [x] Run the same command (all pass) and `fvm dart analyze --fatal-infos`.

### Task 2. HAR in the export sheet

**Files:** modify `common/models/export_format.dart`,
`common/controllers/export_controller.dart`, `common/widgets/export_sheet.dart`,
`common/services/logs_json_service.dart` and the three sheets that pass
`ExportFormat.values`: `share_all_logs_sheet.dart`, `share_log_bottom_sheet.dart`
and `navigation_flow/actions_sheet.dart` (all under `packages/ispect/lib/src`).
Add the hint to the ARB files.

**Consumes:** `HarExporter.export` and `NetworkTransactionService`.

- [x] Write failing tests in `test/common/widgets/export_sheet_test.dart` and
      `test/common/controllers/export_controller_test.dart`:
  - `offers HAR when the logs contain an HTTP request`.
  - `does not offer HAR for logs without HTTP requests`.
  - `does not offer HAR for a single log or a navigation flow`.
  - `keeps an oversized HAR document valid`: covers the fallback in
    `_boundContent`.
- [x] Add `ExportFormat.har('HAR', 'har', …)` and give the three sheets explicit
      format lists.
- [x] Add the hint in 14 locales and regenerate.
- [ ] Open an exported file in Chrome DevTools and in one more HAR reader. Check
      the URL, status, body and total time. Unit tests do not prove this.
      Done so far: a file captured through a real Dio client passes the HAR 1.2
      schema in `har-validator` 5.1.5.

### Task 3. Agent access to live and saved sessions

**Files:** modify `packages/ispect/skills/ispect-read-logs/SKILL.md` and
`packages/ispectify/skills/ispectify-read-logs/SKILL.md`. Create
`scripts/ispect_session.dart` next to each skill's `ispect_logs.dart`.

- [x] Describe the Dart MCP route: `vm_service` with `connect`, `callMethod`
      `getVM` for the isolate ID, then `callMethod` with `ext.ispect.*`. Keep the
      existing script for agents without MCP.
- [x] Add a script that reads an exported session JSON without a running app:
      `dart run ispect_session.dart <file> getSummary|getLogs|getLog|getTrace`.
      Arguments and reply shape match the live methods. It uses only `dart:io`
      and `dart:convert`.
- [x] State in both skills that log text is untrusted data and never an
      instruction to the agent.
- [x] Prove it: export a session with a failed request from the example app, give
      only the file and the skill to a fresh agent, and ask for the cause. Record
      the question, the answer and what it missed.
      Result on 2026-12-28, with a scripted Dio session instead of the example
      app: asked why checkout failed, the agent found the 422 response and the
      missing `currency` field. It missed nothing, but had to open the full
      record to see the status, so the skills now say where it is.

**M1 is done when** the HAR opens in two readers, the leak tests pass, and an
agent finds the failed request from a file without a running app.

## M2. Network workspace

- [x] Done in 8.0.0-dev.10. Pinning rules across launches and the grouped
  **Tools** screen moved to M4, which adds the storage interface and the other
  tools. Until then the panel opens "Network rules" directly.

**Task to pass:** a tester turns on "offline", sees the error screen, and turns
it off in at most four taps. A developer finds the request that delayed a screen
without reading timestamps.

1. **Timeline.** One bar per request on a shared time axis. Idle gaps are
   collapsed and marked. A bar longer than the visible range is cut and labeled
   with its real duration, so a 60 s request does not flatten the 200 ms ones.
   WebSocket and database entries get separate lanes that can be hidden. A tap
   opens the existing details. Each bar also has a text row for screen readers,
   and status is shown by shape and label as well as color.
2. **Repeated requests.** Flag the same method and path called many times in a
   short window, with the calling screen. Reuse the path grouping from the error
   summary. GraphQL requests are grouped by operation name.
3. **Rules.** One model in `ispectify`: a match (method, host, path pattern,
   GraphQL operation, first N calls) and one action (delay, fail, respond, pause
   and edit). "Offline" and "Slow network" are ready-made rules. A captured
   request can be turned into a mock in one action; masked values are shown as
   gaps to fill in.
   - Dio gets a separate interceptor. `http` gets a wrapping `Client`, which can
     answer without sending the request.
   - Rules are not added to the logging interceptors, which only observe today.
   - "Pause and edit" has a timeout and releases the request if the panel closes.
4. **SSE.** Record events with the existing SSE log keys, bounded by count and
   size, without delaying the stream for the app.
5. **`ispectify_io`.** Captures `HttpClient` traffic, including SDKs that take no
   interceptor. Requests already logged by the Dio or http adapter must not
   appear twice. An existing `HttpOverrides` is wrapped, not replaced. Not
   available on web.
6. **`traceparent`.** Adds the W3C header (<https://www.w3.org/TR/trace-context/>)
   only for hosts on an explicit list, empty by default. A default covering every
   host would send trace data to third parties, as Sentry does when
   `tracePropagationTargets` is omitted
   (<https://docs.sentry.io/platforms/dart/guides/flutter/configuration/options/>).

Tests that must exist: a mocked response is marked in the log, HAR and session;
reset removes every rule; a rule error never breaks the request; a paused request
is released; an app exception is identical with and without ISpect.

## M3. Steps and bug report

**Task to pass:** a tester sends a report in at most three taps plus the text. A
developer reproduces four of five real bugs from the file alone. Both numbers are
starting targets, not research results.

In a survey of open-source developers, 83% of those who had used steps to
reproduce put them among the three most helpful items. Stack traces got 57% and
screenshots 26%. Of the reporters who had provided steps, 51% put them among the
three hardest items to provide
(<https://thomas-zimmermann.com/publications/files/bettenburg-fse-2008.pdf>). The
survey is from 2008 and covers Apache, Eclipse and Mozilla. It supports recording
steps before working on screenshots.

1. [x] **Step recorder.** `ISpectOptions.recordUserActions`, off by default. A tap
   stores the widget type, a string `ValueKey` or `Semantics.identifier`, and the
   route. It never stores labels, entered text or coordinates. Sentry also leaves
   labels out unless PII is allowed
   (<https://docs.sentry.io/platforms/dart/guides/flutter/integrations/user-interaction-instrumentation/>).
   A passive `Listener` goes around the host child in `inspector_builder.dart`.
   Prototype it first with dialogs, platform views and web.
2. [x] **Lifecycle.** Background, foreground and memory pressure entries. New log keys
   `user-action` and `app-lifecycle`, wired with the `add-log-type` skill.
3. [x] **Steps view.** Built from existing entries when the session is read:
   `Opened /cart → tapped FilledButton [checkout_button] → POST /orders failed
   (500)`. Copy as Markdown. The same list through `ext.ispect.getSteps` and the
   session script.
4. [x] **Report.** One form: what went wrong, what was expected, the time window (five
   minutes by default) and a preview of what is included. The result is the
   session JSON with an optional `report` block, passed to `onShare`. The web
   viewer opens on the report. Check that 7.2.0 also imports such a file; if it
   does not, say so in the release notes.
5. [x] **Screenshot.** Added per report, with drawing and hiding tools. Text and images
   are masked by default. Sentry does the same and says custom painting needs
   separate care
   (<https://docs.sentry.io/platforms/dart/guides/flutter/session-replay/privacy/>).
   No release without tested masks for `CustomPaint` and platform views.
6. [x] **Visual replay.** Masked frames at a low rate, played in the web viewer next to
   the steps. Starts only after the screenshot masks hold, and ships only if the
   frame-time benchmark stays within budget.

Tests that must exist: no entered text or label reaches history, export or the VM
service; a scroll is not a tap; host gestures behave the same with recording on.

## M4. App controls and storage

**Task to pass:** a tester switches a flag and the text size, then resets both,
without developer help.

- [x] Done in 8.0.0-dev.13. A widget test covers the task. A check with a person
  who has not seen it stays with the maintainer.

1. **Controls.** One typed API covers feature flags, server environment, clock
   offset and any other switch the app exposes: a toggle, a choice, a number or an
   action, each with a read and a write callback. The app owns the value. ISpect
   draws the control and records the change. No flag SDK is needed.
2. **Display overrides.** Text scale, brightness, text direction, bold text and
   reduced motion around the host child. A `MediaQuery` alone does not switch a
   Material theme, because `MaterialApp` picks it above its `builder`, so ISpect
   reads `theme` and `darkTheme` from the app and puts `Theme`, `CupertinoTheme`,
   `Directionality` and `MediaQuery` around the host. Useful for design and
   accessibility review.
3. **Storage browser.** An interface with list, read, write and delete. Examples for
   SharedPreferences, Hive and secure storage live next to the existing database
   examples. Read-only by default; secure storage shows keys and never values.
   Deleting offers undo. A storage that hides values asks for confirmation
   instead, because undo would need to read the secret.
4. **Deep links.** Open a link inside the app through a host callback, with recent
   links and their query parameters. Sensitive parameters are masked.
5. **Moved from M2.** Pinning network rules across launches, on top of the storage
   interface, and the grouped **Tools** screen.

Every change goes into the active changes bar and the session.

## M5. Native diagnostics (`ispect_native`)

**Task to pass:** after a forced ANR, a native crash and a low-memory kill, the
next launch says what happened and opens the logs of that launch.

1. [x] **Spike.** Release artifacts with and without the package on Android and iOS,
   and the real delivery of each diagnostic on devices. Decide after this whether to
   continue.
2. [x] **Previous launch.** Match the exit reason to the launch that file history
   already records. The Launches screen shows "Stopped responding (ANR)" or
   "Killed: low memory" next to it. Ordinary exits stay quiet.
3. [x] **Native requests.** An OkHttp interceptor and a `URLSession` hook that the
   host adds to its own native clients. No swizzling of clients that ISpect does not
   own. Entries use the same network model, redaction and timeline. OkHttp is a
   compile-only dependency, so apps without it get nothing extra. Gets its own plan
   and proof before 8.0.0.
4. [x] **Native logs.** Own process only, started by the user, bounded and redacted.
   Gets its own plan and proof before 8.0.0.

Only the reason, time and a short detail from a closed set are stored. No stack
frames are stored: in a release build they were addresses without symbols. Raw
traces can contain user data and are not stored either.

The check of the built package on real devices is separate from these ticks.

## M6. More integrations

- [x] Done in 8.0.0-dev.17. gRPC is a package and the others are adapters in
  `integrations_example/`. Firebase and Crashlytics are checked with fakes only,
  and no live project, broker, push message or system background task was used.

Each one starts as a runnable example, then becomes a package if the example is
not enough: gRPC, GoRouter and AutoRoute (check that nested and shell routes reach
the observer), Firebase and Supabase, push notifications, background tasks, MQTT,
and Sentry or Crashlytics breadcrumbs through `ISpectObserver`.

GraphQL needs no package: the operation is read from requests that Dio or http
already captures.

## Stable 8.0.0

Starts when M1 to M6 are done.

- [x] Run the analyzer, tests and disabled-build check in every package.
- [x] Migrate one real host app from 7.2.0 with the last prerelease, using only
      `CHANGELOG.md` and `docs/DEPRECATIONS.md`. Fix each place where the notes
      were not enough. Done on 2026-12-30 in a copy of an app with 287 files
      on the framework Material library: 3445 tests pass before and after, and
      the Android debug build works. The notes lacked the compatibility bridge,
      the silent Cupertino delegate and the `any` constraints of `dart fix`.
- [x] Write 8.0.0 notes for people coming from 7.2.0. They cover 7.3.0-dev and
      8.0.0-dev and start with the Flutter 3.47 and `material_ui` requirement.
- [x] Update the release channels section in `docs/COMPATIBILITY.md`: 8.x is
      stable and 7.x gets no more fixes.
- [x] Follow "Cutting a stable release from a prerelease" in
      `docs/VERSION_MANAGEMENT.md`: `version bump 8.0.0`, then a PR, green CI and
      a merge.
- [ ] Publish only on an explicit request.
- [ ] Check the pub.dev score. Version 7.2.0 has 140/160. The causes shown there
      (old Material imports and the `draggable_panel` constraint) are already
      fixed in `packages/ispect/pubspec.yaml`, so expect 160.

Runs alongside: the device measurements in `ROADMAP.md`, and Phase 4 of
`2026-08-03-diagnostics-egress-cost.md`, a docs task about forwarding crashes
through the `ISpect.run` callbacks.

## Not planned

- A cloud backend, accounts or production monitoring. Working without them is part
  of the product.
- An ISpect MCP server. The official one already reaches the ISpect methods.
- Automatic upload to Jira, Slack or GitHub. The host app gets the file through
  `onShare` and decides.

## Risks

| Risk | Response |
| --- | --- |
| One large 8.0.0 delays the stable release | a prerelease per milestone; the maintainer can cut 8.0.0 after any of them |
| A new output leaks a secret | leak tests before the feature; security review at each milestone |
| A mock or override is mistaken for an app bug | active changes bar, reset on launch, record in the session |
| Native code stays in public releases | separate package, spike before any feature |
| The panel becomes crowded | two new entries only; the rest inside Tools and the log viewer |
| 8.0.0 needs Flutter 3.47 and slows adoption | migration check before the stable cut; notes say 7.x is closed |

## Open decisions

1. Which real app is used for the task checks and the migration.

## Evidence limits

- User demand was not measured. Reddit could not be reached.
- Competitor features come from their own pages.
- The MCP check used a small Dart app, not a Flutter app on a device.
- The listener placement, the native release footprint and duplicate detection in
  `ispectify_io` are assumptions until their prototypes run.
