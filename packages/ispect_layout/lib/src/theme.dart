import 'package:material_ui/material_ui.dart';

/// Visual palette for the inspector overlay. Passed in via [Inspector.theme]
/// so host apps can retune accent colours (e.g. for dark themes where the
/// default blue selection lacks contrast against a `colorScheme.primary` of
/// similar hue).
@immutable
class InspectorTheme {
  const InspectorTheme({
    this.selectedColor = const Color(0xFF2962FF),
    this.hoveredColor = const Color(0xFF448AFF),
    this.comparedColor = const Color(0xFFFF6D00),
    this.containerColor = const Color(0xFFFFB300),
    this.compareLineColor,
    this.chromeAccentColor = const Color(0xFF2F6FE0),
    this.chromeSurfaceColor = const Color(0xFF1B1B1F),
    this.chromeOnSurfaceColor = const Color(0xFFF5F5F7),
    this.chromeOnAccentColor = Colors.white,
    this.chromeOutlineColor = const Color(0xFF2A2A2E),
  });

  /// Outline/fill for the primary (tap-selected) target.
  final Color selectedColor;

  /// Outline for the mouse/pointer hover target (dashed).
  final Color hoveredColor;

  /// Outline/fill for the second target in compare mode.
  final Color comparedColor;

  /// Padding-highlight wash drawn when the selection has a parent container.
  final Color containerColor;

  /// Dashed measurement line between the selected and compared targets.
  /// Falls back to `Colors.green.shade700` when null.
  final Color? compareLineColor;

  /// Accent for active controls in the inspector chrome (panel, action bar).
  final Color chromeAccentColor;

  /// Surface of the inspector chrome and its messages.
  final Color chromeSurfaceColor;

  /// Foreground on [chromeSurfaceColor].
  final Color chromeOnSurfaceColor;

  /// Foreground on [chromeAccentColor].
  final Color chromeOnAccentColor;

  /// Outline and dividers of the inspector chrome.
  final Color chromeOutlineColor;

  static const InspectorTheme defaults = InspectorTheme();

  InspectorTheme copyWith({
    Color? selectedColor,
    Color? hoveredColor,
    Color? comparedColor,
    Color? containerColor,
    Color? compareLineColor,
    Color? chromeAccentColor,
    Color? chromeSurfaceColor,
    Color? chromeOnSurfaceColor,
    Color? chromeOnAccentColor,
    Color? chromeOutlineColor,
  }) => InspectorTheme(
    selectedColor: selectedColor ?? this.selectedColor,
    hoveredColor: hoveredColor ?? this.hoveredColor,
    comparedColor: comparedColor ?? this.comparedColor,
    containerColor: containerColor ?? this.containerColor,
    compareLineColor: compareLineColor ?? this.compareLineColor,
    chromeAccentColor: chromeAccentColor ?? this.chromeAccentColor,
    chromeSurfaceColor: chromeSurfaceColor ?? this.chromeSurfaceColor,
    chromeOnSurfaceColor: chromeOnSurfaceColor ?? this.chromeOnSurfaceColor,
    chromeOnAccentColor: chromeOnAccentColor ?? this.chromeOnAccentColor,
    chromeOutlineColor: chromeOutlineColor ?? this.chromeOutlineColor,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InspectorTheme &&
          selectedColor == other.selectedColor &&
          hoveredColor == other.hoveredColor &&
          comparedColor == other.comparedColor &&
          containerColor == other.containerColor &&
          compareLineColor == other.compareLineColor &&
          chromeAccentColor == other.chromeAccentColor &&
          chromeSurfaceColor == other.chromeSurfaceColor &&
          chromeOnSurfaceColor == other.chromeOnSurfaceColor &&
          chromeOnAccentColor == other.chromeOnAccentColor &&
          chromeOutlineColor == other.chromeOutlineColor;

  @override
  int get hashCode => Object.hash(
    selectedColor,
    hoveredColor,
    comparedColor,
    containerColor,
    compareLineColor,
    chromeAccentColor,
    chromeSurfaceColor,
    chromeOnSurfaceColor,
    chromeOnAccentColor,
    chromeOutlineColor,
  );
}
