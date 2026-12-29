# Changelog

## 8.0.0-dev.13

### Improvements

- **Tools screen:** "Tools" in the ISpect panel holds everything that changes the app. It appears once the app registers something to change, and the log viewer menu always has it. It replaces the "Network rules" entry, which is now inside it.
- **Flags and values:** Register `ISpectOptions.controls` to give testers toggles, choices, numbers and actions. Each one reads and writes through your callbacks, and ISpect keeps no copy of the value.
- **Display settings:** With `ISpectOptions(displayOverrides: true)`, a tester changes the text size, theme, direction, bold text and reduced motion of your app. The ISpect screens stay as they are.
- **Storage browser:** Extend `ISpectStorage` and pass it as `ISpectOptions.storages` to list keys and read masked values. Editing and deleting need `allowsChanges`, a delete can be undone, and a storage with `hidesValues` is never read. Adapters for SharedPreferences, Hive and secure storage are in the `ispectify_db` example.
- **Deep links:** With `ISpectOptions.onOpenLink`, a tester opens a link in your app. Recent links show their parameters with sensitive ones masked.
- **Pinned network rules:** Call `ISpectNetworkRules.shared.restorePinned` with a storage before the first request, and "Keep after restart" saves a rule. A pinned rule is saved as typed, including a token in a mock.
- **Active changes:** The panel and the log viewer say what ISpect has changed, and "Reset all" puts it back. Changes are steps of the session and are listed in bug reports, without stored values. In code, record your own with `ISpectLogger.appChange`.
- **Limits:** An app without `darkTheme` stays light, and a `Theme` or `MediaQuery` of your app below ISpect wins over an override. Reduced motion only reaches code that reads `MediaQuery`. An action or an opened link cannot be undone.
