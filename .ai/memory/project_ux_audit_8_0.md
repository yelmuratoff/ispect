---
name: project-ux-audit-8-0
description: UX/UI audit of the 8.0.0 screens from 2026-12-30; 12 of 15 findings are fixed on the local branch fix/log-viewer-views, items 1, 6 and 15 are open
type: project
---

Audit of the screens added after 7.2.0, done on 2026-12-30 with widget tests and an app on an Android emulator. On 2026-12-31 the maintainer chose to fix the visual findings, together with a second pass over every ISpect screen, the layout inspector, the color picker and the performance overlay. That work is on the local branch `fix/log-viewer-views`, which is not pushed: the maintainer is still reviewing it and will say when to push.

**Open, not chosen yet** (numbers from the original list):

1. System Back on an open ISpect page closes the app. `_ISpectNavigationHost.build` in `inspector_builder.dart` adds its `BackButtonListener` only when `Router.maybeOf(context)` finds a router, but `MaterialApp.builder` sits above the router. Same result with a plain `MaterialApp`.
6. File history lives in the cache directory. After Android clears it, writing does not recover until a restart, and "Retry" does nothing.
15. `compact` BLoC logs show `Object` as the type. 7.0 does the same.

**Decided while fixing:** names of Flutter properties in the inspector's details panel (`size`, `padding`, `Typography`) stay in English in every language, because they match the code.

**Not checked:** screen readers and keyboard on a device, RTL, hover, animation.

**How to apply:** re-check an item in the code before fixing it, and remove it from this list once the fix is in `main`. Read [[project_audit_fences]] first.
