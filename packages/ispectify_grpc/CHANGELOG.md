# Changelog

## 8.0.0-dev.17

### Improvements

- **gRPC calls:** The new `ispectify_grpc` package logs a gRPC client. Add `ISpectGrpcInterceptor(logger: ISpect.logger)` to the interceptors of your client to see unary and streaming calls with their method, metadata, messages, status and duration, redacted.
- **gRPC in the log viewer:** A call is one row in the grouped list and one row in the timeline, and its response opens its request. A failed call is a failed step of the session, and a call that your app cancels is not an error.
- **Tabs and nested navigators:** `ISpectNavigatorObserver.nested()` gives a nested navigator its own observer, and `recordTab` logs a tab switch as a `replace` transition. An event that two observers report is logged once.
- **Integrations to copy:** [`integrations_example`](https://github.com/yelmuratoff/ispect/tree/main/integrations_example) holds one tested adapter each for GoRouter, AutoRoute, Sentry, Crashlytics, Supabase, MQTT, Firebase Auth, push notifications and background tasks. The [integration walkthroughs](https://github.com/yelmuratoff/ispect/blob/main/docs/INTEGRATION_GUIDES.md) describe each one.
- **Limits of gRPC:** gRPC on web is not tested, and calls that skip interceptors are not logged. gRPC calls are not exported to HAR, replayed or changed by network rules.
- **Limits of the adapters:** A GoRouter shell without a page name shows as "Unnamed Page". Requests of Firebase SDKs are made by native code and do not appear in the network log. Logs of a background isolate appear at the next start of the app. Firebase Storage and Remote Config have no adapter. Nothing was tested against a live Firebase, Sentry or Supabase project, a public MQTT broker, a real push message or a background task started by the system.

### Bug Fixes

- **AutoRoute example:** The showcase app no longer gives one observer to several navigators, which fails an assertion in debug mode.

## 8.0.0-dev.16

### Improvements

- **Native logs:** With `ispect_native` started, pass it as `ISpectOptions(nativeLogs: native)`. A tester turns on "Native logs" in Tools, and what native code of your app writes to its log appears in the log viewer as `native-log`. Nothing is captured before that or after a restart of the app.
- **What each platform shows:** Android shows `Log.*`, `System.out` and `System.err` of the app's own process with their level, tag and time, starting with the lines the system still holds. iOS shows `NSLog`, Swift `print` and stderr from that moment on, and "Read system log" adds what `Logger` and `os_log` wrote since the launch or the last read.
- **Redaction and memory:** Each entry is redacted like any other log. At most 1,000 entries and 1 MB of text wait for Dart, and a warning says how many were lost.
- **Your own source:** `ispectify` exports `NativeLogSource`, `ISpectLogger.nativeLog` and the `native-log` log type. A `native-log` entry is not printed to the console.
- **Limits:** On Android the system can drop lines in a burst and cuts long messages, and lines of system frameworks in your process are included. iOS has no history before the switch. A read of its system log takes seconds, shows private arguments as `<private>` and has no debug level. The capture replaces stdout and stderr, so turning it off drops a redirection that another SDK made in between. Free text is redacted by known patterns, so a secret in an unusual form can stay. The iOS native code stays in builds without `ISPECT_ENABLED`, where it captures nothing.

### Bug Fixes

- **Native requests after a hot restart:** Requests of the run before the restart no longer appear in the new log.

## 8.0.0-dev.15

### Improvements

- **Requests of native clients:** With `ispect_native` started, add `ISpectOkHttpInterceptor()` to an OkHttp client on Android, or make `ISpectURLSessionDelegate` the delegate of a `URLSession` on iOS. Their requests appear in the same network log as your Dart requests, and no other client is changed.
- **Same redaction and settings:** `ISpectNative(requests: ISpectNativeRequestSettings(...))` chooses what is logged. Redaction is on by default and happens before the logger gets an entry.
- **Response bodies on iOS:** A session delegate does not get the body of a completion handler or an `async` call. Use `dataTask(in:with:completionHandler:)` or `data(in:for:)` of the hook for those.
- **Your own network adapter:** `ispectify` now exports `NetworkExchangeLog` and `CapturedBody`, which write the network entries of one HTTP exchange.
- **Limits:** Requests before `ISpectNative.start` are not logged. On iOS downloads are logged without a response body, and upload tasks and requests with `httpBodyStream` without a request body. A stream is logged when it ends, and network rules and replay do not apply to native requests. The iOS native code stays in builds without `ISPECT_ENABLED`, where it captures nothing.

## 8.0.0-dev.14

### Improvements

- **Why the last launch ended:** The new `ispect_native` package says at the next launch that the previous one ended with an ANR, a crash, a native crash, a watchdog kill or a kill by the system. Keep one `ISpectNative`, call `start(ISpect.logger)` without awaiting it, and pass it as `ISpectOptions.launchEnds`.
- **Last launch in the log viewer:** The Sessions screen shows "Last launch" with the reason when the launch before this one ended badly, and one tap opens its logs. The Launches screen shows the reason next to its launch. Opening the logs needs file history.
- **Launch end log:** Each new end is logged once as `launch-end` and is a failed step of the session. "Clear all sessions" forgets the reasons. In code, implement `LaunchEndSource` to show ends from your own source, or log one with `ISpectLogger.launchEnd`.
- **What is stored:** Only the reason, the time and a short detail from a closed set, never a trace, a stack or a memory map.
- **Limits:** Exit reasons need Android 11 or later. iOS reports need iOS 15 or later on a device, and a kill for memory needs iOS 27. A hang that the app survives is not reported. If a crash SDK reads MetricKit, use `ISpectNative(useMetricKit: false)`. The iOS native code stays in builds without `ISPECT_ENABLED`, where it subscribes to nothing.

## 8.0.0-dev.13

### Improvements

- **Tools screen:** "Tools" in the ISpect panel holds everything that changes the app. It appears once the app registers something to change, and the log viewer menu always has it. It replaces the "Network rules" entry, which is now inside it.
- **Flags and values:** Register `ISpectOptions.controls` to give testers toggles, choices, numbers and actions. Each one reads and writes through your callbacks, and ISpect keeps no copy of the value.
- **Display settings:** With `ISpectOptions(displayOverrides: true)`, a tester changes the text size, theme, direction, bold text and reduced motion of your app. The ISpect screens stay as they are.
- **Storage browser:** Extend `ISpectStorage` and pass it as `ISpectOptions.storages` to list keys and read masked values. Editing and deleting need `allowsChanges`, a delete can be undone, and a storage with `hidesValues` is never read. Adapters for SharedPreferences, Hive and secure storage are in the `ispectify_db` example.
- **Deep links:** With `ISpectOptions.onOpenLink`, a tester opens a link in your app. Recent links show their parameters with sensitive ones masked.
- **Pinned network rules:** Call `ISpectNetworkRules.shared.restorePinned` with a storage before the first request, and "Keep after restart" saves a rule. A pinned rule is saved as typed, including a token in a mock.
- **Active changes:** The panel and the log viewer say what ISpect has changed, and "Reset all" puts it back. Changes are steps of the session and are listed in bug reports, without stored values. In code, record your own with `ISpectLogger.appChange`.
- **Limits:** An app without `darkTheme` stays light, and a `Theme` or `MediaQuery` of your app below ISpect wins over an override. Reduced motion only reaches code that reads `MediaQuery`. An action or an opened link cannot be undone.

## 8.0.0-dev.12

### Improvements

- **Screenshots in bug reports:** "Report a bug" can add a picture of the screen that was open. Tap "Add screenshot" to include it, then look at it, edit it or remove it. Text, images and custom painting are masked before the picture exists.
- **Editing a screenshot:** Draw on the picture or hide more of it. The marks are part of the exported pixels, and the file holds no original.
- **Screen replay:** Set `ISpectOptions(recordScreen: true)` to send a short replay with a report. It is off by default, takes at most one masked frame per second while the app draws, and slows down or stops on a device where a frame is expensive. The form says how many frames are included and lets you leave them out.
- **Masking regions:** `ISpectMask` covers a region completely. `ISpectMask(masked: false)` shows static content in screenshots and replays. Text fields, platform views and textures are always covered.
- **Watching a report:** `ISpectSessionScreen`, the log viewer and the web viewer show the screenshot and play the replay next to the steps. Nothing plays by itself.
- **Session files:** Pictures have their own size budget and never push the texts of a report out of the file. A damaged or oversized picture is left out and the report still opens. ISpect 7.2.0 imports a file with pictures but does not show them.
- **New logo:** The READMEs, the web log viewer and the example apps use a new ISpect logo, and the README opens with a shorter introduction.

### Bug Fixes

- **Keyboard focus on the web:** Focus returns to your app when its browser tab becomes active again. Before, ISpect took it, and a text field lost the cursor. The app also starts without a "RenderBox was not laid out" error.
- **Performance overlay:** Turning it on or off no longer recreates the ISpect panel or reports a null check error on the web. The size limits of your app stay the same while it is on.

## 8.0.0-dev.11

### Improvements

- **Steps:** The log viewer has a third view that lists screens, taps, app state changes, failed requests and errors in order. A step opens its log entry, the list copies as Markdown, and the current filters and search apply.
- **Recording taps:** Set `ISpectOptions(recordUserActions: true)` to record taps, long presses, backgrounding and memory pressure. It is off by default. A tap keeps the widget type, a string `ValueKey` or `Semantics.identifier` and the route, never a label, typed text or position.
- **Bug reports:** "Report a bug" in the ISpect panel asks what went wrong and what you expected, shows what will be included and sends a session file through `onShare`. Without `onShare`, and on web, the file is saved. ISpect 7.2.0 imports the file but does not show the report.
- **Opening a report:** Paste or load the file in the log viewer, or open it in the web viewer, to see the report first with its steps and logs. In code, use `ISpectSessionScreen`.
- **Steps for coding agents:** Read them from a running app with `ext.ispect.getSteps`, or from a session file with the `steps` command of the log reading skills.

### Bug Fixes

- **Paused requests:** A request no longer stays held when applying your edit fails. It continues as it was, and a request that a rule could not pause is no longer marked as caused by it.
- **Rule names:** A rule saved without a name is named after what you filled in instead of `* *`.
- **Screen readers:** A request that failed without a status is read as "Failed" instead of "Pending".

## 8.0.0-dev.10

### Improvements

- **Offline and slow network:** Switch them on from the ISpect panel to see how the app behaves. The app gets the same kind of exception its client throws without a network. Add `ISpectDioRulesInterceptor` after `ISpectDioInterceptor`, or `ISpectHttpRulesClient` as the inner client of `InterceptedClient`. While a rule is active the panel and the log viewer say so, and "Reset all" removes every rule. Rules are gone after a restart.
- **Mocks and paused requests:** "Mock this request" turns a captured request into a rule that fakes its response, with masked values left for you to fill in. A pause rule holds a request so you can edit, answer or fail it; it continues unchanged when its time runs out. Results that ISpect caused are marked in the log, the HAR export and exported sessions.
- **Request timeline:** The log viewer shows requests on one time axis, with idle gaps collapsed and lanes for WebSocket and database entries. It uses the current filters and search.
- **Frequent calls:** The timeline lists the same method and path called at least 5 times within 3 seconds, with the screen when it is known.
- **Server-sent events:** The Dio and `http` adapters record events while the app reads the stream.
- **`dart:io` capture:** The new `ispectify_io` package records `HttpClient` traffic, including libraries that take no interceptor. Install it with `ISpectHttpOverrides.install`. Not available on web.
- **Trace context:** `ISpectDioTraceContextInterceptor` and `ISpectHttpTraceContextInterceptor` add a `traceparent` header for the hosts you list, none by default.

## 8.0.0-dev.9

### Improvements

- **HAR export:** The log viewer exports HTTP requests as a HAR file that browser DevTools and other HTTP tools can open. Headers, query values and bodies are redacted as in other formats. The format appears when the logs contain an HTTP request. In code, use the new `HarExporter.export`.
- **Logs for coding agents:** The `ispect-read-logs` and `ispectify-read-logs` skills now read exported log files without a running app and explain how to connect through the Dart MCP server.

## 8.0.0-dev.8

### Improvements

- **Repeated logs in the log viewer:** Identical logs that follow each other now show as one row with a count and the time of the latest one. Open the row or its menu to list every log behind it. Log counts and exports still include them all. Turn it off with "Group identical logs" in the filter sheet or `ISpectSettingsState.groupRepeatedLogs`.
- **Repeated requests in the log viewer:** Identical successful `GET` and `HEAD` requests that follow each other, such as polling, show as one row with a count and the range of their durations. A request that brought a different response, failed requests, requests that took a second or longer and requests that change data keep their own rows. The same setting turns it off.
- **Jumping between errors:** Arrows at the bottom of the log viewer go to the next or previous error, show its position such as 2/7 and leave the logs around it in place. On desktop, press `E` or `Shift+E`.
- **Time gaps in the log viewer:** A divider shows how much time passed when two rows are at least 10 seconds apart.
- **Error summary:** A new item in the log viewer menu lists unique errors with a count and the first and last time each one happened. Exceptions are grouped by type and place in the code, failed requests by method, path and status. Ids and numbers don't split a group. It also works for saved and imported sessions.
- **Log export and import:** The app stays responsive while the log viewer exports a long history in any format, on web too. The exported files are the same. In code, use `LogsJsonService` or the new `LogExporter.toTextAsync`, `toMarkdownAsync` and `toCsvAsync`.

### Security

- **Redaction during export and import:** Turning redaction off while `LogsJsonService` exports or imports logs no longer leaves the remaining logs unmasked. `ISpectRedaction.runWithPolicy` gives your own async work the same guarantee.

### Bug Fixes

- **Export sheet:** A failed share or download shows an error instead of closing silently. Changing the format during an export no longer saves the file with the wrong extension, and screen readers announce the progress bar.
- **Stack traces on failed traces:** Errors logged through `ISpectLogger.trace` and by the BLoC, Riverpod, WebSocket and database packages keep their redacted stack trace. Before, it was dropped.
- **New logs in the log viewer:** The "New logs" button and following the newest log keep working after the history reaches its size limit. The button no longer appears while the newest log is already in view.
- **Search in the log viewer:** The selected match stays selected when new matches arrive.
- **Request rows on desktop:** A right click opens the menu, the open request is highlighted and relative times keep updating. Buttons shown on hover no longer overflow in a narrow pane.
- **Keyboard in the log viewer:** Enter on a focused button presses that button. Before, it opened the selected log.
- **Accessibility of the log viewer:** Floating buttons have names, larger touch targets and stay above the system navigation bar. Status and duration labels are easier to read, scrolling follows the reduced motion setting, and screen readers no longer read some rows twice.
- **Translations:** "New logs", "Slow" and "pending" follow the app's language.

## 8.0.0-dev.7

### Breaking Changes

The APIs deprecated for removal in 8.0.0 are gone. `docs/DEPRECATIONS.md` lists each one with its replacement.

- **`ISpectBuilder`:** The constructor is private. Wrap the app with `ISpectBuilder.wrap`.
- **`ispect` aliases and helpers:** `ISpectScopeController.of` is removed in favor of `ISpect.read`, `ISpectLogOptions` in favor of `ISpectErrorHandlerOptions`, and `LogPageController` in favor of `ISpectLogPageController`. `ISpectLocalizations.delegates()` is removed; list the Material, Cupertino and Widgets delegates yourself and add `ISpectLocalizations.delegate()`. Also removed: the `l10n` parameter of `ISpectToaster.showErrorToast`, `showInfoToast` and `showSuccessToast`, `ISpectSettingsState.isAllLogTypesEnabled`, and `StringBuffer.writelnIf`.
- **Log export:** `LogsJsonService.shareLogsAsJsonFile`, `shareFilteredLogsAsJsonFile` and `saveFilteredLogsToDevice` are removed. Pass the output of `exportToJson` or `formatFilteredContent` to `LogsFileFactory.shareFile` or `saveToDevice`.
- **Layout inspector:** `InspectorController` no longer takes `widgetInspectorShortcuts`, `widgetInspectAndCompareShortcuts`, `colorPickerShortcuts` or `zoomShortcuts`; use the matching `*ShortcutActivators` lists. `InspectorMode.inspectAndCompare` is removed; call `enterCompareMode()`.
- **Network filters:** The per-callback `requestFilter`, `responseFilter` and `errorFilter` settings (`sentFilter` and `receivedFilter` for WebSocket) and their `with*Filter` builder methods are removed from `ispectify`, Dio, http and WebSocket. Use the request, response, error, sent and received chains. `HttpResponseData` no longer takes `preDecodedBody`.
- **Redaction:** `kDefaultSensitiveKeys`, `redactedMask`, `JsonValueNormalizer.normalize(stringifyUnknown:)`, `ISpectLogData.header`, `RedactionContext.isSensitiveKeyLower`, and the static `RedactionService.redactTarget`, `redactWithStats`, `redactHeadersWithStats` and `redactExportString` are removed, along with the `RedactionResult` and `HeaderRedactionResult` types they returned. So are `NetworkLoggerMixin.shouldProcess`, the `asStringMap` helpers, and `NetworkPayloadSanitizer.headersOrNull`, `ensureMap`, `stringKeyMap` and `nullIfEmpty`.
- **Database tracing:** The `DbLogKeys` that duplicated `TraceKeys` (`source`, `operation`, `target`, `durationMs`, `slow`, `success`, `meta`, `transactionId`, `error`), `dbReadOperations`, `DbTxnOps`, `ISpectDbCore.redact` and `redactIfNeeded`, `dbTransaction(meta:)` and `ISpectDbTxn.runInTransactionZone` are removed.
- **BLoC and Riverpod:** The static `redact` helpers on the observer data classes, `redactAdditionalData`, `ISpectBlocSettings.formatEvent` and `ISpectRiverpodSettings.formatValue` are removed. Payloads go through `StateTracePreparer`.

## 8.0.0-dev.6

### Improvements

- **Severity filter in the log viewer:** Tap the warning or error count under the log viewer title to show only those logs, and tap it again to show every log. The counts stay in place, so you can switch between warnings and errors.

## 8.0.0-dev.5

### Bug Fixes

- **Saved logs on Android:** The file history now saves logs on Android. Android makes an app's cache directory writable by the app's own group, and ISpect refused it, so no log reached the disk and `sessionDirectory` threw a `StateError`. A directory that any user can write to, or one without an owner-only parent directory such as shared storage, is still refused.
- **Accessibility tree:** While no ISpect page is open, the app's own elements stay available to TalkBack, VoiceOver and UI test tools such as Appium and Maestro. Before, they saw only the floating panel.
- **Plugin screens that replace their route:** A screen a plugin opens with `pushReplacement` now takes taps and stays visible to screen readers. Before, it ignored touches and was hidden from the accessibility tree.

## 8.0.0-dev.4

### Improvements

- **Launches in saved sessions:** A day with more than one app launch opens a list of its launches, with each launch's time span, log count and error count, so you can open the logs of the run that failed. `LaunchLogs.groupByLaunch` groups stored logs the same way in code.
- **New errors on the panel:** The panel counts errors logged since the log viewer was last opened, as a badge on the panel and its Logs action and a red handle while parked. Custom panels read it from `ISpectPanelData.unseenErrorCount`.
- **Response data converters:** `responseDataConverter` on the Dio and http settings and builders renders bodies ISpect cannot read on its own, such as protobuf or MessagePack. The converted value is bounded and redacted like any other body; when a converter throws, the response is still logged with a placeholder body.
- **Logs from background isolates:** `package:ispectify/ispectify_isolate.dart` adds `ISpectIsolateLogReceiver` and `ISpectIsolateLogForwarder`, which carry logs from `Isolate.run`, background push handlers and WorkManager tasks into the main logger. Entries are redacted before they leave the background isolate.
- **DevTools tab:** The new `ispect_devtools` package, added as a dev dependency, gives Flutter DevTools an ISpect tab that shows the running app's logs in ISpect's viewer.
- **`ISpectLogsScreen`:** ISpect's log viewer as a public widget, for hosting it outside the floating panel.
- **Full records from `ext.ispect.getLogs`:** `detail=full` returns each entry as a full redacted record, capped at the export size limit per page, and `getLog` now includes the entry `id`. `getSummary` reports protocol version 2.

### Bug Fixes

- **Saved logs without a launch ID:** Entries from legacy day files or with a malformed launch ID no longer read back as part of the current launch.

### Breaking Changes

- **Material from `material_ui`:** `ispect` and `ispect_layout` import Material from the standalone `material_ui` package instead of `package:flutter/material.dart`, which Flutter 3.50 deprecates. ISpect reads the theme and `MaterialLocalizations` through `material_ui`, so the app's `MaterialApp` and its Material and Cupertino localization delegates have to come from `material_ui` and `cupertino_ui` too. Run `dart fix --apply --code=migrate_design_widgets` in the app. Steps are in `docs/DEPRECATIONS.md`.
- **Localization delegates:** Register ISpect's localizations with `ISpectLocalizations.delegate()` or `ISpectLocalization.localizationDelegates`. The generated `ISpectGeneratedLocalization.localizationsDelegates` still lists the framework Material and Cupertino delegates, which a `material_ui` app can't use.
- **Minimum SDK:** `ispect` and `ispect_layout` require Flutter 3.47, the first release with `material_ui`, and with it Dart 3.13.
- **Floating panel:** The panel is built on `draggable_panel` 5.0.0, its `material_ui` release. Its theme's `buttonStyle` and `closeButtonStyle` take a `material_ui` `ButtonStyle`.

## 7.3.0-dev.5

### Security

- **HTTP composer:** A client base URL that carries credentials or a secret query parameter is no longer filled in for new requests, so it doesn't end up on screen. Plain base URLs are still filled in, and so is every base URL when redaction is off.

### Improvements

- **Custom panels:** `ISpectPanelData.isVisible` is `false` while an ISpect sheet or dialog is open; pass it to the panel's `visible` (`draggable_panel` 4.2.0).

### Bug Fixes

- **Hiding the panel during an ISpect sheet:** A panel the host hides while an ISpect sheet or dialog is open stays hidden after it closes. ISpect now steps the panel aside with `visible` instead of hiding and showing the host's controller.
- **Log action buttons:** Screen readers announce the icon buttons on log cards, desktop rows and HTTP transaction cards once instead of reading their name twice.
- **Clear all filters** shows in the filter sheet whenever the list is narrowed, including a Hide others search with no log types selected.
- **Settings toggles in right-to-left languages:** The switch thumb moves toward the end edge when turned on.

## 7.3.0-dev.4

### Behavioral Changes

- **Logs screen app bar:** Share opens the export sheet in one tap; the other actions moved to the More (`•••`) menu.
- **Display options** (order, HTTP grouping, expanded logs, relative time, compact URLs) moved from settings to the filter sheet.
- **Clear history** asks for confirmation.
- **Logs panel button** can no longer be hidden from the in-app menu. Hosts still control it with `ISpectSettingsState.isLogPageEnabled`.
- **Export sheet** is named Share when the host sets `onShare` and Export otherwise, and shows how many logs it exports.
- **ISpect panel** hides while an ISpect sheet or dialog is open.
- **Logs list** shows each log's key, such as `auth-success`, on every card, like the desktop table. Type titles stay in log details, filters and the context menu.

### Improvements

- **More menu:** Actions come first; recorded log types and advanced settings start collapsed.
- **Settings on phones** use one column with full labels.
- **Clearer names:** "Log Viewer" is now "Import logs", and "Info about logs" is now "Recorded log types".
- **Log details:** The title shows the log time and level, one button expands or collapses the tree, and Share or Export is always there.
- **HTTP log details:** Headers and the request copy start folded, and chips jump to Data, Headers and Query parameters.
- **Edit & resend** is also in the log details app bar and says which redacted values it didn't copy.
- **HTTP composer:** New requests start from the client's base URL, and `QUERY` and custom methods are available. `HttpClientRequestSender` takes `baseUrl:`; custom senders can implement `NetworkBaseUrlProvider`.
- **Empty states:** Separate messages for no logs, no matching logs, and no saved sessions.
- **Consistent screens:** Sessions, Navigation Flow, HTTP Composer and the JSON viewer share one title style.
- **Filter sheet:** Log type chips show titles instead of raw keys, and the search modes are named Highlight and Hide others.
- **Import logs dialogs** use the ISpect theme.
- **Screen readers** announce settings toggles, filter chips, menu actions and collapsible sections once, with their state, and say when a toggle can't be changed.
- **Input errors** wrap instead of being cut off.
- **Log type titles:** Every built-in log type has a readable title in log details and filters, such as Info or Auth Success.
- **HTTP cards** show the time with milliseconds and have a menu button, like other cards.
- **Card buttons** are neutral and use full-size tap targets.

### Bug Fixes

- **Edit & resend and Copy as cURL** were missing for Dio and http logs.
- **Copy as cURL for Dio** dropped the query parameters passed in `queryParameters`.
- **Closing sheets:** The close button works when the sheet sits under the parked panel.
- **Reopening the log viewer** after turning off a log type no longer throws "setState() called during build".
- **Clear all filters** also clears the search text.
- **Sessions folder:** A failing host `onOpenFile` is logged instead of throwing.
- **Logs screen next to other panes:** Leaving search no longer takes focus back from another pane or text field, and Cmd/Ctrl+K opens search only while the logs pane has focus.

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
