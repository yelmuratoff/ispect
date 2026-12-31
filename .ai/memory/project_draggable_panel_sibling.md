---
name: draggable-panel-sibling
description: "draggable_panel is the user's own package in a sibling repo; release flow, Flutter floor, and why ISpect hides its panel with `visible` instead of hide()/show()"
metadata:
  node_type: memory
  type: project
  originSessionId: bec350f1-9f26-48ce-b974-28276bdfd136
  modified: 2026-11-07T10:50:31.832Z
---

`draggable_panel` (the ISpect panel) is the user's own package, checked out beside this repo at `../draggable_panel` (github yelmuratoff/draggable_panel). Releases are linear commits on `main` (feature → `docs(changelog): add X` → `chore(release): bump version to X`, bump touches `pubspec.yaml` + README install line), no tags, published with `flutter pub publish`. 4.2.0 shipped 2026-11-07 with `DraggablePanel/DraggableActionPanel(visible:)` and a Flutter floor of 3.35 (4.x before it declared 3.32 but used `Matrix4.translateByDouble` and foundation's `@internal`, so it never built on 3.32). Its golden tests are tagged `golden` and only valid on one SDK; run `--exclude-tags golden` on the pin.

**Why:** ISpect used to hide the panel for its own sheets via `controller.hide()/show()` on the host-owned controller; a host `hide()` during a sheet was a no-op (draggable_panel doesn't notify when status is unchanged) and got undone on close. ISpect now passes `visible: !modalTracker.hasOpenModal` and exposes `ISpectPanelData.isVisible`.

**How to apply:** Never drive the host's `DraggablePanelController` phase from ISpect for transient UI; use `visible`. For a cross-repo change: develop with a temporary `dependency_overrides: draggable_panel: path: ../../../draggable_panel` in `packages/ispect/pubspec.yaml`, do not commit it, publish, wait for pub.dev to serve the version (minutes), then commit `chore(deps): require draggable_panel X` + `chore(web_logs_viewer): lock draggable_panel X` (relock on 3.35.7, see [[dual-sdk-verification]]). Shell `cd` into the sibling repo does not persist; use `git -C <path>` with the sandbox disabled for push.

**Follow-up (2026-12-31):** commit `0a62282` on the local, unpushed branch `fix/action-accessibility` in the sibling repo adds `PanelAction.toggled` / `PanelActionButton.toggled` and wraps labels at large text sizes. Once a version with it is published, pass `toggled: <mode is on>` on the performance, inspector and color picker actions in ISpect; leave it null on Logs and other plain actions.
