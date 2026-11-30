---
name: project_colorpicker_synthesized_move
description: ispect_layout color-picker/loupe jerks on touch release because the engine injects a synthesized PointerMove; not reproducible in flutter_test
metadata: 
  node_type: memory
  type: project
  originSessionId: bc972d8a-1046-4890-925d-f3b6e465fa7d
---

In `packages/ispect_layout`, the color-picker loupe jerked and committed a neighbouring colour on touch release. Root cause: on lift, the Flutter **engine** (`PointerDataPacketConverter`, C++) synthesizes a `PointerMoveEvent` to the slightly-shifted pointer-up position *before* the up event, carrying `synthesized: true`. That move updated `_pointerHoverPosition` → loupe jumped and sampled the wrong pixel. Most visible on thin borders / small swatches.

Fix: ignore synthesized moves in the `Listener.onPointerMove` (`if (e.synthesized) return;`) so only real finger movement drives the picker; `onTap` commits from `_pointerHoverPosition`, not the up-event position.

**Why it matters:** `flutter_test`'s `PointerEventConverter` does NOT synthesize this reconciliation move, so this whole class of pointer-release bug reproduces **only on a real engine/device build**, never in widget tests. Don't trust green widget tests to prove touch-release behaviour here.
