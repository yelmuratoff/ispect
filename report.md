# Latest benchmark results

- Commit: `fb62ba8d2223d074300f533b7624393924940944`
- Generated: `2026-12-31T20:23:36.009143Z`
- OS: `linux`
- Dart: `3.13.4 (stable) (Tue Sep 15 01:01:15 2026 -0700) on "linux_x64"`

| Benchmark | Microseconds per operation |
| --- | ---: |
| logger.metadata-only | 9.29 |
| logger.with-payload | 36.15 |
| logger.with-payload.strict | 35.55 |
| logger.with-payload.redaction-disabled | 34.58 |
| logger.metadata-only.console | 12.25 |
| logger.with-payload.console | 38.53 |
| capture.with-payload | 22.20 |
| export.history.json-lines.100 | 3172.33 |
| export.history.text.100 | 5337.11 |
| logger.history-disabled | 0.01 |
| logger.bounded-history | 9.23 |
| redaction.1kb | 18.64 |
| redaction.10kb | 169.36 |
| redaction.100kb | 1738.50 |
| redaction.export.1kb | 69.53 |
| snapshot.1kb | 8.00 |
| export.json-lines.100 | 3958.47 |
| export.json-lines.1000 | 39064.37 |
| export.json-lines.100.redaction-disabled | 619.17 |
| export.json-lines.1000.redaction-disabled | 6915.73 |
| network_rules.inactive | 0.01 |
| network_rules.20_rules | 8.88 |
| db.direct-operation | 0.00 |
| db.trace-sync | 103.38 |
| dio.baseline | 19.34 |
| dio.metadata-only | 137.43 |
| dio.body-enabled | 188.65 |
| http.baseline | 6.14 |
| http.metadata-only | 78.40 |
| http.body-enabled | 147.41 |

## Android arm64 release footprint

| Variant | APK bytes |
| --- | ---: |
| Disabled | 17576205 |
| Enabled | 23490829 |
