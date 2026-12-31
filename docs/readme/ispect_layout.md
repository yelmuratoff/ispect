<!-- partial:header -->

`ispect_layout` is a visual layout inspector for Flutter. Tap any widget at runtime to read its render box (size, constraints, padding, decoration, text styles, transform matrix, clip shape), or compare two widgets to measure the pixel gap between them.

A standalone package. It works on its own, without the rest of the [ISpect toolkit](#the-ispect-toolkit).

<div align="center">
  <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/text.png?raw=true" width="220" alt="Typography" />
  <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/rich_text.png?raw=true" width="220" alt="Rich text" />
  <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/borders.png?raw=true" width="220" alt="Borders and radii" />
  <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/gradient.png?raw=true" width="220" alt="Gradient" />
  <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/dark_gradient.png?raw=true" width="220" alt="Dark theme gradient" />
  <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/shadow_blur.png?raw=true" width="220" alt="Shadow and blur" />
  <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/network_image.png?raw=true" width="220" alt="Network image" />
  <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/rotated_box.png?raw=true" width="220" alt="Transform and clip" />
  <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/compare.png?raw=true" width="220" alt="Compare two widgets" />
  <img src="https://github.com/yelmuratoff/ispect/blob/main/assets/inspect/zoom.png?raw=true" width="220" alt="Zoom magnifier" />
</div>

## What it surfaces

- Render box: size, padding, constraints, hit-test path visualization.
- Decoration: color, per-side border, shadows (including `spreadRadius`), gradients (visual preview, stops, `begin` / `end`, `tileMode`), `DecorationImage`, and `ShapeDecoration` (shape, radius, shadows, gradient).
- Layout helpers: `Padding` insets, `ConstrainedBox` / `SizedBox` constraints, and `Align` / `Center` alignment with size factors.
- Border radius formatted per corner (TL, TR, BR, BL), collapsed when uniform. Elliptical radii rendered as `x×y`.
- Text: plain-text preview, span-by-span style breakdown, `didExceedMaxLines`, `maxLines`, `overflow`, `textScaler`.
- Render-object coverage: `RenderFlex`, `RenderStack`, `RenderWrap`, `RenderImage`, `RenderOpacity`, `RenderAnimatedOpacity`, `RenderPhysicalShape`, `RenderPhysicalModel`, `RenderFittedBox`, `RenderAspectRatio`, `RenderCustomPaint`, `RenderTransform` (matrix decomposition), `RenderBackdropFilter`, every `RenderClip*`, and `RenderEditable` (text fields).
- Wrapper ancestors: when the selection is wrapped in same-size proxies (Transform, ClipRRect, BackdropFilter, Opacity, FittedBox, and the rest), each ancestor's properties appear as a separate sub-section.
- Compare mode: tap Compare (or press `Alt+Y`) and pick a second widget to see horizontal and vertical gaps or LTRB offsets with a visual overlay.
- Color picker with pixel-level sampling, `ColorScheme` hints, a zoom/magnifier overlay, and physical-keyboard shortcuts.

### Profile and release builds

Everything above is read from public render-object state, so it works in profile and release builds compiled with `ISPECT_ENABLED` (pass `isEnabled: true`; the inspector is off by default in release). Two limitations remain:

- `--obfuscate` mangles type names, so render-object labels, breadcrumb chips, `clipper` / `painter` / `shape` values, and `SvgPicture` detection show obfuscated names.
- `ColorFilter.mode(...)` and `ColorFilter.matrix(...)` on a `DecorationImage` or `SvgPicture` show as `ColorFilter` in release; `dart:ui` exposes no accessors for their color, blend mode, or matrix.

## Install

```yaml
dependencies:
  ispect_layout: ^{{version}}
  material_ui: ^1.11.0
```

## Quick start

Enable diagnostics explicitly in internal builds:

```bash
flutter run --dart-define=ISPECT_ENABLED=true
```

```dart
import 'package:ispect_layout/ispect_layout.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  runApp(
    MaterialApp(
      home: const MyApp(),
      builder: (context, child) => Inspector(
        isEnabled: true,
        child: child!,
      ),
    ),
  );
}
```

`ISPECT_ENABLED` is the absolute compile-time gate. `isEnabled` is only an
additional runtime switch and cannot turn the inspector on when the build flag
is omitted.

Tap the widget-inspector FAB to start selecting. Tap the Compare icon (or press `Alt+Y`) to lock the current selection, then tap a second widget to see the pixel distance.

## Defaults and configuration

Default keyboard shortcuts are chosen so they do not collide with normal typing:

- `Alt+W`, widget inspector.
- `Alt+Y`, compare the selected widget with another widget.
- `Alt+C`, color picker.
- `Alt+Z`, zoom overlay.
- `Esc`, leave the current mode. In compare mode it returns to the widget inspector.

Panel state and value precision are configured on `Inspector` itself:

```dart
Inspector(
  isEnabled: true,
  initialPanelExpanded: false,
  decimalPlaces: 3,
  maxRenderTreeClipboardCharacters: 100000,
  child: child!,
)
```

`maxRenderTreeClipboardCharacters` bounds the final render-tree text copied
from the selection panel. Its balanced default is 10,000 characters. Set a
smaller value for constrained test devices or raise it, up to the finite
host-protection ceiling, for controlled internal sessions. When you provide an
`InspectorController`, configure the limit on that controller instead.

The inspector's own controls keep their colors over any app. Change them with
`InspectorTheme`, and translate their texts with `InspectorLabels`:

```dart
Inspector(
  theme: const InspectorTheme(chromeAccentColor: Color(0xFF00796B)),
  labels: const InspectorLabels(cancel: 'Abbrechen', selectColor: 'Auswählen'),
  child: child!,
)
```

Texts you leave out stay in English, and so do the names of Flutter properties.
Inside `ispect`, the inspector follows the ISpect theme and language on its own.

For custom multi-key shortcuts, pass `ShortcutActivator`s to `InspectorController`:

```dart
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:ispect_layout/ispect_layout.dart';

final controller = InspectorController(
  zoomShortcutActivators: const [
    SingleActivator(LogicalKeyboardKey.keyZ, alt: true, meta: true),
  ],
  colorPickerShortcutActivators: const [
    SingleActivator(LogicalKeyboardKey.keyC, control: true, alt: true),
  ],
);

Inspector(
  controller: controller,
  child: child!,
)
```

See [`example/lib/showcase_example.dart`](https://github.com/yelmuratoff/ispect/blob/main/packages/ispect_layout/example/lib/showcase_example.dart) for a tour of every render-object type the inspector handles.

## Attribution

Forked from [`inspector`](https://github.com/kekland/inspector) by Erzhan (kekland), with thanks for the original work. The fork continues the package with expanded render-object coverage, a wrapper-ancestors section, richer decoration breakdowns, image-source introspection, an input-fields inspector, and a refactored architecture. Inspired by [inspx](https://github.com/raunofreiberg/inspx).

<!-- partial:install_matrix -->

<!-- partial:footer -->
