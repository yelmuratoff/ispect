---
name: project-ux-audit-8-0
description: UX/UI audit of the 8.0.0 screens from 2026-12-30, with 15 open findings; the maintainer has not chosen what to fix yet
type: project
---

Audit of the screens added after 7.2.0, done on 2026-12-30 with widget tests and an app on an Android emulator. Nothing is fixed yet, and the maintainer has not replied to it. The advice given was to start with items 1-6.

**Breaks a task:**

1. System Back on an open ISpect page closes the app. `_ISpectNavigationHost.build` in `inspector_builder.dart` adds its `BackButtonListener` only when `Router.maybeOf(context)` finds a router, but `MaterialApp.builder` sits above the router. Same result with a plain `MaterialApp`.
2. All filled buttons have one color: `ispect_theme_data.dart` sets `WidgetStatePropertyAll`, so a destructive or disabled button looks like the main one.
3. A switch in the off state is almost invisible (contrast 1.3-1.4).
4. Removing a network rule and "Reset all" have no undo.
5. The paused request screen does not make clear which request is paused.

**Gets in the way:**

6. File history lives in the cache directory. After Android clears it, writing does not recover until a restart, and "Retry" does nothing.
7. Rows in the rule list do not show what the rule matches.
8. The rule editor has six ungrouped fields, and an empty form matches every request.
9. The Tools screen shows no state and no explanations.
10. Storage shows keys without values and has no Copy.
11. The bug report opens only from the panel, and its validation scroll hides the field label.
12. Contrast: 3.68 for white on the dark primary, 1.89 for the warning color on light.
13. A long Russian title breaks inside a word, and the log counter is cut off.
14. At 200% text size the chips touch and the banner takes up to a third of the screen.
15. `compact` BLoC logs show `Object` as the type. 7.0 does the same.

**Not checked:** screen readers, keyboard, RTL, animation, the screenshot editor, sending a report, the HTTP composer.

**How to apply:** re-check an item in the code before fixing it, and remove it from this list once the fix is in `main`. Read [[project_audit_fences]] first.
