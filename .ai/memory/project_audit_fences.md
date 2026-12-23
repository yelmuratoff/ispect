---
name: project_audit_fences
description: Deliberate designs in ISpect that look like defects (do not re-propose them) plus how to benchmark reliably on this laptop
metadata: 
  node_type: memory
  type: project
  originSessionId: b892e9d2-9407-4fa9-97ea-714d607d065b
  modified: 2026-10-14T13:30:55.767Z
---

Verified during the 2026-09-04 audit remediation (branch `fix/audit-remediation`, 28 commits on top of `7.0.0-rc.9`):

- **HTTP method is a redaction canary.** Dio/http redact `options.method` first, before touching the payload, so a redactor that flips settings during its first call stops capture before any body read. `logger_disabled_test.dart` ("redactor kill switch stops before request payload inspection") pins it. A "skip redaction for GET/POST" fast path breaks that test.
- **Dio URLs stay visible under strict capture** because they come from trusted `baseUrl`+`path` text, while http hides them (its URL is an implementable `Uri`). `security_regression_test.dart` ("hostile request and redirect Uris stay opaque") pins it; do not "align" dio with http.
- **`ISpect.logger` lazily schedules the share-directory sweep** on first access; `logs_file_test.dart` ("lazy initialization sweeps crashed diagnostics") depends on it. Do not move it into `run`/`initialize` only.
- **`ISpect.dispose()` must not await the share cleanup future** — it can never complete in tests and hangs `ispect_dispose_error_handling_test.dart`.
- **`LogDetailView` keys `JsonScreen` with `UniqueKey()` on purpose**: `JsonScreen` does not react to `data` changes, and the key is only regenerated inside `_refreshSnapshots`, so it is already an epoch key.
- **Console prints one line per `print` call** (`logger_io.dart`) and colours per line: Android logcat and viewers that strip styling on `\n` need it.
- **`DiagnosticResourceLimits.validate()` memoized via `Expando` was a loss** (reverted): 25 int comparisons are cheaper than the weak-map lookup.

Added by the 2026-10-14 engineering audit (commit `acc12c2b`, 7.1.0-dev.5):

- **http response bodies are teed, not buffered**: `http_interceptor` 3 hands interceptors an unread `StreamedResponse`; the entry is logged when the caller reads/cancels the body. Pre-buffering ate `requestTimeout` and lost `BaseResponseWithUrl.url`. A `send()` caller that never reads gets no response entry — documented in `docs/readme/ispectify_http.md`, no deterministic fix exists.
- **Secret-metadata pass-through is value-checked**: only `classifyEntry(key, value)` may let `email_verified: true` / `token_type: Bearer` through; value-less `isSensitiveKey`/`classifyKey` fail closed. Regexes there must stay linear (a `(\d+)+` version pattern hung redaction for ~50 s).
- **`ISpectRedaction.resolveService(sensitiveKeys:)` replaces the whole global service on purpose**: per-trace `redactKeys` are a "deliberate policy replacement" (commit `9bb0e36b`, 7.0.0 changelog), pinned by `trace_test.dart` "explicit trace keys take precedence over the global service" (global placeholder must NOT apply) and `redaction_toggle_test.dart`. Auditors flag it as a leak; it is not — only the user can change this contract.
- **Unread http body fallback**: `_teeBody` logs without the body via `Timer.run` when no listener attached by the next event-loop turn (commit `f0a6e07d`).
- **SQL `#`**: only a `#` whose rest-of-line holds a quote opener fails closed; mid-line `#` without quotes stays (PostgreSQL XOR, SQLite `#name`). `ESCAPE '\'` plain reading applies only right after `ESCAPE`.
- **ISpectDbTxn.currentTransactionId()** falls back to the public read-only `currentTraceTransactionId()`; the zone key stays private so nothing can spoof it.

- **Key classifications are cached per redaction policy** (commit `10c7d872`): an Expando chain on the sensitive set, pattern list, and fully-masked set instances, plus a per-context memo that applies the ignore check. Removing the per-context memo costs +10% on `redaction.100kb` (a `trim().toLowerCase()` per lookup); removing the shared cache brings back +44% http / +25% dio metadata-only.
- **Log export in every format stays on the calling isolate** (measured 2026-12-23): `compute` copies the whole log graph in one synchronous block, so at 10,000 logs its longest pause (148-343 ms) was worse than yielding every 500 records (49-187 ms). `EventLoopSlice` (JSON) and `LogExporter.to*Async` (text, Markdown, CSV) yield every 4 ms instead, with the same total time and no second copy in memory. Rust over FFI was ruled out the same day: JSON to and from native costs as much as redaction itself.

**Benchmarking:** `./bash/run_benchmarks.sh` on this MacBook swings ±40% when anything else runs (flutter test, analyzer). Never run it alongside tests. Scratchpad scripts vanish between sessions, so rebuild the protocol: `git worktree add --detach <scratch>/base-tree <base>`, `dart compile exe -DISPECT_ENABLED=true` the four `benchmark/*.dart` files for base and HEAD, run them alternately for 5 rounds, compare the min per benchmark; ±5% is noise. For attribution, run a JIT copy with `--profiler --pause-isolates-on-exit --write-service-info` and pull `getCpuSamples` via `package:vm_service` (15.x is in the pub cache). Remove the worktree afterwards.

**How to apply:** before "fixing" one of the items above, read the pinned test first; treat a perf claim as unproven until the alternating benchmark shows it.
