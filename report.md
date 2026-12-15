# Latest benchmark results

- Commit: `13a3672e5e8d45c280a7408da7cc807b82daf2a3`
- Generated: `2026-12-15T05:15:28.213496Z`
- OS: `linux`
- Dart: `3.13.4 (stable) (Tue Sep 15 01:01:15 2026 -0700) on "linux_x64"`

| Benchmark | Microseconds per operation |
| --- | ---: |
| logger.metadata-only | 15.82 |
| logger.with-payload | 44.46 |
| logger.with-payload.strict | 44.41 |
| logger.with-payload.redaction-disabled | 41.83 |
| logger.metadata-only.console | 18.72 |
| logger.with-payload.console | 46.12 |
| capture.with-payload | 26.80 |
| export.history.json-lines.100 | 3739.28 |
| export.history.text.100 | 6195.13 |
| logger.history-disabled | 0.01 |
| logger.bounded-history | 15.91 |
| redaction.1kb | 19.85 |
| redaction.10kb | 189.05 |
| redaction.100kb | 1902.72 |
| redaction.export.1kb | 71.11 |
| snapshot.1kb | 7.67 |
| export.json-lines.100 | 4689.33 |
| export.json-lines.1000 | 47608.93 |
| export.json-lines.100.redaction-disabled | 780.61 |
| export.json-lines.1000.redaction-disabled | 8597.52 |
| db.direct-operation | 0.00 |
| db.trace-sync | 120.71 |
| dio.baseline | 46.54 |
| dio.metadata-only | 202.88 |
| dio.body-enabled | 273.81 |
| http.baseline | 7.22 |
| http.metadata-only | 93.41 |
| http.body-enabled | 194.95 |

## Android arm64 release footprint

| Variant | APK bytes |
| --- | ---: |
| Disabled | 17248293 |
| Enabled | 21377061 |
