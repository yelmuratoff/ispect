# Changelog

## 8.0.0

These notes cover everything since 7.2.0. The 7.x line gets no more fixes. Follow [Moving to 8.0](https://github.com/yelmuratoff/ispect/blob/main/docs/DEPRECATIONS.md#moving-to-80-material-from-material_ui) to upgrade.

### Breaking Changes

- **Flutter 3.47 and `material_ui`:** `ispect` and `ispect_layout` need Flutter 3.47 and import Material from the standalone `material_ui` package. Your `MaterialApp` and its Material and Cupertino localization delegates have to come from `material_ui` and `cupertino_ui` too. `dart fix --apply --code=migrate_design_widgets` changes the imports.
- **Dependencies on the old Material library:** They still compile, but get the default light theme and no `MaterialLocalizations`. Put `MaterialUiCompatibilityBridge` around your app until they move.
- **Localization delegates:** Register `ISpectLocalizations.delegate()` or `ISpectLocalization.localizationDelegates`. `ISpectLocalizations.delegates()` is removed, and the generated `ISpectGeneratedLocalization.localizationsDelegates` lists framework delegates that a `material_ui` app can't use.
- **Removed APIs:** Everything deprecated for removal in 8.0.0 is gone, including the `ISpectBuilder` constructor, `ISpectScopeController.of`, the per-callback network filters and the `*Shortcuts` lists of `InspectorController`. `docs/DEPRECATIONS.md` lists each one with its replacement.
- **Floating panel:** The panel is built on `draggable_panel` 5.0.0. Its theme's `buttonStyle` and `closeButtonStyle` take a `material_ui` `ButtonStyle`.

### Behavioral Changes

- **Logs screen app bar:** Share opens the export sheet in one tap, and the other actions are in the More (`•••`) menu. "Log Viewer" is now "Import logs", and "Info about logs" is "Recorded log types".
- **Display options** (order, HTTP grouping, expanded logs, relative time, compact URLs) moved from settings to the filter sheet.
- **Repeated logs:** Identical logs and identical successful `GET` and `HEAD` requests that follow each other show as one row with a count. Turn it off with "Group identical logs" or `ISpectSettingsState.groupRepeatedLogs`.
- **Log cards** show the log key, such as `auth-success`. Titles are in log details, filters and the context menu.
- **Clear history** asks for confirmation.
- **Logs panel button** can no longer be hidden from the in-app menu. Control it with `ISpectSettingsState.isLogPageEnabled`.
- **ISpect panel** hides while an ISpect sheet or dialog is open. A custom panel reads this from `ISpectPanelData.isVisible`.
- **Desktop density:** On macOS, Windows and Linux, ISpect uses compact rows, buttons and app bars at any window width. Phones and tablets keep 48 px touch targets.
- **One look:** Screens, rows, badges, fields, dialogs, messages and empty states share one style in both themes. The list, the timeline and the steps show methods, statuses and durations the same way. On wide windows, forms and settings keep a readable width.
- **Motion:** Cards, payloads and settings sections open and fold smoothly with the same arrow, and the list, the timeline and the steps fade in when you switch between them. With "Remove animations" on Android or "Reduce Motion" on iOS, these changes happen at once.
- **Layout inspector, color picker and magnifier** follow the ISpect theme and language, and the picked color shows how well white and black text read on it. Without `ispect`, set colors with `InspectorTheme` and texts with the new `InspectorLabels`. The default `InspectorTheme` colors changed and now also apply to the details panel.
- **Closed dialogs and sheets:** `ISpectNavigatorObserver` logs "Returned to …" only for a route type that it also logs when it opens.

### New Packages

- **`ispectify_io`:** Records `dart:io` `HttpClient` traffic, including libraries that take no interceptor. Install it with `ISpectHttpOverrides.install`. Not available on web.
- **`ispectify_grpc`:** Logs unary and streaming gRPC calls with their method, metadata, messages, status and duration. Not tested on web.
- **`ispect_native`:** Says why the last launch ended (ANR, crash, native crash, watchdog or a kill by the system), and brings requests of OkHttp and `URLSession` clients and native logs into the log viewer. Its iOS native code stays in builds without `ISPECT_ENABLED`, where it captures nothing. The README lists the limits of each platform.
- **`ispect_list`:** `ListView` and `SliverList` replacements for long lists with different item heights. They jump to any index without building the items in between, keep the visible item in place when items are added, removed or filtered (`keepVisibleItem`), and can stick to the end. `package:ispect_list/positioned_list.dart` replaces `scrollable_positioned_list`. Works without `ISPECT_ENABLED`. `ispect` uses it for logs and JSON instead of `super_sliver_list`.
- **`ispect_devtools`:** A dev dependency that shows the running app's logs in a Flutter DevTools tab.
- **Integrations to copy:** [`integrations_example`](https://github.com/yelmuratoff/ispect/tree/main/integrations_example) holds adapters for GoRouter, AutoRoute, Sentry, Crashlytics, Supabase, MQTT, Firebase Auth, push notifications, background tasks, GitLab and Jira. Their tests use no live service.

### Reports and Sessions

- **Steps:** The log viewer lists taps, app state changes, failed requests and errors in order, under the screen they happened on. The share button sends, saves or copies them as Markdown. Set `ISpectOptions(recordUserActions: true)` to record taps, long presses, backgrounding and memory pressure. It is off by default and never keeps a label, typed text or position.
- **Bug reports:** "Report a bug" in the panel collects what went wrong with the steps and logs in one session file. "Share" passes the file, the masked pictures and the text to `onShare`, and without `onShare` the file is saved. ISpect 7.2.0 imports the file but does not show the report.
- **Screenshots and replay:** A report can include a picture of the open screen, which the tester can edit. `ISpectOptions(recordScreen: true)` adds a short replay and is off by default. Text, images and custom painting are masked before a picture exists. `ISpectMask` covers or uncovers a region.
- **Ticket text:** A report is also written as Markdown, with steps and app details. It is the text of a shared report, and "Copy text" copies it.
- **Direct sending:** Set `ISpectOptions.onSendReport`, and a second button passes the redacted report to your tracker or server. `reportDestination` names the button, as in "Send to Jira". The tester sees the link or key that you return. [`integrations_example`](https://github.com/yelmuratoff/ispect/tree/main/integrations_example) has GitLab and Jira versions.
- **No second ticket:** `ISpectReportRequest.id` stays the same when the same report is sent again. The GitLab and Jira versions write it into the ticket and return the one that exists.
- **Your own fields:** `ISpectOptions.reportFields` adds choices and text fields to the form, such as the severity or a ticket number.
- **Failed requests in the ticket:** The text lists the last failed requests with the status, duration and a masked cURL command.
- **Error code:** A report about an error carries a short code that is the same for the same failure, so that duplicates can be found in a tracker.
- **Picture from the replay:** "Choose from replay" takes any recorded frame as the picture of a report.
- **Report from anywhere:** `ISpect.openBugReport()` opens the form, and a failed log offers "Report a bug" in its menu and details. The report then names that error.
- **Marked moments:** "Mark moment" in the panel, or `ISpect.markMoment()`, keeps the time, the open screen and a masked picture without stopping the test. The next report lists the moments, and a tap on one shows its picture and the steps around it.
- **Report after a crash:** With `launchEnds` set, the form offers to report the last launch when it crashed or hung, with its reason and logs.
- **Unsent reports:** With `ISpectOptions(reportStore: ISpectFileReportStore())`, a report that could not be sent can be kept and sent again from the form, and an unfinished text returns after a restart. Only redacted data is stored, and it is deleted after seven days. Nothing is stored without the option.
- **Launches:** A day with several launches opens as a list with the time span, log count and error count of each. `LaunchLogs.groupByLaunch` does the same in code.
- **HAR export:** The log viewer exports HTTP requests as a HAR file with headers, query values and bodies redacted.

### Changing the App While Testing

- **Network rules:** Simulate offline or a slow network, mock a captured request, or pause one to edit, answer or fail it. Add `ISpectDioRulesInterceptor` or `ISpectHttpRulesClient`. Results that ISpect caused are marked in logs and exports. Rules are gone after a restart unless the tester pins them. Removing or resetting rules can be undone.
- **Repeat server responses:** A session file or a stored day can answer the app in place of the server, so that a developer sees what the tester saw. Responses with masked values are added turned off, and so are those that would answer in their place.
- **Tools screen:** Testers switch the values you register as `ISpectOptions.controls`, open deep links through `onOpenLink`, browse storage through `ISpectStorage`, and change text size, theme and direction with `displayOverrides: true`.
- **Active changes:** The panel and the log viewer say what ISpect has changed, and "Reset all" puts it back.

### Log Viewer

- **Timeline:** Lists requests, GraphQL operations, database entries, WebSocket and SSE messages and app errors under the screen that was open, newest first, with a bar for each duration. Equal database entries and errors in a row share one line with a count. A screen folds to one row that keeps its error count. It says how soon the first data came, marks the slowest request and lists calls that repeat too often.
- **Errors:** Arrows go to the next or previous error, and an error summary lists unique errors with their counts. Tap the warning or error count to show only those logs. The panel counts errors that are not seen yet.
- **HTTP composer:** New requests start from the client's base URL, and `QUERY` and custom methods are available. The response scrolls into view when it arrives.
- **Reading while logs arrive:** The row you are reading stays in place when new logs come in, and when you change a filter or the sort order and the row is still in the list. JSON rows stay in place when you expand everything.
- **New logs on phones:** The "New logs" button and following the newest log work on phones too. Logs that your filter hides no longer bring up the button.
- **Switching views:** The log list, request timeline and steps each return to the row where you left them.
- **Hosting it yourself:** `ISpectLogsScreen` is the log viewer as a public widget.
- **Screen readers:** Settings, filter chips, menus and floating buttons are announced once with their state, and touch targets are larger.
- **Contrast and large text:** Hints, counters, empty states and log type colors are readable in both themes, and labels wrap at large text sizes instead of being cut.
- **Long histories:** The app stays responsive while the log viewer exports or imports them, on web too. Opening a stored day no longer freezes the screen and takes less time, and long lists scroll and jump without building every row.

### Capture

- **Server-sent events:** The Dio and `http` adapters record events while the app reads the stream.
- **Response data converters:** `responseDataConverter` renders bodies that ISpect cannot read on its own, such as protobuf or MessagePack.
- **Trace context:** `ISpectDioTraceContextInterceptor` and `ISpectHttpTraceContextInterceptor` add a `traceparent` header for the hosts you list, none by default.
- **Background isolates:** `package:ispectify/ispectify_isolate.dart` carries logs from background isolates into the main logger, redacted before they leave.
- **Nested navigators and tabs:** `ISpectNavigatorObserver.nested()` gives a nested navigator its own observer, and `recordTab` logs a tab switch.
- **Coding agents:** The log reading skills work with exported files too, and `ext.ispect.getLogs` returns full redacted records with `detail=full`.

### Security

- **Redaction during export and import:** Turning redaction off while logs are exported or imported no longer leaves the remaining logs unmasked. `ISpectRedaction.runWithPolicy` gives your own async work the same guarantee.

### Bug Fixes

- **Saved logs on Android:** The file history saves logs again. ISpect refused the app's cache directory, so nothing reached the disk and `sessionDirectory` threw a `StateError`.
- **Accessibility tree:** While no ISpect page is open, the app's own elements stay available to TalkBack, VoiceOver and UI test tools such as Appium and Maestro.
- **Keyboard focus on the web:** Focus returns to your app when its browser tab becomes active again, and the app starts without a "RenderBox was not laid out" error.
- **Performance overlay:** Turning it on or off no longer recreates the ISpect panel or reports a null check error on the web.
- **Performance overlay taps:** The overlay no longer blocks taps on the app under it, except around its pause button.
- **Performance overlay on touch screens:** The pause button has a 48 px touch target, and the text is larger and readable in both themes.
- **Performance overlay with large text:** The text follows the system text size up to 200%, and the charts stack when they no longer fit side by side.
- **Performance overlay and the layout inspector:** The overlay stays under the inspector's details panel instead of covering its buttons. `Inspector` has a new `underlay` parameter for such widgets.
- **Layout inspector with large text:** The color picker controls wrap instead of overflowing, and a widget name takes up to two lines.
- **Layout inspector with a screen reader:** Path chips are announced as buttons with their selected state, and each property is read together with its name.
- **Layout inspector in right-to-left apps:** Sizes, constraints and color codes keep their left-to-right order.
- **Leaving inspector modes with the keyboard:** Esc closes the inspector, color picker and magnifier. In compare mode it returns to the inspector.
- **Copied color message** appears above the color picker controls instead of behind them.
- **Picked color message:** It closes after 6 seconds instead of staying until dismissed. With a screen reader on, it stays.
- **HTTP composer errors:** A validation error disappears once the field is corrected.
- **Edit & resend and Copy as cURL** work for Dio and http logs, and Copy as cURL for Dio keeps `queryParameters`.
- **Stack traces on failed traces:** Errors logged through `ISpectLogger.trace` and by the BLoC, Riverpod, WebSocket and database packages keep their redacted stack trace.
- **Plugin screens that replace their route:** A screen opened with `pushReplacement` takes taps and stays visible to screen readers.
- **Export sheet:** A failed share or download shows an error instead of closing silently.
- **Jumping while logs arrive:** Going to a search match or an error lands on it even if new logs come in during the scroll.
- **New logs in the log viewer:** The "New logs" button and following the newest log keep working after the history reaches its size limit.
- **Search:** The selected match stays selected when new matches arrive, and Clear all filters also clears the search text.
- **Keyboard in the log viewer:** Enter on a focused button presses that button, and Cmd/Ctrl+K opens search only while the logs pane has focus.
- **Reopening the log viewer** after turning off a log type no longer throws "setState() called during build".
- **Closing sheets:** The close button works when the sheet sits under the parked panel.
- **Sessions folder:** A failing host `onOpenFile` is logged instead of throwing.

## 7.2.0

### Behavioral Changes

- **`ISpectBuilder.wrap(isISpectEnabled: false)`:** Mounts ISpect with the panel hidden instead of leaving it out, so `ISpect.read(context).toggleISpect()` can show the panel later. To leave ISpect out for some users, return the child without calling `wrap`.

### Bug Fixes

- **Showing and hiding ISpect:** `toggleISpect()`, changing `isISpectEnabled`, and `Inspector.isEnabled` no longer reset the state of the app underneath.
- **Panel taps:** A tap that drifts a few pixels on the collapsed or parked panel opens or unparks it instead of starting a drag (`draggable_panel` 4.1.3).
- **Parked panel touch area:** The parked panel takes touches across the full minimum tap target, not only its visible edge, so it can be brought back on curved-edge screens and next to the system back gesture (`draggable_panel` 4.1.3).

## 7.1.0

### Security

- **Credential keys without separators:** `accesstoken`, `clientsecret`, `jsessionid`, `PHPSESSID`, Azure SAS `sig`, and similar keys are masked in maps, query strings, and exports.
- **`?key=` API keys:** Masked in URLs and generated cURL commands, not only in free text.
- **Re-redaction after policy changes:** Exports re-mask entries captured before `unignoreKey`, instead of reusing the earlier text.
- **Email path segments:** Email-shaped URL path segments are masked in exported text.
- **Postal and card fields:** Postal code, ZIP, street address, and card expiry keys (`card_expiry`, `card_expiration`) are fully masked.
- **Plural credential keys:** `api_keys`, `access_tokens`, `passwords`, `secrets`, `private_keys`, and similar keys are masked like their singular forms.
- **Flag fields next to secrets:** Fields such as `pin_set` or `password_verified` stay visible only for true/false values.
- **SQL literals:** Normalized statements no longer leak a literal after a backslash-terminated string or a PostgreSQL `#` operator.

### Behavioral Changes

- **Readable status fields:** Booleans and metadata next to secrets (`email_verified`, `has_password`, `mfa_enabled`, `token_expires_in`, `token_type`) stay visible, and REST paths such as `/users/42` are no longer masked as filesystem paths.
- **Ignored keys in free text:** `ignoredKeys` also apply to messages and other free text.
- **Redaction failures:** A failing custom redaction strategy yields `<redaction-failed>` and a warning, and a trace whose value cannot be redacted is still recorded with that value masked.
- **Trace levels:** Traces default to the level their log type declares, including custom registered types, so performance jank logs as a warning.
- **Log type titles:** Cards and the desktop status bar show the log type title (for example "HTTP Request") and custom type titles instead of the raw key.
- **Hide this type:** Hiding a log type no longer hides types that appear later, and tapping a hidden type's chip shows it again without narrowing the list.
- **Host error handlers:** ISpect passes errors on to `FlutterError.onError` and `PlatformDispatcher.onError` handlers installed before it, such as crash reporters, and returns their `PlatformDispatcher.onError` result. Drop manual forwarding from `onFlutterError` or `onPlatformDispatcherError` to avoid duplicate reports.
- **Database keys:** Keys of key-value operations stay readable in traces unless a part of them looks sensitive (credential names, session prefixes, emails, phone, card, and ID numbers, tokens, opaque IDs).
- **Database log keys:** `ISpectDbCore.pickLogKey` returns the key DB traces actually log under, so `read`, `fetch`, and `SELECT` now return `db-result` instead of `db-query`; update filters that match reads by `db-query`.
- **`SamplingFilter`:** A `sampleRate` below 1 throws `ArgumentError` in every build mode.
- **Search scope:** Search matches field values, not field names, so queries such as "error" or "time" no longer match every log.
- **Header counts:** The log, error, and warning counts in the header follow the active type filters.
- **Settings sheet:** Reverse, group, and expand appear once, as Display toggles, instead of also as action rows.
- **Sheet builders:** `showISpectSheet` builders receive the sheet's own context.
- **Color picker zoom:** The scroll wheel zooms the picker loupe, and every picker session starts at the default zoom.

### Bug Fixes

- **Disabled builds:** `ISpectBlocObserver` and `ISpectHttpInterceptor` no longer leave ISpect state in builds compiled without `ISPECT_ENABLED`.
- **http response bodies:** `InterceptedClient` captures bodies as the caller reads them, without delaying the response, consuming its timeout, or losing the post-redirect URL; a response with an unread body is logged without it.
- **Search matches:** Refining a highlight query updates the matches and counts, and a grouped HTTP card counts once, so next/previous no longer stops twice on the same request.
- **Convenience getters:** `httpStatusCode`, `requestId`, `httpHeaders`, `blocType`, and `eventType` return the values the adapters record instead of `null`.
- **Database tracing:** Sampling applies once, errors follow `errorSampleRate`, `maxStatementLength` works with redaction on, entries inside `dbTransaction` carry its ID as `correlationId`, and `db()` shows the table and statement in the console.
- **File history:** Reading logs while auto-save runs, an oversized record, a failing retention pass, or a umask of `002` no longer break history.
- **Restored settings:** Older settings snapshots keep tools, logging, and history enabled instead of turning them off.
- **Desktop keyboard navigation:** Arrow keys follow the rendered rows, including grouped HTTP transactions.
- **Route correlation:** A pop shares the correlation ID of the push it closes.
- **Layout inspector:** Taps no longer reach the app after a multi-touch, panel-entered modes survive unrelated key releases, the hovered outline follows scrolling content, and a new `theme` applies without remounting the inspector.
- **Performance overlay:** The overlay no longer forces left-to-right layout on right-to-left apps, and resetting before the first memory reading no longer throws.
- **Parked panel:** The panel parked at a screen edge no longer shows a lighter shape under its handle.
- **HTTP composer:** Closing during a request no longer throws, and repeated query keys survive edit-and-resend.
- **Plugins:** A host rebuild no longer re-runs a plugin's `onInit` and `onDispose`.
- **Idle errors:** Flutter errors reported while the app is idle are no longer held until something else triggers a frame.
- **BLoC correlation:** Several observers on one bloc keep their own correlation IDs, and completions past the pending limit no longer take another event's ID.
- **Pasted logs:** Load and paste errors are localized, and large pastes keep the configured processing policy.
- **Observer failures:** The warning about a failing observer respects `useConsoleLogs: false` and names the error type.

### Improvements

- **VM service extensions:** `ext.ispect.getSummary`, `getLogs`, `getLog`, and `getTrace` let DevTools, scripts, and AI agents read redacted log history and HTTP request traces from a running debug build. `ISpect.initialize` registers them; pure Dart apps call `ISpectServiceExtensions.register`.
- **AI package skills:** All nine packages include setup guidance for coding agents, and `ispect` and `ispectify` add a skill for reading logs from a running debug build, installable with `dart run skills@ get`.
- **Localization:** Settings, log viewer, desktop table, composer, JSON viewer, error screens, and log type descriptions are translated in every supported locale, with plural-aware counts.
- **Session history:** Loading and clearing failures show an error state with Retry instead of an empty list.
- **Less work per log:** Entries below the console level are skipped before rendering, with the check exposed as `ISpectBaseLogger.isEnabledFor`, and file history saves and redaction repeat less work, so network capture, database traces, and exports are faster.

### Deprecations

- **Scheduled for 8.0.0:** Unused helpers on BLoC and Riverpod settings, `DbLogKeys` and `DbTxnOps` constants, `ISpectDbTxn.runInTransactionZone`, `NetworkLoggerMixin.shouldProcess`, `RedactionService.redactExportString`, `InspectorMode.inspectAndCompare`, the `l10n` parameter of `ISpectToaster` toasts, and others; see `docs/DEPRECATIONS.md`.

## 7.0.0

### Breaking Changes

- **Floating panel:** The diagnostics panel is a floating window built on `draggable_panel` 4.1.0; `panelItems`, `panelButtons`, `ISpectTheme.panelTheme`, and `panelBuilder` take the new panel types. See `docs/DEPRECATIONS.md` for the symbol map.
- **Minimum SDK:** `ispect` requires Dart 3.8 and Flutter 3.35; `ispect_layout` requires Dart 3.8 and Flutter 3.32.
- **`JsonScreen`** is no longer a `const` constructor.
- **Custom log types:** Filter custom `ISpectLogData` subclasses by log key instead of `TypeFilter`.
- **Redaction and settings overrides:** Subclasses overriding the `RedactionService` export and header methods, or `copyWith`/`configure` on network, trace, BLoC, and Riverpod settings, must accept the new optional parameters.
- **Observer payloads:** Observers receive the redacted entry with exception, error, and stack trace as scrubbed text; `ISpect.run` error callbacks still receive the originals.
- **`WsDiagnosticsSink`:** `onSent` and `onReceived` gained an optional `messageId` parameter, which pairs a frame with its reply and implementers must declare.
- **Adapter error records:** http and Dio error responses store their payload under `error-data`, and the Dio error record no longer duplicates the request blob at top level.

### Behavioral Changes

- **Mobile log details:** Tap a log card to open its full details immediately; use the arrow to toggle the inline preview. HTTP cards open the response or error when available, with request/response switching inside the detail view.
- **Squircle surfaces:** Every ISpect surface, including bordered tiles, shares one corner shape; mobile log and network cards use a smaller radius that matches the search field, and tooltips use ISpect's own colors.
- **Panel resting state:** The panel is either parked at a screen edge or open, and parks whenever an ISpect screen opens. A caller-supplied `DraggablePanelController` keeps its own placement.
- **Readable diagnostics by default:** Exceptions, stack traces, ordinary URLs, SQL identifiers, correlation ids, route paths, and bounded `toJson()` snapshots stay readable after redaction; non-secret keys such as `cache_key` are no longer masked.
- **Capture mode:** `DiagnosticCaptureMode.balanced` is the default; choose `strict` when application `toJson()` and `toString()` must never run. The BLoC and Riverpod `compact` presets use strict capture.
- **Header capture:** `printRequestHeaders` and `printResponseHeaders` default to `true` and are captured after redaction; use `metadataOnly()` to opt out.
- **Lazy masking:** Payloads are masked when an entry is first read rather than when it is captured, so entries nobody inspects cost far less.
- **Throwing `Uri` values:** A custom `Uri` whose accessors throw is omitted from the log instead of failing capture.
- **Layout inspector precision:** Runtime measurements default to two decimal places; `decimalPlaces` still overrides.
- **Native exports:** Persistent exports use the application's private support directory.

### Security

- **Unified redaction:** `ISpectRedaction.configure(...)` controls masking across logging, adapters, observers, persistence, and exports, and custom `DiagnosticResourceLimits` apply everywhere.
- **Bounded diagnostic data:** Imports, exports, clipboard, cURL, observers, and stored logs are bounded and redacted by default; the `metadataOnly()` and `production()` network presets avoid application-defined formatters.
- **URL path tokens:** Provider tokens and JWTs in a URL path segment are masked in history, streams, and observers, not only in exports.
- **Cancel tokens:** Dio records whether a request carried a cancel token instead of the token object.
- **Composer URL allowlist:** The HTTP composer accepts only `http` and `https` URLs.

### Improvements

- **Diagnostics never break the host:** A throwing filter or an internal failure in Dio, http, WebSocket, or database capture becomes a warning instead of an exception.
- **Configurable budgets:** `ISpectLoggerOptions.captureMode`, `resourceLimits`, and `processingPolicy` persist through `ISpectSettingsState`, and the Settings sheet offers one-tap Capture, Resource, and Processing profiles.
- **Runtime reconfiguration:** Dio and http can change capture settings at runtime, and lowering `maxHistoryItems` trims the retained entries.
- **Faster hot paths:** Excluded log keys and logs with no consumer skip capture, and the log list and layout inspector redraw less often.
- **Larger diagnostic handoff:** Larger payload, record, and export budgets; exports report actual and truncated counts, and imports report skipped records.
- **Clearer network cards:** Larger body previews with explicit truncation cues, and header names stay visible with redacted values behind a compact disclosure.
- **Panel header:** The open panel shows the `pageTitle` with a close control, and every action tile shows a localized caption.
- **Filter sheet height:** On phones the filter sheet opens as tall as its content, so every log type is visible without dragging; past 85% of the screen it scrolls instead.
- **Layout inspector coverage:** Selecting `Padding`, `ConstrainedBox`, `SizedBox`, `Align`, or `Center` shows their insets, constraints, and alignment, and `ShapeDecoration` surfaces its color, shape, radius, shadows, and gradient.

### Bug Fixes

- **Desktop HTTP selection:** Selecting a grouped transaction defaults to its response or error, falling back to the request while pending.
- **Desktop HTTP rows:** Hover actions keep a compact, stable row height without shifting neighboring logs.
- **Log action titles:** Actions headers preserve names such as HTTP Request and BLoC Create, including custom display titles.
- **Grouped log actions:** Long-press a grouped HTTP card to open Actions. Expand/collapse buttons now use the same styling as Actions.
- **Typography inspection:** Text size, line height, letter spacing, and word spacing preserve hundredths, so `0.25` no longer shows as `0.3`.
- **Layout inspection:** Corrected RTL radii, fitted-box sizing, transformed padding and pivots, center-sliced image fit, color filters, flex/stack parent data, and missing clip or directional fields.
- **Layout inspector in release:** Render-tree copy, `ClipRSuperellipse` and RTL `ClipRRect` radii, `Image.memory` labels, and blur, matrix, and composed image filters now match debug builds.
- **Layout inspector on Flutter 3.40+:** Inspecting a widget under a `BackdropFilter` built with `filterConfig` no longer breaks the panel, and a disabled `BackdropFilter` is labeled as such.
- **Apple file history:** Rolling history now initializes in iOS and macOS cache sandboxes.
- **Linux exports:** Saving and sharing logs on Linux no longer fails with an unsafe-permissions error, and shared export folders stay private to the current user.
- **Concurrent diagnostics:** Fixed BLoC event correlation and stale asynchronous log-viewer updates.
- **Lifecycle:** Shutdown and forced reinitialization clean up logger state consistently, including on failure.
- **Host error callbacks:** Flutter, platform, and zoned callbacks keep receiving the original error and stack trace.
- **HTTP replay:** Malformed form data and sender failures no longer leave the composer broken.
- **Query parameters:** Dio and http request URLs include redacted query parameters in console, grouped, and ungrouped views.
- **Settings validation:** Invalid persisted capacities and inspector clipboard limits are rejected in release builds.
- **Base64 detection:** Ordinary sentences are no longer replaced with a `[base64 ~NB]` placeholder.
- **Named BLoC and Riverpod diagnostics:** Balanced capture reports the concrete class, such as `AuthCubit` or `counterProvider`, and drops the duplicated `[bloc]` prefix.
- **Database console lines:** Traces name the table, show normalized SQL, and carry affected rows, item counts, size, and cache hits.
- **Log type filters:** Toggles survive reopening the settings sheet, `Select All` and `Deselect All` take effect, custom log types are no longer suppressed, and disabling a type removes its entries from the viewer, chips, and counters immediately.
- **Relative timestamps:** The `Relative time` toggle applies to mobile log cards and grouped HTTP rows.
- **Grouped HTTP logs under filters:** Selecting `http-request`, `http-response`, or `http-error` in the filter sheet keeps HTTP logs grouped, and a transaction card stays whole when only one of its entries matches the active filter or search.
- **Documentation:** Fixed the documented `ispectify_db` defaults for `attachStackOnError` and `sampleRate`, and removed the never-emitted `db-slow-query` entry.

### Deprecations

- **Scheduled for 8.0.0:** `RedactionService.redactTarget`, `redactWithStats`, `redactHeadersWithStats`, `ISpectLogData.header`, and the `static redact(...)` helpers on BLoC and Riverpod data classes; see `docs/DEPRECATIONS.md`.

### CI

- **Pinned Flutter baseline:** Required jobs run on Flutter 3.35.7, `ispect_layout` is also checked on its 3.32.6 floor, and the latest stable channel is an advisory signal.
- **Production safety:** Every package verifies its APIs stay inert without `ISPECT_ENABLED`, and release AOT builds confirm ISpect code is stripped when the flag is omitted.
- **Release checks:** Pull requests validate versions, generated READMEs, `llms.txt`, and the web viewer lockfile with the Dart release tooling.

## 6.1.7

### Bug Fixes

- **JSON Lines export:** Logs containing client-specific objects in nested diagnostic metadata are now exported without losing the original log fields.

## 6.1.6

### Security

- **Redaction coverage:** Trace and database error strings, URL fragments, and numeric JSON fields are now redacted, and the default sensitive-key set covers `session`, `passphrase`, `credential(s)`, and `pincode`.
- **Fail-closed defaults:** Depth-limited key redaction, filtered log file export, and JSON-tree value copy now redact by default instead of passing data through unredacted.

## 6.1.4

### Bug Fixes

- **Log detail panel:** Opening a log from search results now preserves the focused match and list position.
- **Log search navigation:** Previous/next match arrows now scroll to the correct card when HTTP request and response logs are grouped into transactions.
- **Web/WASM log files:** Browser Blob validation now behaves consistently in JavaScript and WebAssembly builds.
- **Web log imports:** Malformed structured text is no longer misclassified as JSON, and file stream failures stop processing without a second success callback.

### Code Quality

- **Deprecation schedule:** Compatibility APIs retained in 6.x now have a consistent `7.0.0` removal target and migration inventory.

### CI

- **Package gates:** `ispectify_riverpod` and the web logs viewer now run analyzer and test coverage checks in CI.

## 6.1.3

### Improvements

- **High-volume profiling:** The benchmark now exercises the real ISpect logger and log viewer, with isolated filters-off/on frame summaries and recorded display metadata.

## 6.1.2

### Bug Fixes

- **JSON log sharing:** Sharing all logs no longer fails when diagnostic metadata contains values such as `Duration`, `Uri`, enums, or client-specific objects.

## 6.1.1

### Improvements

- **Published benchmark results:** CI-generated AOT hot-path and Android release-footprint metrics are now linked from the performance guide; physical-device startup and frame profiling remain explicitly documented as pending measurements.
- **Faster onboarding:** the README now opens with a copy-paste Flutter setup, an integration package selector, and a documented `ispectify` logger-only path.
- **Focused examples:** the `ispect` showcase now has separate network, WebSocket, database, BLoC, Riverpod, and routing targets; BLoC and Riverpod also include standalone pure-Dart examples.
- **Architecture walkthroughs:** new integration guidance shows where ISpect fits in Clean Architecture, BLoC, Riverpod, and Navigator-based routing.
- **Database setup guidance:** the database guide now passes `ISpectDbConfig` directly to traced calls, matching the public API.

## 6.1.0

### Security

- **URL fragment redaction:** sensitive values in a URL fragment - such as the OAuth `#access_token=…` redirect - are now masked in logs, error messages, and exports.
- **Export credential scrubbing:** URL credentials and `Bearer`/`Basic`/`Token` values are now stripped from text, Markdown, CSV, and JSON Lines exports even when no redaction keys are supplied.
- **Trace `value` redacted by default:** the `value` captured by `trace` and its async/sync/stream variants is now redacted alongside `meta` and `target`; opt out with `ISpectTraceConfig(redact: false)`.
- **Wider export redaction:** CSV targets, exported stack traces, and the JSON Lines fallback are now redacted, and a failed JSON encode surfaces the error instead of being dropped.
- **Network redaction fails closed:** redacted network payloads never fall back to raw data when a value can't be processed.

### Bug Fixes

- **WebAssembly compatibility:** opt-in rolling file history no longer
  prevents Web/WASM builds.
- **Web-safe log IDs:** log entry IDs stay correctly time-sortable on web builds.
- **`copyWith` keeps identity:** `ISpectLogData.copyWith`/`copy` preserve the original `id` so copies compare equal and de-duplicate correctly; pass `id:` for a new one.
- **Observer recursion:** a log emitted synchronously from inside an observer is dropped instead of recursing.
- **WebSocket log keys:** `wsSend`/`wsReceive` always use `ws-sent`/`ws-received` - and error frames `ws-error` - regardless of the operation name.
- **Request ID collisions:** network request IDs no longer collide between separate app runs started close together.

### Improvements

- **Rolling file history:** opt-in `RollingFileLogHistory` persists redacted daily JSON Lines with bounded retention, archive support, and legacy 4.x daily-file compatibility.
- **`meta` on `graphqlTrace` and `sse`:** both now accept an optional `meta` map, matching the other trace helpers.
- **Consistent projection warnings:** a throwing `projectResult`/`projectEvent` is logged as a warning across all trace variants instead of being silently dropped in streams.
- **Private keys in lists:** internal `_`-prefixed keys nested inside list elements are now stripped from exports.

## 6.0.7

### Improvements

- **Kurdish localization:** ISpect's UI is now translated into Sorani (`ckb`) and Kurmanji (`ku`); both resolve automatically through `ISpectLocalization.supportedLocales`. Apps that display ISpect in these locales own their Material/Cupertino delegates, as with every other locale.  
  Thanks [@RekanAnwar](https://github.com/RekanAnwar)

## 6.0.5

### Improvements

- **`dart:developer` console output:** Opt into DevTools-native structured logging with `ISpectBaseLogger(output: developerLogOutput)` - each entry becomes one `log()` call (boxed output stays intact) with the log level mapped through. The default `print`/console output is unchanged ([#85](https://github.com/yelmuratoff/ispect/issues/85)).

## 6.0.4

### Improvements

- **Pretty/boxed console logs:** Opt into framed, visually-separated console output via `ConsoleSettings(formatter: const BoxedLogEntryFormatter())`, or supply any custom `ILogEntryFormatter`. The compact default is unchanged ([#85](https://github.com/yelmuratoff/ispect/issues/85)).

## 6.0.3

### Bug Fixes

- **WebAssembly (WASM) support:** `ispect` is WASM-ready and supports all six platforms (Android, iOS, web, Windows, macOS, Linux). `flutter build web --wasm` now succeeds; log export uses the browser download on web and WASM, and the native filesystem on other platforms.

## 6.0.2

### Security

- **Redaction hardened across capture and export:** Sensitive keys are matched more broadly (camelCase and whitespace-trimmed forms), the default sensitive-key set is broadened, and credential/PII values are fully masked. Redaction now fails closed - a payload that can't be processed is masked rather than passed through.
- **Diagnostics redacted everywhere they leave the app:** Network URLs (including in generated cURL), database values and error messages, BLoC/Riverpod console output, navigation route arguments, and every export path (JSON, text, Markdown, file share, and clipboard copy) are redacted by default.
- **One-switch redaction control:** A single source of truth turns redaction on or off everywhere at once - `ISpectRedaction.enabled = false` (or `ISpect.run(redactionEnabled: false)`) disables masking across network, database, BLoC/Riverpod, navigation, and all export paths. On by default; disabling is a deliberate opt-out.
- **Inert in production builds:** When ISpect is compiled out (`ISPECT_ENABLED` omitted), observers stay silent and the global logger retains no history and writes nothing to the console, so diagnostics don't accumulate in release builds.

## 6.0.0

### Improvements

- **Owned dark theme by default:** ISpect now ships its own flat dark design across all surfaces - logs, JSON viewer, composer, sheets, inspector, and the performance overlay - independent of the host app, with a paired light variant. Choose the mode via `ISpectTheme.themeMode`, or set `ISpectTheme.useHostColors: true` to inherit the host `ColorScheme` as before.
- **Squircle surfaces:** Cards, buttons, fields, sheets, tiles, and the inspector overlay use continuous (squircle) corners for a smoother, more cohesive look.
- **`ispectify_riverpod`:** New package - `ISpectRiverpodObserver` logs provider lifecycle under `riverpod-*` keys (closes [#80](https://github.com/yelmuratoff/ispect/issues/80)).
- **Provider-agnostic `ispectify_ws`:** WebSocket diagnostics now log any client (`ws`, `socket_io_client`, and `web_socket_channel` adapters ship in the example), plus a new `ws-state` log type for connection lifecycle.
- **HTTP composer (mini-Postman):** Replay a captured request or compose a new one and send it through your own client via `ISpect.registerSender(...)`; the result lands back in the network logs. Redacted values are never resent.
- **Compact network URLs:** Collapsed transactions show only the path and query; the full URL stays in the expanded view. On by default, toggle in Settings.
- **Clearer network cards:** Per-method colored badges, a status-colored accent bar, de-duplicated expanded sections, and higher-contrast rows.
- **Richer widget inspector:** Property chips for composite values (offset, border, gradient, shadow), image/SVG source and decode details, correct selection boxes for rotated and skewed widgets, and grouped `RichText` spans.
- **`ISpectPerformanceOverlay` rebuilt:** Cross-platform (web + desktop) overlay with UI/raster/total bars, FPS, avg/p99 and jank stats, plus an opt-in `enableJankLogging` callback for severe frames.
- **Draggable panel 3.0.0:** More reliable hide/reveal and a content-sized adaptive layout; customize it fully via `ISpectOptions.panelBuilder`.
- **Export metadata:** `ISpectOptions.metadataProvider` embeds app/device details into exported and shared logs via the typed `ISpectMetadata` (host-supplied and not redacted - keep secrets and PII out).

### Behavioral Changes

- **BLoC observer keys:** Granular `bloc-event`, `bloc-transition`, `bloc-state`, `bloc-create`, `bloc-close`, `bloc-done`, `bloc-error` replace `state-change` / `state-error`, and `meta` keys are now kebab-case (`BlocJsonKeys.*`). Update any filters keyed on the old names.
- **Fuller payloads by default:** BLoC and Riverpod now log full event/state values instead of only the runtime type (`int → int` becomes `0 → 1`). Use `ISpectRiverpodSettings.compact`, or set BLoC's `printEventFullData` / `printStateFullData` to `false`, when state may carry PII. The old `ISpectBlocSettings.verbose` now matches the default and is deprecated.
- **`ISpect.run` uncaught-error hook:** Typed `onUncaughtError(Object error, StackTrace? stack)` replaces `onUncaughtErrors(List<dynamic>)`.
- **`ispectify_ws` drops the `ws` dependency:** Copy the adapter from the package example and add `ws` to your app; `ISpectWSInterceptorSettings` and the `ws-sent` / `ws-received` / `ws-error` keys are unchanged.

### Bug Fixes

- **Typed request bodies:** DTOs (e.g. Retrofit / `json_serializable` models) now render as their JSON shape instead of `Instance of ...` in `ispectify_dio` and `ispectify_ws` logs, with redaction reaching their nested fields.
- **`ispectify_dio`:** Responses no longer stay stuck on "Pending" when a downstream interceptor rewrites the request via `copyWith`.
- **Reliable error capture:** Flutter, platform, and zoned errors now report the original thrown object and stack trace, and `ISpect.run`'s `onInit` / `onInitialized` run inside the guarded zone so binding-setup errors are no longer dropped.
- **Navigation logging:** A page opened from under a modal (e.g. pushed from a bottom sheet) is logged as a page transition again instead of being dropped.
- **Logs screen reactivity:** "Clear history" empties the list immediately, and view-controller history changes refresh the UI without a new log emission.
- **Network status code shown again:** Grouped transactions display the response status-code chip (it was read from the wrong metadata key).
- **Color picker accuracy:** The sampled colour now matches the pixel under the crosshair, reports the true colour for translucent and anti-aliased pixels, and no longer drifts to a neighbour when you lift your finger.

### Code Quality

- **Sealed core classes:** Several data and utility classes (`LogDetails`, `RedactionResult`, `CurlUtils`, `JsonTruncator`, `NetworkPayloadSanitizer`, and others) are now `final` / `abstract final`. `RedactionService`, `ISpectErrorHandler`, `NetworkTransaction`, and the two log formatters stay open for subclassing.

## 5.0.4

### Added

- **Layout inspector breadcrumb:** The selected widget's hit-test ancestor chain (Row, Column, Stack, Padding, SizedBox, Align, and other meaningful render objects) is now surfaced as horizontally scrollable chips under the panel title. Tap any chip to re-target the inspector without re-tapping the screen.

### Improvements

- **Breadcrumb navigation:** Auto-scrolls the selected chip into view on every selection change, and uses clamping scroll physics so the list never overscrolls or bounces.

### Bug Fixes

- **Layout inspector - icon selection inside chips:** Material `ActionChip`, `Chip`, `FilterChip`, and `InputChip` previously routed every tap to the label slot, hiding the avatar `Icon` from the inspector path. Tapping the avatar now correctly selects it.

## 5.0.3

### Added

- The log viewer app bar now surfaces aggregate log statistics and a filter count badge, so active filters and totals are visible without opening the filter sheet.
- The JSON viewer breadcrumb bar auto-scrolls to the end as you drill in, keeping the current path segment in view on deep structures.

### Improvements

- The JSON viewer's path navigation got a visual refresh: updated segment colors, tighter spacing, and tap-to-jump segments. The breadcrumb bar moved to its own file for easier reuse.
- App bar leading icons gained consistent padding and dynamic width so action targets stay tappable across varied layouts.

### Fixed

- `ISpectSettingsState.toJson()` no longer throws when `disabled_log_types` is non-empty. `toMap()` now returns a `List<String>` for that field instead of an unmodifiable `Set`.

## 5.0.0

### Breaking Changes

- **Unified `trace()` pipeline:** All logging now flows through one structured pipeline with consistent correlation across every layer.
- **Flattened log data:** The old inheritance-based types are gone - typed subclasses (`NetworkRequestLog`, `DioResponseLog`, `BlocLifecycleLog`, …) are replaced by a metadata-driven `ISpectLogData`, with field accessors like `isNetwork` and `httpStatusCode` moved into extensions. See the migration guide below.
- **`ISpectLogType` is now a `final class`** (no longer an enum): `ISpectLogType.values` becomes `ISpectLogType.builtIn` and exhaustive switches no longer apply, but custom types are first-class - write `const ISpectLogType('my-key', category: 'firebase')` directly.
- **`ISpectLogData.id` is now a 26-character ULID** instead of a per-isolate int - globally unique, lexicographically sortable, and JSON round-trippable. Equality uses the id alone, which fixes deduplication of persisted history.

### Added

- **`ispect_layout`:** New standalone visual layout inspector - tap any widget to read its size, constraints, padding, decoration, text styles, transform, and clip shape, or compare two widgets for the pixel gap. Forked from [`inspector`](https://github.com/kekland/inspector) with expanded render-object coverage.
- **Plugin architecture for the panel:** Lifecycle hooks, custom screens, and action items, with `SafePluginScreen` and a global `ErrorWidget` override keeping third-party plugin failures from taking down the host UI.
- **Custom `ISpectLogType` instances** with their own category, title, color, and icon, safely merged with the built-in entries.
- **Database interceptor cookbook:** Drop-in interceptors and runnable examples for Hive, Isar, Drift, Sembast, ObjectBox, Realm, Firestore, Sqflite, SharedPreferences, GetStorage, and FlutterSecureStorage in `packages/ispectify_db/example`.

### Improvements

- **New trace API:** `trace()`, `traceAsync()`, `traceSync()`, and `traceTransaction()` for correlated logging, plus domain extensions (`authTrace()`, `storageTrace()`, `push()`, `analyticsEvent()`, `paymentTrace()`, `grpcTrace()`).
- **Log exporter:** Writes JSON Lines, plain text, Markdown, and CSV with built-in redaction; pluggable formatters give human-readable and JSON Lines output with ISO-8601 timestamps.
- **Logs screen overhaul:** Resizable desktop split view with keyboard navigation, chip-based search and filtering with category grouping, correlation/transaction-ID filters, expandable network transaction cards with status and duration, live tail with new-log indicators and relative time, 21 new log-type icons, and a JSON viewer with array support and async search.
- **Inspector controls:** Multi-key shortcuts, `initialPanelExpanded`, configurable `decimalPlaces`, smart panel positioning, shape-border and border-radius extraction, and globally-transformed hit testing.
- **Picker & zoom bar:** A floating Cancel/Confirm bar with zoom controls and a live hex preview chip (tap to copy), on-screen-aware hex placement, auto re-snapshot on surface resize, and the restored outside-stroke disc look.
- **`consoleMessage` parameter** on trace, network, WebSocket, and BLoC logs tailors IDE console output without touching structured metadata.
- **Lazy `ISpect.logger`:** Constructed on demand, with a developer warning when used before `ISpect.run`.
- **Wider redaction:** cURL commands and opt-in clipboard redaction now go through `RedactionService`, with optional redaction statistics for data and header operations.
- **Correlation index:** O(1) request/response/error lookup, removing scan-time matching on large histories.
- **Database tracing:** `DbSqlDigest` for normalized SQL grouping, `DbMessageFormatter` for consistent log construction, and new `sizeBytes` and `cacheHit` fields.
- **Accessibility:** Semantic labels on log cards and transactions, 36dp minimum touch targets, and tooltips on app-bar navigation, search, and filter.
- **Faster triage:** Expanded cards show a one-line metadata strip (id, trace source, operation/target, duration, exception type), and the action-sheet header shows the log type's description.

### Behavioral Changes

- **Network redaction on by default:** All network interceptors redact PII out of the box, using an expanded sensitive-key set.
- **`ISpectBlocObserver`** now auto-correlates events, transitions, and changes.
- **Auto-wired navigator observer:** `ISpectNavigatorObserver.observers()` publishes the installed observer in `ISpectNavigatorObserver.current`, and `ISpectBuilder.wrap` falls back to it - the quick-start no longer needs the same observer shared between `MaterialApp.navigatorObservers` and `ISpectOptions.observer`. An explicit `ISpectOptions.observer` still wins.
- **Tips dialog** moved from an automatic popup to a dedicated app-bar icon.

### Deprecations

- **`ISpectScopeController.of(context)`** → use `ISpect.read(context)`. The old method stays as a forwarder and will be removed in 6.0.0.
- **Per-callback network filters** (`requestFilter`, `responseFilter`, `errorFilter`) on `ispectify_dio`, `ispectify_http`, and `ispectify_ws` → use the new composable filter chain. Existing callbacks keep working as forwarders and will be removed in 6.0.0.
- **`ISpectBuilder(...)` constructor** → use `ISpectBuilder.wrap(...)`, which short-circuits before building when `kISpectEnabled` is false (preserving tree-shaking). The constructor will be made private in a stable 5.x release.
- **`ISpectLocalizations.delegates(...)`** → use `ISpectLocalizations.delegate(...)`, which returns only ISpect's delegate and leaves the `Global*Localizations` to the host. The legacy method works as a forwarder during 5.x and will be removed in 6.0.0.

### Bug Fixes

- **Async-gap context safety:** Fixed "deactivated widget's ancestor" errors in `ISpectToaster` and clipboard operations by handling `BuildContext` correctly across async gaps.
- **Stability:** Resolved memory leaks in UI components and made JSON parsing more robust on large datasets.
- **Export hardening:** Added CSV-injection protection in exports and a clipboard size cap.
- **Inspector hit testing:** Now uses Flutter's native pipeline and clamps overlay rects to screen bounds, so taps no longer surface widgets from routes beneath the active one (non-opaque pages, dialogs, modal sheets) or from `Offstage` / `IgnorePointer` subtrees, and selection stays on-screen.
- **Icon glyph rendering:** A `RenderParagraph` actually showing an icon font now displays the glyph and its `U+XXXX` code point under an `ICON` section instead of unreadable tofu.
- **Release-safe inspector:** `describeIdentity` and other diagnostic-only formatters were replaced with release-safe equivalents, so the layout inspector no longer throws or leaks debug data in profile and release builds.
- **JSON viewer state:** `JsonScreen.didUpdateWidget` compares the data's `id`, so the viewer no longer rebuilds its tree and discards expansion state when the parent supplies an equal map.

### CI/Tests

- **Tests & CI:** Refactored the suite for the trace-based architecture with JSON and multipart redaction validation, added widget tests (`ISpectAppBar`, `EmptyLogsWidget`, `LogCard`, `ISpectBuilder`) and BLoC/Dio/HTTP pipeline integration tests, and wired up Codecov with a Flutter version matrix.

### Migration Guide

```dart
// BEFORE (v4.x): Pattern matching on typed subclasses
if (log is NetworkRequestLog) {
  print(log.method);
  print(log.url);
}

// AFTER (v5.0): Use ISpectLogDataX convenience getters
import 'package:ispectify/ispectify.dart';
if (log.isNetwork) {
  print(log.traceOperation);  // HTTP method
  print(log.traceTarget);     // URL
  print(log.httpStatusCode);  // from traceMeta
}

// NEW: Trace API for custom operations
logger.traceAsync(
  category: authCategory,
  source: 'firebase',
  operation: 'signIn',
  run: () => auth.signIn(email, password),
);

// NEW: Domain extensions
logger.push(source: 'fcm', operation: 'received', messageId: id);
logger.analyticsEvent(source: 'firebase', event: 'purchase');
```

## 4.7.4

### Changes

- Removed explicit button styling from action sheet buttons to leverage theme defaults.

## 4.7.3

### Changes

- **JSON Truncation Limit:** Bump default JSON truncation limits for maximum depth, string length, and iterable size.

## 4.7.2

### Improvements

- **Web & WASM Compatibility:** Decoupled `dart:io` dependencies from core file utilities to ensure the `ispect` package works flawlessly on the Web and WASM targets. Native functionality remains unchanged.

## 4.7.1

### Changes

- **`ispectify`:** `time`, `error`, `stackTrace`, and `level` metadata are now passed through to native platform logs (`developer.log`) for better debugging and crash reporting.

## 4.7.0

### Breaking Changes

- **ISpect is now disabled by default.** For production safety and tree-shaking, ISpect is no longer compiled into builds unless you opt in with `--dart-define=ISPECT_ENABLED=true`. Without the flag, all ISpect logic, UI, and logging is removed from the binary at compile time, verified to tree-shake away in production builds.

### New Features

- **Zero-conditional API:** Factory methods handle the `kISpectEnabled` check internally - no `if/else` in your code. `ISpectBuilder.wrap()` returns the child when disabled, `ISpectNavigatorObserver.observers()` returns an empty list, and `ISpectLocalizations.delegates()` returns the base delegates.

  ```dart
  MaterialApp(
    localizationsDelegates: ISpectLocalizations.delegates(),
    navigatorObservers: ISpectNavigatorObserver.observers(),
    builder: (_, child) => ISpectBuilder.wrap(child: child!),
  );
  ```

- **Customizable observer:** `ISpectNavigatorObserver.observers()` also accepts a pre-configured `observer` plus `additional` observers.

### Migration

**Before (conditional):**

```dart
navigatorObservers: kISpectEnabled ? [ISpectNavigatorObserver()] : [],
builder: (_, child) {
  if (kISpectEnabled) return ISpectBuilder(...);
  return child!;
},
```

**After (zero-conditional):**

```dart
navigatorObservers: ISpectNavigatorObserver.observers(),
builder: (_, child) => ISpectBuilder.wrap(child: child!),
```

## 4.6.0

### Breaking Changes

- **API renaming:** `logCustom()` → `logData()`, `ISpectify` → `ISpectLogger`, `ISpectifyLogger` → `ISpectBaseLogger`, `ISpectifyFlutter` → `ISpectFlutter`.
- **`ISpectTheme` changes:** Log-type filtering moved to a `disabledLogTypes` set, light/dark colors unified under `ISpectDynamicColor(light:, dark:)`, and `logDescriptions` now takes a `Map<String, String>` for overriding default descriptions.

  ```dart
  ISpectTheme(
    disabledLogTypes: {'riverpod-add', 'riverpod-update'},
    background: ISpectDynamicColor(light: Colors.white, dark: Colors.black),
    logDescriptions: {'error': 'Critical application errors'},
  );
  ```

### New Features

- **Interceptor config:** Fluent API builders for interceptor settings and support for multiple observers.
- **Logging:** `additionalData` via a centralized `LogFactory`, proper `ISpectLogger` disposal, and full localization of BLoC error and provider-activity logs.
- **Persistent settings:** Log preferences are saved between sessions, with improved log-type filtering controls.
- **Strategy-based redaction:** Configure `RedactionService` with composite, key, and pattern strategies.
- **Platform abstraction:** File operations work across all supported targets via platform-aware directory handling.

### Improvements

- **Faster filtering:** Debounced log-filter updates, fixed-size lists for rendering, and cached contrast lookups in the JSON viewer.
- **Architecture:** Unified interceptor API across HTTP and WebSocket, `ISpectViewController` split into dedicated `FilterManager` / `SettingsManager` and explicit import/export services, a `PlatformOutput` output abstraction, and sealed models (`FileProcessingResult` and related) for type-safe error handling.

### Bug Fixes

- **Type safety:** Stronger typing across HTTP/Dio interceptors and the JSON selector, with unmodifiable cache views.
- **Memory:** Fixed widget memory leaks, object-pool lifecycle issues, and circular dependencies in the service graph.
- **Case-insensitive redaction:** Redaction now matches keys regardless of case.

## 4.4.7

### Added

- Web Live Demo link to README.md

### Changes

- Other minor updates and improvements.

## 4.4.6

### Changes

- Removed hard dependency on `share_plus` by introducing configurable share callbacks; all share flows now rely on `ISpectOptions.onShare`.
- Removed `open_filex` usage in favor of an optional `ISpectOptions.onOpenFile` callback.
- Conditionally render share/open actions across UI so buttons disappear when callbacks are not supplied.
- Eliminated external `provider`, `device_info_plus`, and `package_info_plus` dependencies; JSON explorer now ships with an internal selector.
- Feedback builder and `ispect_jira` package removed to streamline core functionality.
- Updated descriptions of log tags in the info bottom sheet for clarity and consistency.

### Added

- New `ISpectShareRequest`, `ISpectShareCallback`, and `ISpectOpenFileCallback` contracts to keep integrations package-free.
- Added `bloc-done` event logging to `ispectify_bloc` for comprehensive BLoC lifecycle tracking.
- Added `SuperSliverList` support in JSON/logs viewer for improved performance with large datasets.

## 4.4.2

### Added

- Added optional paramater `context` to `ISpectOptions`. This context is used to open `ISpect` screen.

## 4.4.1

### Changes

- `observer` parameter moved from `ISpectBuilder` to `ISpectOptions` for better consistency and usability.

## 4.4.0

### Added

- New package `ispectify_db`: lightweight database logging with tracing and transaction markers.
- cURL command copy functionality for HTTP logs in the log card, supporting both Dio and HTTP interceptors.

### Enhancements

- Stronger and more consistent redaction across HTTP/Dio/WS (incl. Base64/Base64URL, Unicode-friendly); versions synced across packages.

### Fixed

- ispectify_http: use `responseBody` in logs; separate request/response data; preserve non-Map error payloads; redact multipart fields/files (filenames masked).
- ispectify_dio: redact `FormData` in request/response (filenames masked); mark error logs with `LogLevel.error`.
- ispectify_ws: mark error logs with `LogLevel.error`.
- ispectify_db: no commit after rollback; correct log levels; safer `additionalData.value`.
- core: fix `_handleLog` constructor argument order.

### Tests

- HTTP: response body usage, array error payloads, multipart redaction.
- DB: rollback emits no commit; error/success log level assertions.

## 4.3.6

- Documentation updates

## 4.3.4

### Improvements

- **JSON viewer refactor:** Replaced the monolithic JSON-viewer services with specialized, instance-based search/cache/node services and an object pool for better performance on large JSON. Existing widget APIs stay backward-compatible.

### Fixed

- Resolved memory leaks in cache management and circular dependencies in service initialization.

## 4.3.2

### Added

- Optional redaction toggle in settings (enabled by default):
  - `ISpectDioInterceptorSettings.enableRedaction`
  - `ISpectHttpInterceptorSettings.enableRedaction`
  - `ISpectWSInterceptorSettings.enableRedaction`
- Redactor-aware serialization for network data models:
  - `ispectify_dio`: `DioRequestData.toJson`, `DioResponseData.toJson`, `DioErrorData.toJson` now accept an optional `RedactionService` and (when provided) redact headers, data, and metadata. Per-call `ignoredValues`/`ignoredKeys` supported.
  - `ispectify_http`: `HttpRequestData.toJson`, `HttpResponseData.toJson` updated similarly; redaction applied when a redactor is passed.

### Enhancements

- Apply centralized sensitive-data redaction consistently before logging and when serializing `additionalData` across `dio`/`http`/`ws` interceptors. Interceptors pass their redactor into model `toJson(...)` calls when redaction is enabled.
- `ispectify_dio`:
  - Request/response/error logs redact request headers/body, response headers/body, and common metadata (`query-parameters`, `extra`). `FormData` bodies are represented with a safe placeholder.
- `ispectify_http`:
  - Request/response logs redact headers and (when parsable) JSON/string bodies; multipart request details are preserved in shape while avoiding sensitive content.
- `ispectify_ws`:
  - Interceptor respects the redaction toggle and redacts sent/received payloads when enabled.

### Fixed

- Preserve response headers shape while redacting in `ispectify_dio` (`Map<String, List<String>>`) to avoid type/cast issues.

### Updates

- Update `draggable_panel` dependency to version 1.2.0. See what's changed in `draggable_panel`: https://pub.dev/packages/draggable_panel/changelog

## 4.3.0

### Added:

- Add `LogsJsonService` for structured `JSON` export/import of logs and integrate sharing/import features into `ISpectViewController` and UI.
- Implement `DailyFileLogHistory` for file-based log persistence with daily sessions and provide related screens for browsing and sharing sessions.
- Added `File Viewer` to settings sheet in `ISpect` screen to view and manage log files.
- `ispectify_ws` package for WebSocket _(ws package)_ logging with `ISpect` integration.

### Enhancements:

- Extend `ISpectFlutter.init` to accept custom `ILogHistory` instances and disable default print logging.
- Refactor file handlers _(web and native)_ to support configurable file types and `JSON` output.
- Make settings and info callback parameters optional in the app bar and conditionally render related UI.
- Add ability to open log files directly from the `ISpect` screen.

### Changes:

- Rename `ISpectLoggerDioLogger` to `ISpectDioInterceptor` for clarity and consistency with other interceptors
- Rename `ISpectLoggerHttpLogger` to `ISpectHttpInterceptor` and adjust its usage in the example project
- Rename `ISpectLoggerBlocObserver` to `ISpectBLocObserver` for consistency
- Rename `iSpectify` to `logger` and update related classes and documentation for consistency

## Draggable Panel

- Added: Position change listener API in `DraggablePanelController` (`addPositionListener` / `removePositionListener`).
- Added: Public `dockBoundary` getter for consistent boundary logic across widget and controller.
- Changed: `toggle()` now respects current `panelState` (not `initialPanelState`). Auto-toggle on mount removed to preserve user state. Initial position is clamped and (when starting closed) docked to the nearest edge.
- Fixed: Panel no longer resets to default after visibility toggles; duplicate position callbacks removed; unified docking logic.
- Performance: Batched x/y updates during drag via `setPosition(x, y)`; reduced redundant notifications and rebuilds; lifecycle safety (mounted checks) and controller rewire in `didUpdateWidget`.

## 4.2.0

### Added:

- Introduce navigation flow feature to visualize app route transitions.
- Ability to share log with the applied filters in the `ISpect` screen.

### Enhancements:

- Extend `ISpectNavigatorObserver` to buffer `RouteTransition` objects with unique IDs, timestamps, and structured logging using a `TransitionType` `enum`.
- Add `RouteTransition` data model, `List` extensions, and `routeName`/`routeType` extensions for richer route `metadata`.
- Improve `ISpectOptions` equality and `toString` implementations with `DeepCollectionEquality`.
- Toggle default `isLogModals` behavior to `false` for finer logging control.

## 4.1.9

### Changes:

- Replaced `LogScreen` with a generalized `ISpectJsonScreen`, which now accepts a `Map<String, dynamic>` `JSON` input directly instead of extracting it from an object.
- Refactored and migrated the `Color` to `hex` string conversion utility.
- Performed minor improvements and code cleanups.

## 4.1.7

### Changes:

- Minor updates and improvements.

## 4.1.6

### Changes:

- `ISpectPanelItem` -> `DraggablePanelItem`; `ISpectPanelButtonItem` -> `DraggablePanelButtonItem`.
- Added tooltip snackbar when long press on the panel buttons and items.
  Just add `description` field to the `DraggablePanelItem` or `DraggablePanelButtonItem` to show the tooltip.

## 4.1.5

### Enhancements:

- Refactor `InspectorState` to modularize main child, overlay builders, and zoom state handling
- Expose new zoom configuration constants and helper methods in `InspectorState` for enhanced zoom and overlay management

### Changes:

- Revise `README` instructions across all packages to showcase new initialization patterns _(e.g. ISpectFlutter.init, `ISpectJiraClient.initialize`)_
- Rename `ISpectLoggerActionItem` to `ISpectActionItem` and update references in docs and examples
- Add `ISpectPanelItem` and `ISpectPanelButtonItem` models and corresponding usage samples. `Records` -> `Models`
- Refresh quick start and advanced feature code snippets to illustrate updated APIs and options
- Unify headings _(Basic Setup, Custom Issue Creation, etc.)_ and standardize sample app flows

## 4.1.4

### Enhancements:

- Optimize `JSON` truncator to avoid expensive length calls, use correct recursion depth, and handle truncations efficiently
- Extend filter search to include map keys, prevent circular loops, and streamline filter combination logic
- Refine dotted separator painter to distribute dots evenly within container bounds

### CI:

- Upgrade `actions/checkout` to v4 with full fetch depth
- Harden validate_versions workflow with strict error handling, `version.config` and `VERSION` checks
- Switch grep to fixed-string mode and update workflow paths in `sync_versions_and_changelogs`
- Remove obsolete `update_changelogs.yml` file

## 4.1.3

### Infrastructure

- Added comprehensive version management system:
  - Created `version.config` as single source of truth for package versions
  - Added automated dependency synchronization between internal packages
  - Implemented CI/CD workflows for automatic version sync on changes
  - Added scripts for easy version bumping: patch, minor, major, dev versions
  - Created comprehensive documentation in VERSION_MANAGEMENT.md and VERSION.md
- Added validation for package versions:
  - Pre-commit hooks to prevent inconsistent versions
  - Automated checks for internal dependency consistency
  - Pull request validation for versions and changelogs

### Enhanced

- Refactored and improved optimization for handling very large JSON in the detailed log screen.
- Improved search and scroll to matched item functionality in the detailed log screen.

### Added

- Added a button for copying next to the JSON item (map/iterable) inside the detailed log screen.
- Added the ability to share the full log as a file .txt or quickly copy the truncated log to the clipboard.

### Changes

- UI changes in ISpect and log screens for better usability.
- Bumped dependencies to the latest versions.

## 4.1.2

### Added

- `itemsBuilder` to `ISpectOptions` for customizing the items in the `ISpect` screen.

### Changes

- Some other minor updates in the `ISpect` screen.
- Removed `ispect_device` additional package. Now it uses directly.

### Fixed

- Fixed some issues during clearing the cache.

## 4.1.1

### Added

- Add screen size utility to detect and adapt UI based on device screen
- Implement alternative dialog-based UI for larger screen sizes

### Fixed

- Fix issue displaying API fields correctly in the console

### Enhancements

- Implement responsive design for settings bottom sheet and log screens using screen size detection
- Improve search functionality in JSON viewer, added scrolling to the found element

### Changes

- Remove platform-specific configurations for Android and iOS in the example project
- Add macOS support for the example project

## 4.1.0

### Fixed

- Replace square bracket references with backticks in code comments and documentation across multiple packages to improve code documentation readability and consistency

## 4.0.9

### Added

- **JsonTruncatorService** for more robust JSON truncation and formatting
- Introduced more granular widget rendering strategies in JSON explorer

### Fixed

- Fixed potential performance bottlenecks in JSON rendering
- Improved error handling in JSON formatting and logging
- Fix analyzer issue for pub score

### Enhanced

- Refactored JSON attribute rendering to reduce widget rebuilds
- Improved performance of text highlighting in JSON viewer
- Optimized context selection and memoization in JSON explorer components

### Chore

- Cleaned up unused code and simplified complex rendering logic
- Improved code readability in JSON viewer components

## 4.0.8

### Fixed

- Fix analyzer issue for pub score

## 4.0.7

### Fixed

- Fixed not found image in README documentation

## 4.0.6

### Added

- **Custom Performance Overlay** - Changed the approach and some improvements
- **Enhanced Log Navigation** - Search, highlight, and expand/collapse functionality
- **New Option: `logTruncateLength`** - Available in `ISpectLoggerOptions` for configurable log truncation
- **New Configuration: `ISpectHttpInterceptorSettings`** - Added to `ISpectHttpInterceptor` for improved setup flexibility

### Improved

- **JSON Handling** - Async and lazy loading for better performance on large data structures
- **Log Card Refactor** - Improved readability and maintainability
- **Error Handling** - Added filtering for more precise issue tracking

### Fixed

- **Security Cleanup** - Removed `ispect_ai` package and related dependencies

## 4.0.5

### Changed

- Error display now limited to first 10,000 characters for large errors to prevent widget overload and application hanging

## 4.0.4

### Fixed

- Log description filtering method

## 4.0.3

### Added

- Localizations for: `es`, `fr`, `de`, `pt`, `ar`, `ko`, `ja`, `hi`

## 4.0.1

### Breaking Changes

- **`ISpectScopeWrapper` Relocation** - Moved inside `ISpectBuilder`. Now, `ISpectBuilder` serves as a one-stop solution
- **`ISpect.log()` Update** - Replaced with `ISpect.logger.log()` for improved consistency and clarity

### Added

- **Language Support** - Chinese (zh_CN) localization
- **JSON Log Viewer** - Detailed log viewing as a `JSON` tree structure
- **Enhanced HTTP Logs** - HTTP request logging displays all details in `JSON` tree format with search and filtering
- **Log Descriptions** - Added `logDescriptions` to `ISpectTheme` to add, modify, or disable descriptions in the info bottom sheet
- **Theme Scheme Screen** - Included basic `Theme Scheme Screen` in the `ISpect` panel for testing

### Improved

- **`ISpectLogger`:** Constructor now accepts optional components (`logger`, `observer`, `options`, `filter`, `errorHandler`, `history`) and a `configure` method to update an existing instance, with full dartdoc.
- **Bottom sheet:** Replaced `BaseBottomSheet` with a `DraggableScrollableSheet` (configurable `initial` / `min` / `max` sizes).
- **Filtering:** Added a search bar and `FilterChip`-based title filtering with managed enablement state.
- **Navigation logging:** Added flags to control logging of gestures, pages, modals, and other route types, plus a `validate` method to decide what gets logged.

## 3.0.3

### Updated

- Upgraded `draggable_panel` to version `1.0.2`

## 3.0.2

### Fixed

- Corrected `_output = output ?? log_output.outputLog`

## 3.0.1

### Fixed

- Added `DraggablePanelController` to `ISpectBuilder` for controlling the panel
  - See the example project for implementation details

## 3.0.0

### BREAKING CHANGES

- Forked the `Talker` package (where I'm actively contributing) and added it to `ISpect` as `ISpectLogger`
  - This was done to ease usage and reduce external dependencies
  - You can now use `ISpectLogger` to log all application actions

- Separated main functions into different packages:
  - `ispect_ai` - For using `AI` as a log reporter and log description generator (useful for managers and testers)
  - `ispect_jira` - For using `Jira` to create tickets directly in the application
  - `ispect_device` - For getting device data and related information
  - `ispectify_http` - For logging `HTTP` requests
  - `ispectify_dio` - For logging `Dio` requests
  - `ispectify_bloc` - For `BLoC` logging

  Please see usage examples in the respective packages or in `ispect/example`
  For questions, contact: `yelamanyelmuratov@gmail.com`

## 2.0.8

### Changed

- Removed `ISpectPanelButton` and `ISpectPanelItem` and replaced with Records
- Separated `DraggablePanel` into its own package: [draggable_panel](https://pub.dev/packages/draggable_panel)

## 2.0.7

### Breaking Changes

- Jira and AI tools are now separate packages:
  - Jira: [ispect_jira](https://pub.dev/packages/ispect_jira)See usage examples in [ispect_ai/example](https://github.com/yelmuratoff/ispect/tree/main/packages/ispect_ai/example)
  - ISpect AI: [ispect_ai](https://pub.dev/packages/ispect_ai)
    See usage examples in [ispect_jira/example](https://github.com/yelmuratoff/ispect/tree/main/packages/ispect_jira/example)

## 2.0.5

### Added

- Support to view MultiPart request and response in the Detailed HTTP Logs page (HTTP package)

## 2.0.4

### Added

- Support for `http` package - See the example project for implementation details

## 2.0.3

### Fixed

- `setState` during build inside `ISpectScreen` (ISpectLogger)

## 2.0.1

### Breaking Changes

- Removed `navigatorKey` - Now you can use `NavigatorObserver` for pin panel

## 2.0.0

### Fixed

- No Navigator in context when navigatorKey is not provided
- Panel height factor calculation

## 1.9.8

### Updated

- Upgraded `ISpectLogger` to v4.5.0

### Added

- Enhanced customization for `track` method:
  - Add analytics service name
  - Add event name

## 1.9.7

### Fixed

- Default icons now properly display when theme is null

## 1.9.6

### Fixed

- Keyboard now hides when user taps on the textfield in AI chat

### Changes

- `locale` and `ISpectOptions` are now optional fields

## 1.9.5

### Added

- New logging method: `ISpect.track` for custom analytics events (Amplitude, Firebase, etc.)
- Ability to change log colors and custom log icons

  Example: (SuccessLog is your custom log)

  ```dart
  theme: ISpectTheme(
      logColors: {
        SuccessLog.logKey: const Color(0xFF880E4F),
      },
      logIcons: {
        ISpectLogType.route.key: Icons.router_rounded,
        SuccessLog.logKey: Icons.check_circle_rounded,
      },
    ),
  ```

- Google AI integration for generating log descriptions and reports

### Changed

- `ISpect` replaced with `ISpect` - Use `ISpect` for all logging purposes
  Example: `ISpect.debug('Hello, ISpect!')` -> `ISpect.debug('Hello, ISpect!')`

## 1.9.3

### Added

- New option in `ISpectOptions`: `panelButtons` to add custom buttons to the panel
- New options for NavigatorObserver:
  - `isLogPages` - Toggle logging of page changes
  - `isLogModals` - Toggle logging of modal changes
  - `isLogOtherTypes` - Toggle logging of other change types
- `isFlutterPrintEnabled` option in ISpect.run to enable/disable Flutter print handler

## 1.9.2

### Added

- `ISpectNavigatorObserver` for navigation monitoring

## 1.8.9

### UI Updates

- Improved color picker
- Updated light log colors
- Revised ISpect page layout
- Combined actions and settings
- Various minor visual enhancements

## 1.8.6

### Added

- New option in `ISpectOptions`: `panelItems` to add custom icon buttons to the panel

## 1.8.2

### UI Improvements

- Raised color label in color picker
- Increased zoom scale factor to 3

## 1.7.9

### Changed

- Combined zoom and color picker functionality

## 1.7.7

### Added

- New draggable button with improved design and flow
- Additional Jira documentation

## 1.7.4

### Improved

- Log history features: copy all logs and share file

## 1.7.2

### Added

- Jira integration - Check the example project for implementation details
  (Will be added to formal documentation after testing)

### Fixed

- Deactivated widget error
- Removed unnecessary packages

## 1.7.1

### Added

- Updated Feedback builder for sending developer feedback
- Fixed localization issues when using Navigator inside Feedback

## 1.7.0

### Improved

- Log filtering mechanism
- Various minor enhancements

### Removed (Temporary)

- `Feedback` builder - Will return in a future release

## 1.6.6

### Updated

- Upgraded feedback_plus to version 0.1.2

## 1.6.5

### Fixed

- Issue with late iSpectify initialization

## 1.6.4

### Added

- ISpect's options to the ISpect's parameters

## 1.6.3

### Changed

- Implemented print handler
- Moved ISpect's initialization to the ISpect's run method
  (See example project for implementation details)

## 1.6.2

### Fixed

- String data handling in detailed HTTP page

## 1.6.0

### Updated

- Info text descriptions for logs inside `ISpectScreen`

## 1.5.9

### Added

- Context to `onTap` option for ISpectActionItem for routing to specific pages

## 1.5.7

### Added

- Info button for all logs

### Improved

- Darker background for Draggable button in light theme

## 1.5.6

### UI Adjustments

- Increased padding for Draggable button

## 1.5.5

### Fixed

- Issues with Draggable button
- Enable ISpect in release builds: manage conditions with `isISpectEnabled`

## 1.4.8

### Changed

- Removed shared preference (incompatible with shrink)
- Added parameters to ISpectBuilder for Draggable button customization

## 1.4.6

### Added

- New parameter `theme` in `ISpectScopeWrapper` for customizing ISpect page theme

## 1.4.4

### Added

- New parameter `actionItems` in `ISpectOptions` for adding custom actions to ISpect page's actions sheet

## 1.4.3

### Changed

- Initial ISpect page logs now collapsed by default

### Added

- New parameter `filters` for `initHandling` method
  - Filters work for `BLoC` and exceptions (`FlutterError`, `PlatformDispatcher`, `UncaughtErrors`)
  - Manual configuration required for Riverpod, routes, Dio, etc.

## 1.4.2

### Improved

- Draggable button functionality with new maximum reverse point
- Added localization for Detailed HTTP Logs page
- Minor updates to Detailed HTTP Logs page

## 1.4.0

### Added

- Detailed screens for HTTP logs (request, response, and error)

## 1.3.1

### Improved

- Refactored and optimized code
- Draggable button position now saved in cache
- Updated `analysis_options.yaml` file
- Updated `README.md` file

## 1.3.0

### Updated

- Options for `ISpect.initHandling` (applies to v1.2.8 and v1.2.9 as well)

## 1.2.7

### Added

- More customization options for `ISpect.initHandling`
  - Configure BLoC, Dispatcher error handling, and more during initialization

## 1.2.6

### Documentation

- Added video preview of the package

## 1.2.4

### Added

- New options for `ISpectLogger` detailed monitor page: reverse all logs and toggle expansion
- Moved performance tracker to `Draggable` button (removed from settings sheet)

## 1.2.3

### Changed

- `navigatorContext` no longer required for ISpectBuilder
  - To use Draggable button inside ISpectScreen, pass the key (not available by default)

## 1.2.0

### Updated

- Upgraded ISpectLogger to version 4.3.2

## 1.1.8

### Added

- Kazakh language support

## 1.1.7

### Refactored

- Feedback theme
- ISpect options theme

## 1.1.6

### Updated

- Refactored Riverpod logs on ISpectLogger Page
- Updated dependencies

## 1.1.5

### Added

- Riverpod logs

### Updated

- ISpectLogger Page and Feedback builder

## 1.1.2

### Fixed

- Light theme issues

### Removed

- `ISpectLoggerScreenTheme` (use ISpectOptions theme properties instead)

## 1.1.0

### Updated

- Dependencies to latest versions
- Refactored `ISpect`

## 1.0.8

### Updated

- Dependencies to latest versions
- Performed code formatting and refactoring
- Replaced default lints with `sizzle_lints`

## 1.0.5

### Changed

- Changed ISpectWrapper to builder and moved fields to Scope Wrapper

## 1.0.2

### Changed

- Moved inspector buttons to draggable buttons

## 1.0.1

### Added

- ISpectLocalization and cache management

## 1.0.0

### Initial Release

- Wrapper around Inspector, ISpectLogger, and related functionality
