# Changelog

## 8.0.0-dev.10

### Improvements

- **Offline and slow network:** Switch them on from the ISpect panel to see how the app behaves. The app gets the same kind of exception its client throws without a network. Add `ISpectDioRulesInterceptor` after `ISpectDioInterceptor`, or `ISpectHttpRulesClient` as the inner client of `InterceptedClient`. While a rule is active the panel and the log viewer say so, and "Reset all" removes every rule. Rules are gone after a restart.
- **Mocks and paused requests:** "Mock this request" turns a captured request into a rule that fakes its response, with masked values left for you to fill in. A pause rule holds a request so you can edit, answer or fail it; it continues unchanged when its time runs out. Results that ISpect caused are marked in the log, the HAR export and exported sessions.
- **Request timeline:** The log viewer shows requests on one time axis, with idle gaps collapsed and lanes for WebSocket and database entries. It uses the current filters and search.
- **Frequent calls:** The timeline lists the same method and path called at least 5 times within 3 seconds, with the screen when it is known.
- **Server-sent events:** The Dio and `http` adapters record events while the app reads the stream.
- **`dart:io` capture:** The new `ispectify_io` package records `HttpClient` traffic, including libraries that take no interceptor. Install it with `ISpectHttpOverrides.install`. Not available on web.
- **Trace context:** `ISpectDioTraceContextInterceptor` and `ISpectHttpTraceContextInterceptor` add a `traceparent` header for the hosts you list, none by default.
