import 'package:flutter/services.dart';
import 'package:ispect_layout/src/inspector_controller.dart';
import 'package:ispect_layout/src/widgets/color_picker/utils.dart';
import 'package:ispect_layout/src/widgets/components/property_widgets.dart';
import 'package:ispect_layout/src/widgets/inspector_chrome.dart';
import 'package:ispect_layout/src/widgets/squircle.dart';
import 'package:ispect_layout/src/widgets/zoom/zoom_painter.dart';
import 'package:material_ui/material_ui.dart';

/// Floating bar at the bottom of the screen while [InspectorMode.colorPicker]
/// or [InspectorMode.zoom] is active.
///
/// Tapping the surface only locks the sample; the mode is resolved here. The
/// −/+ controls change the loupe scale on devices without a scroll wheel.
class InspectorActionsBar extends StatelessWidget {
  const InspectorActionsBar({
    super.key,
    required this.controller,
    this.footprintKey,
  });

  final InspectorController controller;

  final GlobalKey? footprintKey;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller.modeNotifier,
    builder: (context, mode, _) => switch (mode) {
      InspectorMode.colorPicker || InspectorMode.zoom => Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          key: footprintKey,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 8),
            child: _BarSurface(controller: controller, mode: mode),
          ),
        ),
      ),
      InspectorMode.none ||
      InspectorMode.inspector ||
      InspectorMode.compareSelect => const SizedBox.shrink(),
    },
  );
}

class _BarSurface extends StatelessWidget {
  const _BarSurface({required this.controller, required this.mode});

  final InspectorController controller;
  final InspectorMode mode;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: InspectorSquircle.decoration(
          color: scheme.surface,
          radius: 20,
          side: BorderSide(color: scheme.outlineVariant),
          shadows: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.center,
            children: [
              _ZoomStepper(controller: controller),
              if (mode == InspectorMode.colorPicker)
                _PickedColor(controller: controller, barContext: context),
              _ModeButtons(controller: controller, mode: mode),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeButtons extends StatelessWidget {
  const _ModeButtons({required this.controller, required this.mode});

  final InspectorController controller;
  final InspectorMode mode;

  @override
  Widget build(BuildContext context) {
    final labels = InspectorChrome.labelsOf(context);
    if (mode != InspectorMode.colorPicker) {
      return InspectorControlId(
        'done',
        child: FilledButton(
          onPressed: controller.cancelCurrentMode,
          child: Text(labels.done),
        ),
      );
    }
    return OverflowBar(
      spacing: 8,
      overflowSpacing: 8,
      overflowAlignment: OverflowBarAlignment.center,
      children: [
        InspectorControlId(
          'cancel',
          child: FilledButton.tonal(
            onPressed: controller.cancelCurrentMode,
            child: Text(labels.cancel),
          ),
        ),
        ValueListenableBuilder(
          valueListenable: controller.selectedColorStateNotifier,
          builder: (context, color, _) => InspectorControlId(
            'select',
            child: FilledButton(
              onPressed: color == null
                  ? null
                  : () => controller.confirmCurrentSelection(context: context),
              child: Text(labels.selectColor),
            ),
          ),
        ),
      ],
    );
  }
}

class _ZoomStepper extends StatelessWidget {
  const _ZoomStepper({required this.controller});

  final InspectorController controller;

  @override
  Widget build(BuildContext context) {
    final labels = InspectorChrome.labelsOf(context);
    return ValueListenableBuilder(
      valueListenable: controller.zoomScaleNotifier,
      builder: (context, scale, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InspectorControlId(
            'zoom-out',
            child: IconButton.filledTonal(
              onPressed: scale > controller.minZoomScale
                  ? controller.zoomOut
                  : null,
              icon: Icon(Icons.remove, semanticLabel: labels.zoomOut),
            ),
          ),
          Semantics(
            container: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 40),
              child: Text(
                formatZoomScale(scale),
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          InspectorControlId(
            'zoom-in',
            child: IconButton.filledTonal(
              onPressed: scale < controller.maxZoomScale
                  ? controller.zoomIn
                  : null,
              icon: Icon(Icons.add, semanticLabel: labels.zoomIn),
            ),
          ),
        ],
      ),
    );
  }
}

class _PickedColor extends StatelessWidget {
  const _PickedColor({required this.controller, required this.barContext});

  final InspectorController controller;
  final BuildContext barContext;

  void _copy(BuildContext context, String hex) {
    Clipboard.setData(ClipboardData(text: hex));
    HapticFeedback.lightImpact();
    final bar = barContext.findRenderObject()! as RenderBox;
    showInspectorMessage(
      context,
      content: Text(
        '${InspectorChrome.labelsOf(context).copied}: \u2066$hex\u2069',
      ),
      bottomClearance:
          MediaQuery.sizeOf(context).height - bar.localToGlobal(Offset.zero).dy,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labels = InspectorChrome.labelsOf(context);
    return ValueListenableBuilder(
      valueListenable: controller.selectedColorStateNotifier,
      builder: (context, color, _) {
        if (color == null) {
          return Text(
            labels.chooseColorHint,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          );
        }
        final hex = colorToDisplayHex(color);
        return InspectorControlId(
          'copy-color',
          child: FilledButton.tonal(
            onPressed: () => _copy(context, hex),
            style: const ButtonStyle(
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                ColorDot(color),
                Flexible(
                  child: Text(
                    hex,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Icon(Icons.content_copy, size: 16, semanticLabel: labels.copy),
              ],
            ),
          ),
        );
      },
    );
  }
}
