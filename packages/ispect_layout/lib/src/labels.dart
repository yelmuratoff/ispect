import 'package:flutter/foundation.dart';

/// Texts shown and announced by the inspector's own controls.
///
/// Every text has an English default. Pass translated values through
/// `Inspector.labels` or `InspectorController.labels`. Names of Flutter
/// properties in the details panel stay as Flutter spells them.
@immutable
class InspectorLabels {
  const InspectorLabels({
    this.cancel = 'Cancel',
    this.done = 'Done',
    this.copy = 'Copy',
    this.copied = 'Copied',
    this.compare = 'Compare',
    this.selectFirst = 'Select a widget first, then press Compare.',
    this.copyRenderTree = 'Copy render tree',
    this.renderTreeCopied = 'Render tree copied',
    this.renderTreePartlyCopied =
        'Only the start of the render tree was copied',
    this.details = 'Details',
    this.zoomIn = 'Zoom in',
    this.zoomOut = 'Zoom out',
    this.selectColor = 'Select',
    this.chooseColorHint = 'Choose a color on the screen',
    this.themeColor = 'Theme color',
    this.whiteText = 'White text',
    this.blackText = 'Black text',
    this.togglePanel = 'Inspector panel',
    this.inspectWidget = 'Inspect widgets',
    this.pickColor = 'Pick a color',
    this.zoom = 'Zoom',
  });

  final String cancel;

  /// Closes the magnifier.
  final String done;

  final String copy;

  /// Precedes a copied value, as in `Copied: #FF8800`.
  final String copied;

  final String compare;

  /// Explains why compare mode did not start.
  final String selectFirst;

  final String copyRenderTree;
  final String renderTreeCopied;

  /// Reports that the copied text was cut at the configured limit.
  final String renderTreePartlyCopied;

  /// Names the control that expands the details panel.
  final String details;

  final String zoomIn;
  final String zoomOut;

  /// Confirms the picked color.
  final String selectColor;

  /// Shown in the color picker until a color is sampled.
  final String chooseColorHint;

  /// Precedes the names of matching `ColorScheme` roles.
  final String themeColor;

  /// Precedes the contrast of white text on the picked color.
  final String whiteText;

  /// Precedes the contrast of black text on the picked color.
  final String blackText;

  /// Names the button that expands or collapses the built-in panel.
  final String togglePanel;

  final String inspectWidget;
  final String pickColor;
  final String zoom;

  static const InspectorLabels defaults = InspectorLabels();

  List<String> get _values => [
    cancel,
    done,
    copy,
    copied,
    compare,
    selectFirst,
    copyRenderTree,
    renderTreeCopied,
    renderTreePartlyCopied,
    details,
    zoomIn,
    zoomOut,
    selectColor,
    chooseColorHint,
    themeColor,
    whiteText,
    blackText,
    togglePanel,
    inspectWidget,
    pickColor,
    zoom,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InspectorLabels && listEquals(_values, other._values);

  @override
  int get hashCode => Object.hashAll(_values);
}
