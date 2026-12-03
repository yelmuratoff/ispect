# Latest benchmark results

- Commit: `15467286aa93049a4644a6aa33245c18e0c3dc78`
- Generated: `2026-12-03T07:00:01.091141Z`
- OS: `linux`
- Dart: `3.13.4 (stable) (Tue Sep 15 01:01:15 2026 -0700) on "linux_x64"`

| Benchmark | Microseconds per operation |
| --- | ---: |
| logger.metadata-only | 10.55 |
| logger.with-payload | 32.32 |
| logger.with-payload.strict | 32.46 |
| logger.with-payload.redaction-disabled | 31.09 |
| logger.metadata-only.console | 13.43 |
| logger.with-payload.console | 33.73 |
| capture.with-payload | 18.21 |
| export.history.json-lines.100 | 2459.71 |
| export.history.text.100 | 4041.70 |
| logger.history-disabled | 0.01 |
| logger.bounded-history | 10.34 |
| redaction.1kb | 12.36 |
| redaction.10kb | 115.53 |
| redaction.100kb | 1169.50 |
| redaction.export.1kb | 49.48 |
| snapshot.1kb | 5.39 |
| export.json-lines.100 | 3120.34 |
| export.json-lines.1000 | 31588.61 |
| export.json-lines.100.redaction-disabled | 500.66 |
| export.json-lines.1000.redaction-disabled | 5831.30 |
| db.direct-operation | 0.00 |
| db.trace-sync | 91.17 |
| dio.baseline | 24.00 |
| dio.metadata-only | 140.39 |
| dio.body-enabled | 179.70 |
| http.baseline | 5.49 |
| http.metadata-only | 69.88 |
| http.body-enabled | 135.90 |

## Android arm64 release footprint

| Variant | APK bytes |
| --- | ---: |
| Disabled | 17248293 |
| Enabled | 21377061 |
