# Changelog

## 8.0.0-dev.12

### Improvements

- **Screenshots in bug reports:** "Report a bug" can add a picture of the screen that was open. Tap "Add screenshot" to include it, then look at it, edit it or remove it. Text, images and custom painting are masked before the picture exists.
- **Editing a screenshot:** Draw on the picture or hide more of it. The marks are part of the exported pixels, and the file holds no original.
- **Screen replay:** Set `ISpectOptions(recordScreen: true)` to send a short replay with a report. It is off by default, takes at most one masked frame per second while the app draws, and slows down or stops on a device where a frame is expensive. The form says how many frames are included and lets you leave them out.
- **Masking regions:** `ISpectMask` covers a region completely. `ISpectMask(masked: false)` shows static content in screenshots and replays. Text fields, platform views and textures are always covered.
- **Watching a report:** `ISpectSessionScreen`, the log viewer and the web viewer show the screenshot and play the replay next to the steps. Nothing plays by itself.
- **Session files:** Pictures have their own size budget and never push the texts of a report out of the file. A damaged or oversized picture is left out and the report still opens. ISpect 7.2.0 imports a file with pictures but does not show them.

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
