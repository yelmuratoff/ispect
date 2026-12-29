## Production safety

ISpect is flag-gated at compile time. When `ISPECT_ENABLED` is not defined, `ISpect.run()`, `ISpectBuilder.wrap(...)`, and `ISpectLocalizations.delegate()` resolve to `const`-guarded no-ops. Because the disabled path is a compile-time constant, release builds let Dart's tree-shaker drop the inactive toolkit code.

The flag is a build-time decision, not a runtime toggle. ISpect does not enable itself in production. A release pipeline opts in only if it explicitly passes `--dart-define=ISPECT_ENABLED=true`.

```bash
# Internal build, toolkit active.
flutter run --dart-define=ISPECT_ENABLED=true

# Release build, toolkit inactive.
flutter build apk
```

Release checklist:

- Keep production jobs free of `--dart-define=ISPECT_ENABLED=true`.
- Keep debug-only setup inside `ISpect.run(...)` and `ISpectBuilder.wrap(...)` entry points.
- Check the generated artifact if your compliance process needs binary evidence.

CI builds the same release twice, with and without the flag, and fails if the
disabled build still contains ISpect code. [Quality gates](https://github.com/yelmuratoff/ispect/blob/main/docs/QUALITY.md#production-safety) lists what it checks.

Native code is different. With `ispect_native`, an Android release without the
flag has none of the code that reads exit reasons or captures requests. iOS has no such gate: the
plugin's native code stays in the app and subscribes to nothing. The
[`ispect_native` README](https://pub.dev/packages/ispect_native) says how to keep
it out of store builds.
