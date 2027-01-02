# Security and Data Handling

ISpect is a diagnostics toolkit for internal builds. There it captures whatever streams you enable: logs, network requests and responses, database trace arguments, BLoC events and states, Riverpod provider lifecycle events, navigation events, exported sessions, and observer events.

The default posture favors useful diagnostics in internal builds: network
payloads, headers, exceptions, stack traces, and state values are visible after
bounded redaction. Balanced capture may call application-defined `toJson()` or
`toString()` inside guarded boundaries, then immediately bounds the result.
Compile-time gating and the shared redaction policy remain mandatory defaults,
while strict capture and per-integration compact or metadata-only presets let
teams opt into stronger execution and data-minimization guarantees. The team
using ISpect still has to handle the output according to the data class it
contains.

The shared redaction pipeline is what sets ISpect apart from a plain log viewer. One configurable default policy covers core logs, traces, persistence, supported interceptors, database diagnostics, state observers, export flows, clipboard helpers, cURL generation, and observer payloads. A request masked in the viewer stays masked in every place it can leak.

## Production builds

ISpect is controlled by the `ISPECT_ENABLED` compile-time flag. It is not a runtime switch, and it does not enable itself in production. A release pipeline opts in only when it explicitly passes `--dart-define=ISPECT_ENABLED=true`.

```bash
# Internal dev, QA, staging.
flutter run --dart-define=ISPECT_ENABLED=true

# Production release. Flag omitted.
flutter build apk
```

The flag is the only gate that removes the code. A build that has the flag
can still hide the panel at runtime. Compare with the environments you allow,
so that a build with no `ENVIRONMENT` keeps the panel hidden:

```dart
const environment = String.fromEnvironment('ENVIRONMENT');

MaterialApp(
  builder: (_, child) => ISpectBuilder.wrap(
    isISpectEnabled: environment == 'staging',
    child: child!,
  ),
);
```

CI policy:

- Production jobs do not pass `--dart-define=ISPECT_ENABLED=true`.
- Public production deployments, including the web logs viewer on GitHub
  Pages, do not pass the flag.
- Internal dev, QA, and staging jobs may pass it explicitly.
- The repository's `production_safety.yml` workflow exercises direct disabled
  APIs in every diagnostics package and builds a release APK without the flag.
- Any intentional production enablement should be reviewed as a separate internal policy decision.

## Redaction

Network redaction is on by default. The shared engine covers common sensitive keys and patterns: authorization headers, cookies, tokens, passwords, API keys, credentials, PII, phone numbers, and financial data.

Redaction applies to complete diagnostic envelopes, not only structured body
maps. Free-form messages, exception and stack strings, embedded URLs,
percent-encoded nested URLs, authentication schemes, prose assignments,
typed binary data, absolute filesystem paths, string-encoded JSON, export
metadata, clipboard/share content, and persisted JSON Lines are scanned before
they cross an outbound boundary.

Outbound redaction is enabled when export APIs are called without a custom
policy. Disabling it requires an explicit per-export or global opt-out and
should be limited to controlled local debugging.

An opt-out changes content masking, not the defensive output boundary.
Diagnostic values remain size-bounded. The balanced default may invoke guarded
application-defined `toJson()` or `toString()` while the value is first
captured; `DiagnosticCaptureMode.strict` disables those calls. Persistence,
exports, and observer fan-out operate on the captured snapshot and never
re-invoke application formatters.
The caller's validated `DiagnosticResourceLimits` remains authoritative
through every redaction and outbound normalization pass: `extended` never
disables redaction, and `constrained` is never widened internally.

Domain-specific fields belong to the application team. Register custom keys for values such as tenant identifiers, internal account numbers, organization-specific tokens, customer references, business-sensitive IDs, and proprietary request fields. Extend the safe defaults through the global policy:

```dart
ISpectRedaction.configure(
  service: RedactionService(
    additionalSensitiveKeys: {
      'x-tenant-token',
      'customer_reference',
      'internal_account_id',
    },
    additionalSensitiveKeyPatterns: [
      RegExp(r'^partner_credential_\w+$', caseSensitive: false),
    ],
  ),
);
```

`additionalSensitiveKeys` and `additionalSensitiveKeyPatterns` preserve the built-in protection. The replacement parameters `sensitiveKeys` and `sensitiveKeyPatterns` remain available for deliberate policy replacement. An explicit service supplied to one integration takes precedence over the global service; otherwise even already-created integrations resolve the current global policy per diagnostic operation. Runtime configuration is scoped to the current Dart isolate.

`ISpectRedaction.enabled = false` remains the global content-masking opt-out.
Local `enableRedaction` flags can disable masking for one integration. Neither
form disables output bounds, storage checks, the selected capture mode, or the
compile-time `ISPECT_ENABLED` gate.

## Network rules and trace headers

Network rules live in memory and end with the launch, unless a tester pins one.
Pinning works only after the app passes a storage to
`ISpectNetworkRules.restorePinned`. ISpect then writes the pinned rules to that
storage, under `ispect.pinned-rules`, even when `allowsChanges` is false. Pinned
rules are saved as typed, including a token in a mock, so pass a storage that fits
such data. When the storage fails to save the removal of a pin, the rule can
return at the next launch. A mock made from a
captured request holds its method, host, path pattern, GraphQL operation,
status, response headers and body; masked headers are left out, and masked body
values are listed for you to fill in. "Repeat server responses" makes such mocks
from a session file, after a tap on "Add responses". The file decides what the app
receives, so use it only with files you trust. A paused request holds the real URL,
headers and body, and the edit screen shows them unmasked. Those values are not
written to the log except through the normal, redacted request entry. Every
result ISpect caused is marked: with `network-rule` in the log entry metadata
and the exported session, and with `_ispectNetworkRule` and a `comment` in a HAR
export. Without `ISPECT_ENABLED` rules change nothing.

`traceparent` is sent only to hosts you list in `TraceContextPolicy`, and the
list is empty by default. It goes over `https`, or `http` to a loopback host,
and a header the request already has is kept. A listed host receives the trace
id, so list only services you trust with it.

## App tools

Controls, display overrides, storages and links change the app only when you
register them in `ISpectOptions`. Without `ISPECT_ENABLED` none of their
callbacks is called.

Every change is logged as `app-change`, listed in the panel and written to the bug
report. Values of controls are redacted with the control id as the key name. The
value of a storage entry is in no log, step or report. A storage value is read
only when its entry is opened and is shown masked. A storage with `hidesValues`
is never asked to read or write a value, so deleting from it asks first and cannot
be undone. Elsewhere "Undo" and "Reset all" use a copy of the earlier value that
ISpect keeps in memory for the launch.

Recent links are kept in memory for the launch. The screen and the log show them
with user info dropped and sensitive parameters masked. Your callback receives the
link as typed.

Known limits:

- An app without `darkTheme` stays light. An app that places its own `Theme` or
  `MediaQuery` below ISpect wins over the override.
- Reduced motion only reaches code that reads `MediaQuery`. An
  `AnimationController` follows the platform setting.
- Pinned rules are saved as typed, including a token in a mock, in the storage the
  app passes.
- An action or an opened link cannot be undone.

## Recorded actions and bug reports

Taps are recorded only with `ISpectOptions(recordUserActions: true)`, which is
off by default. The same option records background, foreground and memory
pressure. A tap or a long press stores:

- the widget type, from a fixed list of Material and Cupertino names, with
  `InkWell`, `GestureDetector`, `PlatformView`, `ModalBarrier` or `EditableText`
  as fallbacks;
- a string `ValueKey`, otherwise a `Semantics.identifier`;
- the route, when `ISpectNavigatorObserver` is registered;
- the gesture and whether the control was enabled.

It never stores a label, a hint, a tooltip, entered text or a coordinate. Taps
on ISpect's own panel and screens are not recorded.

An identifier is kept only when it looks like one a developer wrote: it starts
with a Latin letter, holds at most 64 characters from `A-Z a-z 0-9 _ . : / -`,
and every run of four or more digits becomes `{id}`. Anything with spaces, `@`
or non-ASCII letters is dropped. An identifier that contains a person's name in
plain letters passes this rule, so do not build keys from user data.

A bug report is a session JSON with a `report` block. The text a tester types is
sent as written, except values ISpect recognizes as sensitive, which are masked.
Treat the file like any other exported session. The rule for taps does not cover
the rest of the report: it includes the log entries from the chosen time window,
and its steps can contain route names, request paths and the first line of an
error message. These pass through redaction, which masks only the values it
recognizes. ISpect sends nothing by itself: it hands the report to `onSendReport`
or `onShare`, or saves it.

"Share" also passes the masked screenshot and the pictures of marked moments as
separate PNG files, so a chat shows them to everyone in it. Remove a picture or a
moment in the form to leave it out.

The text of a ticket (`ISpectReportRequest.markdown`, also "Copy text") is read by
more people than the attached file. It repeats the description, the steps, the
error, and up to five failed requests, each with its address and a cURL command
that has the redacted headers and body. Build your own text from
`ISpectReportRequest.report` in `onSendReport` to leave them out.

Nothing of a draft or an unsent report is written to disk by default.
`ISpectOptions(reportStore: ISpectFileReportStore())` turns that on:

- The unfinished text and the values of `reportFields` are stored after a pause in
  typing. Pictures of a draft are not stored.
- A report that `onSendReport` could not send is stored only when the tester taps
  "Send later". It holds the same redacted session file, with its masked pictures,
  and the text of the ticket.
- At most five reports are kept. A sixth deletes the oldest. Reports and the draft
  are deleted when they are sent or deleted in the form. Once they are seven days
  old, the next start of ISpect with the same store deletes them, and opening the
  form deletes the reports.
- ISpect never sends a kept report by itself.
- An app that turns redaction off stores all of this unmasked.
- The files are in `ispect_reports` in the cache directory of the app, readable
  only by its owner on macOS and Linux. They are not encrypted. Implement
  `ISpectReportStore` to encrypt them. When you remove the option, delete that
  directory.

Not recorded: clicks inside an `iframe` on web and activation by a hardware
keyboard. A custom widget appears as `InkWell` or `GestureDetector` with its
identifier.

## Screenshots and replay

A bug report can carry a picture of the screen and a short replay. The form takes
the picture of the screen that was open and adds it only when the person taps
"Add screenshot". Replay is recorded only with
`ISpectOptions(recordScreen: true)`, which is off by default. The form says how
many frames are included and lets the person leave them out.

### What is covered

Content is replaced while a frame is recorded, so an unmasked picture of the app
never exists in memory. When masking fails, there is no picture.

- Text, rich text and images, including SVG, are replaced with gray boxes.
- Text fields, platform views and textures are always covered.
- Custom painting and shader output are reduced to flat color or gray boxes.
- The live screen does not change.

These masks do not depend on `ISpectRedaction.enabled`, and no option turns them
off for the whole app. Redaction does not read pictures: what the masks and the
person leave visible is sent as it is.

### What stays visible

- Layout, background colors, icons and the state of controls such as a switch.
- The size of a covered area, which hints at the length of the text.
- The length of a bar built from plain boxes.
- Up to two flat shapes of a custom painter, with their color and size. A painter
  that draws more, or draws an image, becomes one gray box.
- The same limit holds for everything one `Material` paints as ink, such as `Ink`
  backgrounds and splashes. Beyond two shapes they become one gray box behind the
  content, and their clips are ignored.

A screen where any of these is sensitive needs `ISpectMask`.

### `ISpectMask`

```dart
// The whole region is one gray box.
ISpectMask(child: AccountCard(account: account))

// Static content that may be shown as it is.
ISpectMask(masked: false, child: const OnboardingIllustration())
```

`ISpectMask(masked: false)` shows text, images and custom painting below it. Use
it for static content only. Text fields, platform views and textures stay covered
there, and a masked `ISpectMask` inside it wins. Inside a covered region,
`masked: false` shows nothing.

A menu or dialog opened from inside `ISpectMask` is drawn elsewhere in the widget
tree and gets only the default masking.

### Before and after sending

The person can draw on the screenshot and hide more of it. The marks are part of
the exported pixels, and the file holds no original.

Replay frames stay in memory and are not written to disk, the log history or a VM
service response. They leave the app only inside a report that is sent or saved.
At most one frame per second is taken at half scale, only when the app draws, and
none while an ISpect screen or dialog covers the app or the app is in the
background. Recording slows down, or stops until the next launch, on a device
where a frame is expensive.

Marking a moment, from the panel or with `ISpect.markMoment()`, takes one masked
picture even when `recordScreen` is off. Up to 10 marks are kept in memory. The
form lists them, and a mark that is removed there takes its picture with it.

### Known limits

- Replay cost was not measured on a phone. The recorder limits its own cost, and
  a check on your own devices is advised before relying on it.
- Real platform views and the skwasm renderer were not tried.
- Custom painting appears as described above unless you show it with
  `ISpectMask(masked: false)`.
- ISpect 7.2.0 imports a file with pictures but does not show them.

## Why the last launch ended

After `ISpectNative.start`, `ispect_native` reads how earlier launches ended:
exit reasons on Android 11 or later, MetricKit reports on iOS 15 or later.

- A journal in the no-backup directory (Android), or in Application Support and
  excluded from backup (iOS), holds the newest 64 launches (launch id, process
  id, start time) and the newest 64 bad ends.
- An end is a reason, a time and a short detail from a closed set: a signal, a
  watchdog kind such as `scene-update`, or a system ANR phrase such as
  `Input dispatching timed out`.
- No trace, stack, memory map, or text from an intent, a URL or a path is stored
  or logged. The Android trace stream is never opened.
- The end is logged as `launch-end`, so it leaves the device with exports and bug
  reports like any other entry.
- "Clear all sessions" and `ISpectNative.clear()` forget the ends. The list of
  launches stays.
- `ISpectNative(useMetricKit: false)` reads no MetricKit reports.

Without `ISPECT_ENABLED` no channel is called. The Android release has none of
the native code that reads exit reasons. On iOS the native code stays in the app
and subscribes to nothing.

## Requests of native clients

`ispect_native` captures only the OkHttp clients and `URLSession`s that the app
adds its hook to, and only after `ISpectNative.start`. On iOS a request that is
still running at `start` can be logged when it ends, without its response body.

- The native code copies the method, URL, headers, readable bodies, status and
  error of a request, unredacted, into memory. These raw events go to Dart over a
  method channel and never leave the process.
- Dart redacts each entry before the logger gets it, with the network settings,
  redaction and resource limits of the other adapters.
- The native queue holds at most 256 events and 4 MB of bodies, and the capture
  writes nothing to disk. A logged entry is kept like any other, so file history,
  exports and bug reports can carry it, redacted.
- `ISpectNativeRequestSettings(enabled: false)` captures nothing. A body that no
  print switch shows is not copied.
- The error of a failed request is its class or domain and code, with the message
  of the platform. The `userInfo` of an iOS error is never sent.

Without `ISPECT_ENABLED` the hooks capture nothing. An Android build has only an
interceptor that passes the call on. On iOS the code stays in the app and the
delegate only passes calls on.

## Native logs

`ispect_native` reads the native log of the app's own process only. Following the
log starts only after a user turns on "Native logs" in Tools or the app calls
`setLogCapture`, and it is off again after a restart of the app. On iOS, `Logger`
and `os_log` entries are read only when a user taps "Read system log" or the app
calls `readSystemLog`, also with the switch off. The package never declares or
asks for `READ_LOGS` and does not change `Info.plist`.

- Android follows `logcat` of its own process, including the lines the system
  still holds for it and lines of system frameworks in that process. iOS
  redirects stdout and stderr of the process, and "Read system log" reads
  `Logger` and `os_log` entries of the process.
- The lines go to Dart unredacted over a method channel and never leave the
  process on the way. Of the followed log, at most 1,000 entries and 1 MB of text
  wait in memory. One read of the iOS system log returns at most the newest 1,000
  entries and is not covered by the 1 MB limit. Lost entries are reported. The
  capture writes nothing to disk.
- The logger redacts each entry and its source. A logged entry is kept like any
  other, so file history, exports and bug reports can carry it, redacted. A
  `native-log` entry is not printed to the console.
- Free text is redacted by known patterns, so a secret in an unusual form can
  stay. In a test with 11 secrets in free text, an email address and
  `Token(value=...)` stayed. Do not rely on redaction for what native code or an
  SDK writes to the log.
- The system log shows private arguments as `<private>`. `OSLogPreferences` in
  `Info.plist` can show them in an internal build. Apple advises against it in a
  release.
- On iOS, turning the capture off puts back the stdout and stderr that were there
  when it was turned on, so an SDK that redirected them in between loses its
  redirection. If the app crashes, the last lines may not reach the console.

Without `ISPECT_ENABLED` no channel is called. An Android build has none of the
capture code. On iOS the code stays in the app and does nothing.

## Data minimization

Defaults favor useful redacted diagnostics. Use the stricter presets when a
session does not need payload values.

Optional hardening for shared internal builds:

- Use `logRequests: false` and `logResponses: false` (or an errors-only
  production preset) when routine network records are unnecessary.
- Use the Dio, HTTP, or WebSocket `metadataOnly()` preset when request and
  response bodies are unnecessary. These presets select strict capture.
- Use `ISpectBlocSettings.compact` or `ISpectRiverpodSettings.compact` when
  lifecycle visibility is enough without values. These presets also select
  strict capture.
- Select `DiagnosticCaptureMode.strict` directly on logger, adapter, observer,
  or database settings when application-defined formatters must never run.
  Strict capture also stops BLoC, Cubit, Riverpod provider, event, and state
  labels from reading the overridable `runtimeType` getter; balanced capture
  reads it under a guard so an entry can name what it describes.
- Project database traces to counts, IDs, timings, and status fields instead of full rows.
- Bind database values instead of interpolating them. A trace records the
  normalized statement - comments, string literals, and digit runs replaced by
  `?` - and then passes it through `RedactionService`, which masks
  secret-keyed operands such as SQLCipher's `PRAGMA key`. An oversized
  statement falls back to an opaque digest. Identifiers quoted with `"` or
  `` ` `` are kept so the statement still names its tables and columns; a
  quoted span that does not read as a plain identifier - one carrying a space,
  a separator, an escape, or more than 64 characters - is masked like any
  other literal, which is what covers a value smuggled in through SQLite's
  double-quoted-string fallback.
- Do not pipe raw user input through `logger.info(...)`.
- Keep identifying values out of route paths. `ISpectNavigatorObserver` records
  the bounded route path as declared and masks only query and fragment values,
  because a REST path is indistinguishable from a filesystem path or a
  credential to a content scanner. Route arguments are bounded and passed
  through `RedactionService`, so an argument map keeps the field names a
  reader needs while a credential inside it is masked; caller `toJson()` and
  `toString()` are never invoked. Set `enableArgumentRedaction: false` for an
  explicit controlled-debugging opt-out.
- Supply device model metadata only. Never attach serial numbers, advertising
  IDs, installation IDs, or another stable device identifier.
- Export sessions only through the channels approved for the data class they contain.

A safe rollout:

1. Start with the default redacted diagnostics in an isolated internal build.
2. Switch noisy or higher-risk integrations to `metadataOnly()` or `compact`.
3. Add domain-specific redaction keys before sharing logs outside the engineering team.
4. Apply filters and sampling to noisy categories.
5. Review observer adapters before pointing them at external systems.

## Exports and observers

Exported sessions are plain-text artifacts for internal diagnostic handoff.
Supported export paths run them through the same redaction pipeline before
writing. Native shares use a dedicated temporary directory rather than the
durable logs directory; explicit downloads remain durable until the host or
user removes them. Generated cURL commands redact by default and use
`--data-raw` so an `@`-prefixed body cannot be interpreted as a local file.
Imported JSON sessions are bounded and pass through the active redaction
policy before they are retained. `enableRedaction: false` is the explicit
local opt-out for controlled raw-session analysis.

Structured values are bounded to 256 KiB, individual records to 1 MiB, and
complete JSON exports to 32 MiB. Export metadata includes `totalLogs`,
`exportedLogs`, and `truncated`, so a partial handoff is explicit. Use
`LogsJsonService.importFromJsonWithReport(...)` when the caller must surface
invalid records that were skipped.

Observer hooks receive a redacted copy by default before forwarding selected
events to an internal tool. Disabling `ISpectRedaction.enabled` is the explicit
content-redaction opt-out for both exports and observers. Ordinary supported
values remain visible, but output bounds and the selected capture mode still
apply. Handle either form according to the data class it contains.

Before enabling an observer:

- Review which categories are forwarded.
- Apply retention and access controls on the receiving side.
- Avoid forwarding full payloads when metadata is enough.
- Confirm the receiving system is approved for the data class being sent.

Export handling is left to the application team's policy on purpose. Teams use different channels for QA, design review, and pre-release debugging. ISpect provides redacted export paths. The project decides where exported diagnostic files may be stored, shared, and retained.

## Local file-history trust boundary

Rolling file history must use an existing app-private directory supplied by
the host. On POSIX platforms, ISpect requires the provider to be owner-only;
its traversal permissions protect child artifacts even when the process umask
creates more permissive child modes. Managed session and date directories
must not be writable by the group or by everyone. ISpect also rejects
symbolic-link artifacts, confines managed names to the resolved history root,
bounds every read and write, and revalidates paths around open handles.
Persistence never invokes supplied `Exception`, `Error`, or `StackTrace`
formatting methods after capture. In strict mode, exceptions and errors use a
bounded safe descriptor and stack fields use a fail-closed marker. In balanced
mode, their guarded text snapshots are already bounded before persistence sees
them.

Public cross-platform `dart:io` does not expose an atomic no-follow open or the
inode/file ID behind a `RandomAccessFile`. Consequently, those checks detect
ordinary replacement races but cannot prove safety against an active process
running as the same OS principal that can perform a same-size double swap
during a file open. That same-principal namespace attacker is outside the
rolling-history threat model. Apps exposed to it should keep the default
in-memory history or place persistence behind a platform-native service that
uses `openat`/`fstat` on POSIX and handle-based reparse-point checks on Windows.

## Accepted residual risks

These gaps are known and accepted. Each one trades a narrow exposure for
diagnostic value or follows from a limit of an upstream API.

- Free-text path masking recognizes `/home/<user>/` and `/app/<name>/` only
  when another segment follows. A token that ends at `/home/<user>` or
  `/app/<file>` stays visible, because it cannot be told apart from REST routes
  such as `/home/feed` or `/app/settings`.
- Free-text export masks every email-shaped URL path segment, so
  `/users/alice@example.com` becomes `/users/[REDACTED]` even when the route
  itself is what the reader needs.
- `ispectify_db` strips a MySQL `#` comment only when it starts a line. A
  mid-line `#` is normalized like the rest of the statement: quoted literals
  and digit runs are still replaced, but bare words after it stay visible. Keep
  values out of SQL comments.
- `http_interceptor` 3 exposes no error hook, so `ispectify_http` cannot log a
  transport failure (DNS, TLS, connection reset, timeout) that never produces a
  response. Log those failures at the call site through `ISpect.logger`.

## Reporting security issues

Do not open a public issue for a suspected security problem. Report it privately through GitHub: open [Report a vulnerability](https://github.com/yelmuratoff/ispect/security/advisories/new) on the repository's Security tab. Reproduce against the latest published version of the affected package where possible, and include:

- The affected package and version.
- Reproduction steps.
- Expected and actual redaction behavior.
- Whether exported logs, observer events, or release builds are affected.

The maintainer will coordinate a fix and disclose details after patched versions are available.
