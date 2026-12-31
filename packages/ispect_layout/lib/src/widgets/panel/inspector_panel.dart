import 'package:ispect_layout/src/inspector_controller.dart';
import 'package:ispect_layout/src/widgets/inspector_chrome.dart';
import 'package:ispect_layout/src/widgets/multi_value_listenable.dart';
import 'package:material_ui/material_ui.dart';

class InspectorPanel extends StatefulWidget {
  const InspectorPanel({
    super.key,
    required this.controller,
    this.initialIsVisible = true,
  });

  final InspectorController controller;
  final bool initialIsVisible;

  @override
  State<InspectorPanel> createState() => _InspectorPanelState();
}

class _InspectorPanelState extends State<InspectorPanel> {
  late bool _isVisible;

  InspectorController get controller => widget.controller;

  Color get _activeColor => controller.theme.chromeAccentColor;
  Color get _surfaceColor => controller.theme.chromeSurfaceColor;
  Color get _onSurfaceColor => controller.theme.chromeOnSurfaceColor;
  Color get _onActiveColor => controller.theme.chromeOnAccentColor;

  @override
  void initState() {
    super.initState();
    _isVisible = widget.initialIsVisible;
  }

  @override
  void didUpdateWidget(covariant InspectorPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialIsVisible != widget.initialIsVisible) {
      _isVisible = widget.initialIsVisible;
    }
  }

  void _toggleVisibility() {
    setState(() => _isVisible = !_isVisible);
  }

  IconData get _visibilityButtonIcon {
    if (_isVisible) return Icons.chevron_right;

    final mode = controller.modeNotifier.value;
    switch (mode) {
      case InspectorMode.inspector:
        return Icons.format_shapes;
      case InspectorMode.compareSelect:
        return Icons.format_shapes;
      case InspectorMode.colorPicker:
        return Icons.colorize;
      case InspectorMode.zoom:
        return Icons.zoom_in;
      case InspectorMode.none:
        return Icons.chevron_left;
    }
  }

  Color get _visibilityButtonBackgroundColor {
    if (_isVisible) return _surfaceColor;

    if (controller.modeNotifier.value != InspectorMode.none) {
      return _activeColor;
    }

    return _surfaceColor;
  }

  Color get _visibilityButtonForegroundColor {
    if (_isVisible) return _onSurfaceColor;

    if (controller.modeNotifier.value != InspectorMode.none) {
      return _onActiveColor;
    }

    return _onSurfaceColor;
  }

  @override
  Widget build(BuildContext context) {
    // Subscribe locally so the panel updates correctly when used outside
    // Inspector.build (e.g., via a custom panelBuilder that doesn't wrap
    // InspectorPanel in its own ValueListenableBuilder).
    return MultiValueListenableBuilder(
      valueListenables: [
        controller.modeNotifier,
        controller.themeNotifier,
        controller.labelsNotifier,
      ],
      builder: _build,
    );
  }

  Widget _build(BuildContext context) {
    final mode = controller.modeNotifier.value;
    final labels = controller.labels;

    final height =
        16.0 +
        (controller.isWidgetInspectorEnabled ? 56.0 : 0.0) +
        (controller.isColorPickerEnabled ? 64.0 : 0.0) +
        (controller.isZoomEnabled ? 64.0 : 0.0);

    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          InspectorControlId(
            'toggle-panel',
            child: FloatingActionButton(
              mini: true,
              onPressed: _toggleVisibility,
              backgroundColor: _visibilityButtonBackgroundColor,
              foregroundColor: _visibilityButtonForegroundColor,
              child: Icon(
                _visibilityButtonIcon,
                semanticLabel: labels.togglePanel,
              ),
            ),
          ),
          if (_isVisible) ...[
            const SizedBox(height: 16.0),
            if (controller.isWidgetInspectorEnabled)
              InspectorControlId(
                'inspect-widget',
                child: FloatingActionButton(
                  onPressed: () => controller.setMode(
                    mode.isInspecting
                        ? InspectorMode.none
                        : InspectorMode.inspector,
                  ),
                  backgroundColor: mode.isInspecting
                      ? _activeColor
                      : _surfaceColor,
                  foregroundColor: mode.isInspecting
                      ? _onActiveColor
                      : _onSurfaceColor,
                  child: Icon(
                    Icons.format_shapes,
                    semanticLabel: labels.inspectWidget,
                  ),
                ),
              ),
            if (controller.isColorPickerEnabled) ...[
              const SizedBox(height: 8.0),
              InspectorControlId(
                'pick-color',
                child: FloatingActionButton(
                  onPressed: () => controller.setMode(
                    mode == InspectorMode.colorPicker
                        ? InspectorMode.none
                        : InspectorMode.colorPicker,
                    context: context,
                  ),
                  backgroundColor: mode == InspectorMode.colorPicker
                      ? _activeColor
                      : _surfaceColor,
                  foregroundColor: mode == InspectorMode.colorPicker
                      ? _onActiveColor
                      : _onSurfaceColor,
                  child: Icon(Icons.colorize, semanticLabel: labels.pickColor),
                ),
              ),
            ],
            if (controller.isZoomEnabled) ...[
              const SizedBox(height: 8.0),
              InspectorControlId(
                'zoom',
                child: FloatingActionButton(
                  onPressed: () => controller.setMode(
                    mode == InspectorMode.zoom
                        ? InspectorMode.none
                        : InspectorMode.zoom,
                  ),
                  backgroundColor: mode == InspectorMode.zoom
                      ? _activeColor
                      : _surfaceColor,
                  foregroundColor: mode == InspectorMode.zoom
                      ? _onActiveColor
                      : _onSurfaceColor,
                  child: Icon(Icons.zoom_in, semanticLabel: labels.zoom),
                ),
              ),
            ],
          ] else
            SizedBox(height: height),
        ],
      ),
    );
  }
}
