# Performance Scope

ISpect runs inside internal builds. Runtime cost should be evaluated in that context, not against production traffic.

## Disabled builds

When `ISPECT_ENABLED` is omitted, every ISpect entry point is inactive. The disabled path is a compile-time constant, so release builds let Dart's tree-shaker drop the inactive toolkit code.

## Enabled internal builds

When the toolkit is on, overhead depends on what you capture:

- Metadata-only logs are the lightest mode.
- Request and response body capture is heavier than metadata, proportional to payload size.
- Database tracing cost scales with trace volume and result projection. Counts and IDs are cheap. Dumping full row contents is not.
- High-volume BLoC and event streams need filters or sampling.
- Long sessions need bounded history and exports limited to the relevant window.

## What capture-time redaction costs

Since 7.0.0 an entry is bounded when it is emitted, which severs the caller's
object graph and caps memory. Masking runs when a consumer first reads the
payload and is memoized on the entry, so entries nobody inspects never pay for
it. History, the stream, observers, the console, and every export still share
one guarantee. Indicative ratios from one macOS arm64 run of
`./bash/run_benchmarks.sh`, useful for relative comparison rather than as an
absolute budget:

| case | µs/log |
| --- | --- |
| no consumer attached | 0.01 |
| metadata-only, bounded history | 4.5 |
| 1 KB payload, bounded history | ~30 |
| 1 KB payload, bounded history and console | ~31 |

Bounding the payload is what remains on the emit path, so the lever that matters
is how much you capture, not how you format it. Choosing `strict` capture does
not reduce it; capturing less does.

Reach for one of these when a path is hot:

- `ISpectDioInterceptorSettingsBuilder.metadataOnly()` and its http and
  WebSocket counterparts, when you do not need bodies or headers.
- `ISpectBlocSettings.compact` / `ISpectRiverpodSettings.compact` for chatty
  state streams.
- `DiagnosticResourceLimits.constrained` to shrink every budget at once.
- A filter chain to drop noisy categories before they are captured.

## Controls

- Start with the debug panel and metadata-only diagnostics.
- Turn payload and body capture on for targeted debugging only.
- Filter or sample noisy categories.
- Prefer a result projection over a full database row.
- Keep the history bounded for long QA sessions.
- Check `ISpectLogger.hasActiveConsumers` before a custom integration builds an
  expensive diagnostic snapshot. Built-in adapters already do this. Treat the
  value as a read-time snapshot because consumers can change before emission.

## Benchmarks

CI publishes the latest generated report to the
[`benchmark-data`](https://github.com/yelmuratoff/ispect/blob/benchmark-data/report.md)
branch. It is generated from benchmark artifacts and must not be edited by
hand. Measurements are comparison data for the recorded commit and machine,
not universal performance claims.

The current report covers AOT pure-Dart hot paths and Android arm64 release
footprint: logging, history, redaction, JSON Lines export, database tracing,
and Dio/http adapter overhead. Startup and high-volume frame measurements
remain device-run scenarios; publish them only with the device model, refresh
rate, OS, commit, and generated report.

## Reproducing measurements

Use Flutter `3.47.5` for the CI-aligned Android series. An iOS series may use a
newer Flutter SDK required by the installed Xcode and generated iOS host, but
must keep that SDK version fixed across every compared run. Record the Flutter
SDK, machine, operating system, device, commit SHA, and date with every result.
Warm up a device before comparing runs; never compare results from different
SDKs, machines, or platforms as though they were a regression.
Stop emulators, simulators, unrelated builds, and other sustained CPU or I/O
workloads before warming up and measuring the device.

### Pure Dart hot paths

The `ispectify` benchmark covers metadata-only and payload logging, strict and
redaction-disabled capture, disabled and bounded history, structural and
export redaction of 1, 10, and 100 KB payloads, standalone bounded snapshots,
and JSON Lines exports of 100 and 1,000 entries with redaction enabled and
disabled. The same run measures `ispectify_db` `dbTraceSync` against a direct
in-memory operation, plus `dio.*` and `http.*` request batches against fixed
in-memory transports. The adapter suites compare the baseline client,
metadata-only diagnostics, and body-enabled diagnostics while an active
bounded history consumes the generated entries. All pure Dart cases compile
to AOT before running so that JIT warm-up does not distort the result.

```bash
./bash/run_benchmarks.sh
```

The command writes `build/benchmarks/ispectify.json` and the generated report.
Its values are microseconds per operation and are intended for comparisons
made under the same conditions, not as universal performance claims.

### Release footprint

```bash
./bash/measure_release_size.sh
```

This builds the `ispect` example twice: once with `ISPECT_ENABLED` omitted and
once enabled. APKs and `--analyze-size` reports are saved to
`build/benchmarks/release-size/`. Compare the two analysis JSON files in the
DevTools App Size tool; do not present the raw APK as a store download-size
estimate. If benchmark inputs are missing, the script first runs the pure Dart
benchmark suite so that the published report remains complete.

### Startup and frame timing

Run profile mode on the same physical Android or iOS device for each variant:

```bash
cd packages/ispect/example
flutter run --profile --trace-startup -d <device-id>
flutter run --profile --trace-startup -d <device-id> \
  --dart-define=ISPECT_ENABLED=true
```

Each command overwrites `build/start_up_info.json`. Save the disabled and
enabled files separately. Discard one warm-up run per variant, alternate which
variant runs first, then measure each variant at least five times. Compare the
median `timeToFirstFrameMicros` and publish the minimum and maximum alongside
it; treat strongly overlapping ranges as inconclusive rather than claiming a
regression or improvement. The high-volume scenario collects both
`FrameTiming.buildDuration` and `FrameTiming.rasterDuration`; build time alone
cannot expose raster-thread jank.

The fixed high-volume scenario is an integration test. It runs only in profile
mode and requires `ISPECT_ENABLED=true`. It seeds 2,000 deterministic entries
(200 errors) through the real `ISpectLogger` history, filter controller, and log
viewer. After an identical warm-up for each case, it records the same
bidirectional scroll workload in separate `binding.watchPerformance` windows
for filters off and filters on:

```bash
cd packages/ispect/example
flutter drive --profile --no-dds -d <device-id> \
  --driver=test_driver/high_volume_profile_test.dart \
  --target=integration_test/high_volume_profile_test.dart \
  --dart-define=ISPECT_ENABLED=true
```

The command writes `build/integration_response_data.json`. The integration
report stores the two summaries under
`high-volume-filters-off` and `high-volume-filters-on`. Each contains average,
p90, p99, and worst UI/raster durations, 16 ms frame-budget exceed counts,
frame samples, GC counts, and layer/picture cache metrics. The accompanying
`high-volume-metadata` records the event counts, refresh rate, physical size,
and device-pixel ratio.

Large pasted JSON runs on a background isolate on native platforms. Flutter web
yields before processing but remains single-isolate, so validate near-limit
imports separately in the target browser.

Log exports in every format, and imports through `LogsJsonService`, stay on the
calling isolate and let other events run about every 4 ms on every platform. A
single large record can hold the isolate longer, and an import decodes the whole
document before it starts yielding. The synchronous `LogExporter` methods do not
yield; call `toTextAsync`, `toMarkdownAsync`, or `toCsvAsync` from UI code.

Record the device model, OS, commit, and generated report alongside any
published comparison. The 16 ms counters are a common comparison budget, not
the actual missed-frame count on a high-refresh display; interpret them next to
the recorded refresh rate. The scenario is a measurement harness, not a CI
regression threshold.
