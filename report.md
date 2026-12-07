# Latest benchmark results

- Commit: `15467286aa93049a4644a6aa33245c18e0c3dc78`
- Generated: `2026-12-07T13:35:46.219352Z`
- OS: `linux`
- Dart: `3.13.4 (stable) (Tue Sep 15 01:01:15 2026 -0700) on "linux_x64"`

| Benchmark | Microseconds per operation |
| --- | ---: |
| logger.metadata-only | 10.31 |
| logger.with-payload | 30.70 |
| logger.with-payload.strict | 31.23 |
| logger.with-payload.redaction-disabled | 29.35 |
| logger.metadata-only.console | 12.62 |
| logger.with-payload.console | 32.98 |
| capture.with-payload | 18.70 |
| export.history.json-lines.100 | 2521.70 |
| export.history.text.100 | 4125.83 |
| logger.history-disabled | 0.01 |
| logger.bounded-history | 10.92 |
| redaction.1kb | 12.66 |
| redaction.10kb | 119.05 |
| redaction.100kb | 1179.00 |
| redaction.export.1kb | 49.64 |
| snapshot.1kb | 5.45 |
| export.json-lines.100 | 3044.56 |
| export.json-lines.1000 | 30890.68 |
| export.json-lines.100.redaction-disabled | 519.09 |
| export.json-lines.1000.redaction-disabled | 5641.02 |
| db.direct-operation | 0.00 |
| db.trace-sync | 86.42 |
| dio.baseline | 22.30 |
| dio.metadata-only | 118.42 |
| dio.body-enabled | 170.05 |
| http.baseline | 5.67 |
| http.metadata-only | 66.22 |
| http.body-enabled | 123.64 |

## Android arm64 release footprint

| Variant | APK bytes |
| --- | ---: |
| Disabled | 17248293 |
| Enabled | 21377061 |
