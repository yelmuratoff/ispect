import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:ispect_layout/src/inspector_controller.dart';
import 'package:ispect_layout/src/ispect_layout_enabled.dart';
import 'package:ispect_layout/src/labels.dart';
import 'package:ispect_layout/src/theme.dart';
import 'package:ispect_layout/src/widgets/ignore_tap_gesture.dart';
import 'package:ispect_layout/src/widgets/inspector_chrome.dart';
import 'package:ispect_layout/src/widgets/zoom/zoom_overlay.dart';
import 'package:ispect_layout/src/widgets/zoomable_color_picker/zoomable_color_picker.dart';
import 'package:material_ui/material_ui.dart';

import './widgets/panel/inspector_actions_bar.dart';
import './widgets/panel/inspector_panel.dart';
import 'widgets/inspector/overlay.dart';
import 'widgets/multi_value_listenable.dart';

/// [Inspector] can wrap any [child], and will display its control panel and
/// information overlay on top of that [child].
///
/// You should use [Inspector] as a wrapper to [WidgetsApp.builder] or
/// [MaterialApp.builder].
///
/// The compile-time [kISpectLayoutEnabled] gate must be enabled first.
/// [isEnabled] is an additional runtime switch and cannot bypass an omitted
/// `ISPECT_ENABLED` build flag. When the flag is present and [isEnabled] is
/// [null], the inspector defaults to enabled outside release mode.
///
/// [isPanelVisible] controls the visibility of the control panel - setting it
/// to [false] will hide the panel, but the other functionality can still be
/// accessed through keyboard shortcuts. If you want to disable the inspector
/// entirely, use [isEnabled]. [initialPanelExpanded] controls whether the
/// visible panel starts expanded or collapsed.
class Inspector extends StatefulWidget {
  const Inspector({
    super.key,
    required this.child,
    this.controller,
    this.alignment = Alignment.center,
    this.isPanelVisible = true,
    this.initialPanelExpanded = true,
    this.isEnabled,
    this.decimalPlaces = 2,
    this.maxRenderTreeClipboardCharacters = 10000,
    this.theme,
    this.labels,
    this.panelBuilder,
    this.underlay,
  }) : assert(decimalPlaces >= 0, 'decimalPlaces must be >= 0'),
       assert(
         maxRenderTreeClipboardCharacters > 0 &&
             maxRenderTreeClipboardCharacters <=
                 InspectorController.maxAllowedRenderTreeClipboardCharacters,
         'maxRenderTreeClipboardCharacters must be between 1 and '
         '${InspectorController.maxAllowedRenderTreeClipboardCharacters}',
       );

  final Widget child;
  final InspectorController? controller;
  final bool isPanelVisible;
  final bool initialPanelExpanded;
  final Alignment alignment;
  final bool? isEnabled;
  final int decimalPlaces;

  /// Maximum final character count copied by the render-tree action.
  ///
  /// Ignored when [controller] is supplied; configure the controller instead.
  final int maxRenderTreeClipboardCharacters;

  /// Overlay accent colours. When non-null and no [controller] is provided,
  /// this is forwarded to the internally-created [InspectorController].
  /// Ignored if [controller] is supplied (set it there instead).
  final InspectorTheme? theme;

  /// Texts of the inspector's controls, English when null.
  ///
  /// Ignored when [controller] is supplied; set them on the controller instead.
  final InspectorLabels? labels;

  final Widget Function(
    BuildContext context,
    InspectorController controller,
    Widget child,
  )?
  panelBuilder;

  /// A widget painted above [child] and below the inspector's own controls.
  ///
  /// It fills the inspector's area, stays out of color picker and magnifier
  /// captures, and is shown while the inspector is disabled too.
  final Widget? underlay;

  @override
  InspectorState createState() => InspectorState();
}

class InspectorState extends State<Inspector> {
  bool _isPanelVisible = false;
  Size? _lastObservedSize;
  InspectorMode? _heldShortcutMode;
  final GlobalKey _childKey = GlobalKey();
  final GlobalKey _underlayKey = GlobalKey();

  bool get isPanelVisible => _isPanelVisible;

  void togglePanelVisibility() {
    if (!_isEnabled) return;
    setState(() => _isPanelVisible = !_isPanelVisible);
  }

  final _actionsBarKey = GlobalKey();

  late InspectorController _controller;
  InspectorController get controller => _controller;

  static const _enterInspectorIntent = _EnterInspectorIntent();
  static const _enterColorPickerIntent = _EnterColorPickerIntent();
  static const _toggleCompareIntent = _ToggleCompareIntent();
  static const _enterZoomIntent = _EnterZoomIntent();

  @override
  void initState() {
    _isPanelVisible = widget.isPanelVisible;
    super.initState();

    _controller =
        widget.controller ??
        InspectorController(
          isEnabled: _isEnabled,
          decimalPlaces: widget.decimalPlaces,
          maxRenderTreeClipboardCharacters:
              widget.maxRenderTreeClipboardCharacters,
          theme: widget.theme ?? InspectorTheme.defaults,
          labels: widget.labels,
        );
  }

  @override
  void didUpdateWidget(covariant Inspector oldWidget) {
    super.didUpdateWidget(oldWidget);

    final controllerChanged = oldWidget.controller != widget.controller;
    final isEnabledChanged = oldWidget.isEnabled != widget.isEnabled;
    final decimalPlacesChanged =
        oldWidget.decimalPlaces != widget.decimalPlaces &&
        widget.controller == null;
    final clipboardLimitChanged =
        oldWidget.maxRenderTreeClipboardCharacters !=
            widget.maxRenderTreeClipboardCharacters &&
        widget.controller == null;

    if (controllerChanged ||
        isEnabledChanged ||
        decimalPlacesChanged ||
        clipboardLimitChanged) {
      // Dispose the previous controller only if we owned it (created
      // internally). A user-supplied controller must be disposed by the user.
      if (oldWidget.controller == null) {
        _controller.dispose();
      }
      _controller =
          widget.controller ??
          InspectorController(
            isEnabled: _isEnabled,
            decimalPlaces: widget.decimalPlaces,
            maxRenderTreeClipboardCharacters:
                widget.maxRenderTreeClipboardCharacters,
            theme: widget.theme ?? InspectorTheme.defaults,
            labels: widget.labels,
          );
    } else if (widget.controller == null) {
      if (oldWidget.theme != widget.theme) {
        _controller.theme = widget.theme ?? InspectorTheme.defaults;
      }
      if (oldWidget.labels != widget.labels) {
        _controller.labels = widget.labels;
      }
    }

    if (widget.isPanelVisible != oldWidget.isPanelVisible) {
      _isPanelVisible = widget.isPanelVisible;
    }
  }

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  /// Re-captures the pixel snapshot when the surface the picker / loupe is
  /// sampling from gets resized. Without this, on desktop / web the cached
  /// image is taken once at mode entry and the loupe keeps showing stale
  /// pixels at stale positions after a window resize or orientation change.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.maybeSizeOf(context);
    if (size == null) return;
    final previous = _lastObservedSize;
    _lastObservedSize = size;
    if (previous != null && previous != size) {
      _controller.invalidateCapturedImage();
    }
  }

  /// The compile-time gate is absolute. [widget.isEnabled] can only further
  /// restrict an enabled diagnostics build.
  bool get _isEnabled =>
      kISpectLayoutEnabled &&
      ((widget.isEnabled == null && !kReleaseMode) ||
          (widget.isEnabled != null && widget.isEnabled!));

  @override
  Widget build(BuildContext context) {
    if (!kISpectLayoutEnabled) return widget.child;

    final child = KeyedSubtree(key: _childKey, child: widget.child);
    final underlay = switch (widget.underlay) {
      final underlay? => Positioned.fill(
        child: KeyedSubtree(key: _underlayKey, child: underlay),
      ),
      null => null,
    };
    if (!_isEnabled) {
      if (underlay == null) return child;
      return Stack(
        alignment: Alignment.topLeft,
        fit: StackFit.passthrough,
        children: [child, underlay],
      );
    }

    final content = Stack(
      key: _controller.stackKey,
      children: [
        Align(
          alignment: widget.alignment,
          child: ValueListenableBuilder<InspectorMode>(
            valueListenable: _controller.modeNotifier,
            builder: (context, mode, _) {
              final isIgnoringPointer = mode != InspectorMode.none;

              return MouseRegion(
                onExit: (e) => _controller.onPointerExit(e.position),
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerUp: (e) => _controller.onTap(e.position, context),
                  onPointerMove: (e) {
                    // On touch release the engine injects a synthesized move to
                    // the shifted up position before the up event - ignore it
                    // so the loupe holds steady and samples the real pixel.
                    if (e.synthesized) return;
                    _controller.onPointerMove(e.position, context);
                  },
                  onPointerDown: (e) =>
                      _controller.onPointerMove(e.position, context),
                  onPointerHover: (e) =>
                      _controller.onPointerHoverDebounced(e.position, context),
                  onPointerSignal: (event) {
                    if (event is PointerScrollEvent) {
                      _controller.onPointerScroll(event);
                    }
                  },
                  child: RepaintBoundary(
                    key: controller.repaintBoundaryKey,
                    child: Stack(
                      children: [
                        KeyedSubtree(
                          key: controller.ignoringPointerKey,
                          child: child,
                        ),
                        if (isIgnoringPointer)
                          const Positioned.fill(child: IgnoreTapGesture()),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        ?underlay,
        Positioned.fill(
          child: InspectorChrome(
            controller: _controller,
            child: Stack(
              children: [
                _ColorPickerLayer(
                  controller: _controller,
                  actionsBarKey: _actionsBarKey,
                ),
                _InspectLayer(controller: _controller),
                _ZoomLayer(controller: _controller),
                InspectorActionsBar(
                  controller: _controller,
                  footprintKey: _actionsBarKey,
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final keyboardAwareContent = Shortcuts(
      shortcuts: _buildShortcuts(),
      child: Actions(
        actions: {
          _EnterInspectorIntent: CallbackAction<_EnterInspectorIntent>(
            onInvoke: (_) {
              _enterHeldShortcut(
                InspectorMode.inspector,
                () => _controller.handleInspectorShortcut(true),
              );
              return null;
            },
          ),
          _EnterColorPickerIntent: CallbackAction<_EnterColorPickerIntent>(
            onInvoke: (_) {
              _enterHeldShortcut(
                InspectorMode.colorPicker,
                () => _controller.handleColorPickerShortcut(true),
              );
              return null;
            },
          ),
          _ToggleCompareIntent: CallbackAction<_ToggleCompareIntent>(
            onInvoke: (_) {
              _controller.handleCompareShortcut();
              return null;
            },
          ),
          _EnterZoomIntent: CallbackAction<_EnterZoomIntent>(
            onInvoke: (_) {
              _enterHeldShortcut(
                InspectorMode.zoom,
                () => _controller.handleZoomShortcut(true),
              );
              return null;
            },
          ),
        },
        // Not autofocus - the inspector should never steal focus from
        // TextFields or other interactive descendants. Shortcuts still fire
        // as long as the focus tree includes this node, which it always does
        // (the Focus sits above the whole app tree).
        child: Focus(
          skipTraversal: true,
          onKeyEvent: _handleKeyEvent,
          child: content,
        ),
      ),
    );

    if (widget.panelBuilder != null) {
      return widget.panelBuilder!(context, _controller, keyboardAwareContent);
    }

    return Stack(
      children: [
        keyboardAwareContent,
        if (_isPanelVisible)
          Align(
            alignment: Alignment.centerRight,
            // InspectorPanel subscribes to modeNotifier internally.
            child: InspectorPanel(
              controller: _controller,
              initialIsVisible: widget.initialPanelExpanded,
            ),
          ),
      ],
    );
  }

  Map<ShortcutActivator, Intent> _buildShortcuts() {
    final shortcuts = <ShortcutActivator, Intent>{};

    for (final activator
        in _controller.effectiveWidgetInspectorShortcutActivators) {
      shortcuts.putIfAbsent(activator, () => _enterInspectorIntent);
    }

    for (final activator
        in _controller.effectiveWidgetInspectAndCompareShortcutActivators) {
      shortcuts.putIfAbsent(activator, () => _toggleCompareIntent);
    }

    for (final activator
        in _controller.effectiveColorPickerShortcutActivators) {
      shortcuts.putIfAbsent(activator, () => _enterColorPickerIntent);
    }

    for (final activator in _controller.effectiveZoomShortcutActivators) {
      shortcuts.putIfAbsent(activator, () => _enterZoomIntent);
    }

    return shortcuts;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final state = HardwareKeyboard.instance;

    if (_controller.acceptsWidgetInspectorShortcut(event, state) ||
        _controller.acceptsCompareShortcut(event, state) ||
        _controller.acceptsColorPickerShortcut(event, state) ||
        _controller.acceptsZoomShortcut(event, state)) {
      return KeyEventResult.ignored;
    }

    if (event is KeyUpEvent && _releaseHeldShortcut(state)) {
      return KeyEventResult.handled;
    }

    if (_isRepeatFromShortcut(event, state)) {
      return KeyEventResult.handled;
    }

    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        _controller.modeNotifier.value != InspectorMode.none) {
      _leaveMode();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _leaveMode() {
    if (_controller.modeNotifier.value == InspectorMode.compareSelect) {
      _controller.exitCompareMode();
    } else {
      _controller.setMode(InspectorMode.none);
    }
  }

  void _enterHeldShortcut(InspectorMode mode, VoidCallback enter) {
    final previousMode = _controller.modeNotifier.value;
    enter();
    final entered =
        previousMode != mode && _controller.modeNotifier.value == mode;
    _heldShortcutMode = entered ? mode : null;
  }

  bool _releaseHeldShortcut(HardwareKeyboard state) {
    final heldMode = _heldShortcutMode;
    if (heldMode == null || _isHeldShortcutPressed(heldMode, state)) {
      return false;
    }
    _heldShortcutMode = null;
    if (_controller.modeNotifier.value != heldMode) return false;
    _controller.setMode(InspectorMode.none);
    return true;
  }

  bool _isHeldShortcutPressed(InspectorMode mode, HardwareKeyboard state) {
    switch (mode) {
      case InspectorMode.inspector:
        return _controller.isWidgetInspectorShortcutStillPressed(state);
      case InspectorMode.colorPicker:
        return _controller.isColorPickerShortcutStillPressed(state);
      case InspectorMode.zoom:
        return _controller.isZoomShortcutStillPressed(state);
      case InspectorMode.none:
      case InspectorMode.compareSelect:
        return false;
    }
  }

  bool _isRepeatFromShortcut(KeyEvent event, HardwareKeyboard state) =>
      event is KeyRepeatEvent &&
      ((_controller.modeNotifier.value == InspectorMode.inspector &&
              _controller.isWidgetInspectorShortcutStillPressed(state)) ||
          (_controller.modeNotifier.value == InspectorMode.colorPicker &&
              _controller.isColorPickerShortcutStillPressed(state)) ||
          (_controller.modeNotifier.value == InspectorMode.zoom &&
              _controller.isZoomShortcutStillPressed(state)));
}

double _zoomSizeProgress(double zoomScale) =>
    ((zoomScale - 2.0) / 10.0).clamp(0.0, 1.0);

class _ColorPickerLayer extends StatelessWidget {
  const _ColorPickerLayer({
    required this.controller,
    required this.actionsBarKey,
  });

  final InspectorController controller;
  final GlobalKey actionsBarKey;

  // Picker disc canvas size - image-only area; the visible disc is +40 px
  // wider on each axis because the rings are painted outside the canvas.
  // Tuned so the total visible disc lands roughly where the previous
  // in-canvas-rings version was (overlay ~128–246).
  static const double _overlayMinSize = 88;
  static const double _overlayMaxSize = 206;
  static const double _overlayOffsetY = 16;

  // Approximate HUD chip footprint and the gap it sits at from the disc.
  // Gap includes the +20 px ring stack drawn outside the disc canvas, so the
  // fit-test mirrors what _hudPositioned actually does in the overlay.
  static const double _hudWidth = 124;
  static const double _hudHeight = 32;
  static final double _hudAxialGap =
      ZoomableColorPickerStyle.defaults.hudAxialGap;
  static final double _hudLateralGap =
      ZoomableColorPickerStyle.defaults.hudLateralGap;

  @override
  Widget build(BuildContext context) {
    return MultiValueListenableBuilder(
      valueListenables: [
        controller.modeNotifier,
        controller.selectedColorOffsetNotifier,
        controller.selectedColorStateNotifier,
        controller.selectedColorImageOffsetNotifier,
        controller.byteDataStateNotifier,
        controller.zoomScaleNotifier,
      ],
      builder: (context) {
        final mode = controller.modeNotifier.value;
        if (mode != InspectorMode.colorPicker) {
          return const SizedBox.shrink();
        }

        final offset = controller.selectedColorOffsetNotifier.value;
        final color = controller.selectedColorStateNotifier.value;
        final image = controller.image;
        final zoomScale = controller.zoomScaleNotifier.value;
        final screenSize = MediaQuery.sizeOf(context);
        final overlaySize = ui.lerpDouble(
          _overlayMinSize,
          _overlayMaxSize,
          _zoomSizeProgress(zoomScale),
        )!;

        // Image can be null briefly after a window resize / orientation
        // change while the snapshot is being re-captured. Bail until the
        // next frame rather than dereferencing it.
        if (offset == null || color == null || image == null) {
          return const SizedBox.shrink();
        }

        final pickerLeft = offset.dx.clamp(0.0, screenSize.width - overlaySize);
        final actionsBarHeight = _actionsBarHeight;
        final pickerTop = (offset.dy - overlaySize - _overlayOffsetY).clamp(
          0.0,
          math.max<double>(
            0.0,
            screenSize.height - actionsBarHeight - overlaySize,
          ),
        );

        // Pick the side of the disc where the HUD chip fully fits in
        // the on-screen bounds (minus the bottom action-bar / safe area).
        // Priority: above (default) → right → left → below - "below" is
        // last because the user's finger lives there.
        final placement = _resolveHudPlacement(
          pickerLeft: pickerLeft,
          pickerTop: pickerTop,
          overlaySize: overlaySize,
          screenSize: screenSize,
          bottomReserved: actionsBarHeight,
        );

        return Positioned(
          left: pickerLeft,
          top: pickerTop,
          child: ZoomableColorPickerOverlay(
            color: color,
            image: image,
            imageOffset:
                controller.selectedColorImageOffsetNotifier.value ??
                Offset.zero,
            overlaySize: overlaySize,
            zoomScale: zoomScale,
            pixelRatio: MediaQuery.devicePixelRatioOf(context),
            hudPlacement: placement,
          ),
        );
      },
    );
  }

  double get _actionsBarHeight =>
      switch (actionsBarKey.currentContext?.findRenderObject()) {
        final RenderBox bar when bar.hasSize => bar.size.height,
        _ => 0,
      };

  /// Picks the first placement (in priority order) where the HUD chip's full
  /// bounding box is on-screen. Falls back to [HudPlacement.above] if no
  /// side fits - the chip will clip, but at least one fixed side is chosen
  /// (rather than disappearing) so the user can still nudge the picker.
  static HudPlacement _resolveHudPlacement({
    required double pickerLeft,
    required double pickerTop,
    required double overlaySize,
    required Size screenSize,
    required double bottomReserved,
  }) {
    final bottomLimit = screenSize.height - bottomReserved;
    final centerX = pickerLeft + overlaySize / 2;
    final centerY = pickerTop + overlaySize / 2;

    bool fitsHorizontally(double centerX) {
      final left = centerX - _hudWidth / 2;
      return left >= 0 && left + _hudWidth <= screenSize.width;
    }

    bool fitsVertically(double centerY) {
      final top = centerY - _hudHeight / 2;
      return top >= 0 && top + _hudHeight <= bottomLimit;
    }

    final fitsAbove =
        pickerTop - _hudAxialGap - _hudHeight >= 0 && fitsHorizontally(centerX);
    final fitsBelow =
        pickerTop + overlaySize + _hudAxialGap + _hudHeight <= bottomLimit &&
        fitsHorizontally(centerX);
    final fitsRight =
        pickerLeft + overlaySize + _hudLateralGap + _hudWidth <=
            screenSize.width &&
        fitsVertically(centerY);
    final fitsLeft =
        pickerLeft - _hudLateralGap - _hudWidth >= 0 && fitsVertically(centerY);

    if (fitsAbove) return HudPlacement.above;
    if (fitsRight) return HudPlacement.right;
    if (fitsLeft) return HudPlacement.left;
    if (fitsBelow) return HudPlacement.below;
    return HudPlacement.above;
  }
}

class _InspectLayer extends StatelessWidget {
  const _InspectLayer({required this.controller});

  final InspectorController controller;

  @override
  Widget build(BuildContext context) {
    return MultiValueListenableBuilder(
      valueListenables: [
        controller.modeNotifier,
        controller.currentRenderBoxNotifier,
        controller.hoveredRenderBoxNotifier,
        controller.comparedRenderBoxNotifier,
        controller.themeNotifier,
      ],
      builder: (context) {
        final mode = controller.modeNotifier.value;
        if (!mode.isInspecting) {
          return const SizedBox.shrink();
        }

        final isCompareActive = mode == InspectorMode.compareSelect;
        final onCompare = controller.isWidgetInspectAndCompareEnabled
            ? (isCompareActive
                  ? controller.exitCompareMode
                  : controller.enterCompareMode)
            : null;

        return LayoutBuilder(
          builder: (context, constraints) => InspectorOverlay(
            size: constraints.biggest,
            boxInfo: controller.currentRenderBoxNotifier.value,
            hoveredBoxInfo: controller.hoveredRenderBoxNotifier.value,
            comparedBoxInfo: controller.comparedRenderBoxNotifier.value,
            onCompare: onCompare,
            isCompareActive: isCompareActive,
            decimalPlaces: controller.decimalPlaces,
            maxRenderTreeClipboardCharacters:
                controller.maxRenderTreeClipboardCharacters,
            theme: controller.theme,
            onSelectFromPath: controller.selectFromPath,
          ),
        );
      },
    );
  }
}

class _ZoomLayer extends StatelessWidget {
  const _ZoomLayer({required this.controller});

  final InspectorController controller;

  @override
  Widget build(BuildContext context) {
    return MultiValueListenableBuilder(
      valueListenables: [
        controller.modeNotifier,
        controller.zoomImageOffsetNotifier,
        controller.zoomOverlayOffsetNotifier,
        controller.byteDataStateNotifier,
        controller.zoomScaleNotifier,
      ],
      builder: (context) {
        final mode = controller.modeNotifier.value;
        if (mode != InspectorMode.zoom) return const SizedBox.shrink();

        final offset = controller.zoomOverlayOffsetNotifier.value;
        final imageOffset = controller.zoomImageOffsetNotifier.value;
        final byteData = controller.byteDataStateNotifier.value;
        final zoomScale = controller.zoomScaleNotifier.value;

        if (offset == null || byteData == null || imageOffset == null) {
          return const SizedBox.shrink();
        }

        final overlaySize = ui
            .lerpDouble(128.0, 256.0, _zoomSizeProgress(zoomScale))!
            .toDouble();
        final screenSize = MediaQuery.sizeOf(context);
        final left = (offset.dx - overlaySize / 2).clamp(
          0.0,
          screenSize.width - overlaySize,
        );
        final top = (offset.dy - overlaySize / 2).clamp(
          0.0,
          screenSize.height - overlaySize,
        );

        return Positioned(
          left: left,
          top: top,
          child: IgnorePointer(
            child: ZoomOverlayWidget(
              image: controller.image!,
              imageOffset: imageOffset,
              overlaySize: overlaySize,
              zoomScale: zoomScale,
              pixelRatio: MediaQuery.of(context).devicePixelRatio,
            ),
          ),
        );
      },
    );
  }
}

class _EnterInspectorIntent extends Intent {
  const _EnterInspectorIntent();
}

class _EnterColorPickerIntent extends Intent {
  const _EnterColorPickerIntent();
}

class _ToggleCompareIntent extends Intent {
  const _ToggleCompareIntent();
}

class _EnterZoomIntent extends Intent {
  const _EnterZoomIntent();
}
