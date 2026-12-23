# Latest benchmark results

- Commit: `f71075ae40241f5ca9376b375dd9a12024bcd6d8`
- Generated: `2026-12-23T07:46:38.951697Z`
- OS: `linux`
- Dart: `3.13.4 (stable) (Tue Sep 15 01:01:15 2026 -0700) on "linux_x64"`

| Benchmark | Microseconds per operation |
| --- | ---: |
| logger.metadata-only | 15.87 |
| logger.with-payload | 43.86 |
| logger.with-payload.strict | 44.61 |
| logger.with-payload.redaction-disabled | 42.29 |
| logger.metadata-only.console | 18.80 |
| logger.with-payload.console | 48.23 |
| capture.with-payload | 26.72 |
| export.history.json-lines.100 | 3552.24 |
| export.history.text.100 | 6157.53 |
| logger.history-disabled | 0.02 |
| logger.bounded-history | 16.29 |
| redaction.1kb | 19.14 |
| redaction.10kb | 190.27 |
| redaction.100kb | 1876.43 |
| redaction.export.1kb | 69.18 |
| snapshot.1kb | 7.42 |
| export.json-lines.100 | 4740.49 |
| export.json-lines.1000 | 45103.11 |
| export.json-lines.100.redaction-disabled | 740.75 |
| export.json-lines.1000.redaction-disabled | 8047.95 |
| db.direct-operation | 0.00 |
| db.trace-sync | 122.77 |
| dio.baseline | 33.84 |
| dio.metadata-only | 187.39 |
| dio.body-enabled | 274.04 |
| http.baseline | 7.15 |
| http.metadata-only | 95.86 |
| http.body-enabled | 194.82 |

## Android arm64 release footprint

| Variant | APK bytes |
| --- | ---: |
| Disabled | 17248353 |
| Enabled | 21573729 |
