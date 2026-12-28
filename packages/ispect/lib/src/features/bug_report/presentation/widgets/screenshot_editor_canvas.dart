import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/features/bug_report/controllers/screenshot_editor_controller.dart';
import 'package:material_ui/material_ui.dart';

/// The picture of the screenshot editor with its marks.
class ScreenshotEditorCanvas extends StatefulWidget {
  const ScreenshotEditorCanvas({
    required this.controller,
    this.focusedIndex,
    super.key,
  });

  final ScreenshotEditorController controller;

  /// The mark whose area takes the focus when it appears.
  final int? focusedIndex;

  @override
  State<ScreenshotEditorCanvas> createState() => _ScreenshotEditorCanvasState();
}

class _ScreenshotEditorCanvasState extends State<ScreenshotEditorCanvas> {
  late final _provider = MemoryImage(widget.controller.image.png);

  @override
  void dispose() {
    unawaited(_provider.evict());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final controller = widget.controller;
      final picture = controller.size;
      final scale = math.min(
        constraints.maxWidth / picture.width,
        constraints.maxHeight / picture.height,
      );
      if (!(scale > 0) || !scale.isFinite) return const SizedBox.shrink();
      Offset toPicture(Offset local) => local / scale;
      final isHiding = controller.tool == ScreenshotTool.hide;

      return Center(
        child: SizedBox(
          key: const ValueKey('ispect-screenshot-editor-picture'),
          width: picture.width * scale,
          height: picture.height * scale,
          child: Semantics(
            identifier: 'ispect-screenshot-editor-canvas',
            explicitChildNodes: true,
            image: true,
            label: context.ispectL10n.reportScreenshot,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              dragStartBehavior: DragStartBehavior.down,
              onTapUp: isHiding
                  ? (details) =>
                        controller.hideAt(toPicture(details.localPosition))
                  : null,
              onPanStart: (details) =>
                  controller.beginAt(toPicture(details.localPosition)),
              onPanUpdate: (details) =>
                  controller.extendTo(toPicture(details.localPosition)),
              onPanEnd: (_) => controller.end(),
              onPanCancel: controller.end,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image(
                    image: _provider,
                    fit: BoxFit.fill,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                    errorBuilder: (context, _, __) => Center(
                      child: Text(context.ispectL10n.reportImageInvalid),
                    ),
                  ),
                  CustomPaint(painter: _MarksPainter(controller)),
                  for (final (number, area) in controller.hiddenAreas.indexed)
                    Positioned.fromRect(
                      key: ValueKey(area.index),
                      rect: Rect.fromLTRB(
                        area.rect.left * scale,
                        area.rect.top * scale,
                        area.rect.right * scale,
                        area.rect.bottom * scale,
                      ),
                      child: _AreaHandle(
                        controller: controller,
                        index: area.index,
                        number: number + 1,
                        takesFocus: area.index == widget.focusedIndex,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _MarksPainter extends CustomPainter {
  _MarksPainter(this.controller) : super(repaint: controller);

  final ScreenshotEditorController controller;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..scale(size.width / controller.size.width);
    ScreenshotEditorController.paintMarks(
      canvas,
      controller.marks,
      controller.size,
    );
  }

  @override
  bool shouldRepaint(_MarksPainter oldDelegate) => true;
}

class _AreaHandle extends StatefulWidget {
  const _AreaHandle({
    required this.controller,
    required this.index,
    required this.number,
    required this.takesFocus,
  });

  final ScreenshotEditorController controller;
  final int index;
  final int number;
  final bool takesFocus;

  @override
  State<_AreaHandle> createState() => _AreaHandleState();
}

class _AreaHandleState extends State<_AreaHandle> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
    if (!widget.takesFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _onFocusChange() => setState(() {});

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final step = widget.controller.step;
    final delta = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => Offset(-step, 0),
      LogicalKeyboardKey.arrowRight => Offset(step, 0),
      LogicalKeyboardKey.arrowUp => Offset(0, -step),
      LogicalKeyboardKey.arrowDown => Offset(0, step),
      _ => null,
    };
    if (delta == null) return KeyEventResult.ignored;
    HardwareKeyboard.instance.isShiftPressed
        ? widget.controller.resizeArea(widget.index, delta)
        : widget.controller.moveArea(widget.index, delta);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final controller = widget.controller;
    final index = widget.index;
    final step = controller.step;

    MapEntry<CustomSemanticsAction, VoidCallback> move(
      String label,
      Offset delta,
    ) => MapEntry(
      CustomSemanticsAction(label: label),
      () => controller.moveArea(index, delta),
    );
    MapEntry<CustomSemanticsAction, VoidCallback> resize(
      String label,
      Offset delta,
    ) => MapEntry(
      CustomSemanticsAction(label: label),
      () => controller.resizeArea(index, delta),
    );

    return Focus(
      focusNode: _focus,
      includeSemantics: false,
      onKeyEvent: _onKey,
      child: Semantics(
        container: true,
        identifier: 'ispect-screenshot-editor-area-${widget.number}',
        label: l10n.screenshotEditorArea(widget.number),
        focusable: true,
        focused: _focus.hasFocus,
        onFocus: _focus.requestFocus,
        customSemanticsActions: Map.fromEntries([
          move(l10n.screenshotEditorMoveLeft, Offset(-step, 0)),
          move(l10n.screenshotEditorMoveRight, Offset(step, 0)),
          move(l10n.screenshotEditorMoveUp, Offset(0, -step)),
          move(l10n.screenshotEditorMoveDown, Offset(0, step)),
          resize(l10n.screenshotEditorWider, Offset(step, 0)),
          resize(l10n.screenshotEditorNarrower, Offset(-step, 0)),
          resize(l10n.screenshotEditorTaller, Offset(0, step)),
          resize(l10n.screenshotEditorShorter, Offset(0, -step)),
        ]),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(
              color: Colors.white,
              width: _focus.hasFocus ? 3 : 1,
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}
