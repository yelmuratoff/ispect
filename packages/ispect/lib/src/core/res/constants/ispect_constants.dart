import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/features/log_viewer/domain/models/log_description.dart';
import 'package:ispectify/ispectify.dart';
import 'package:material_ui/material_ui.dart';

part 'ispect_log_descriptions.dart';
part 'ispect_log_icons.dart';
part 'ispect_log_palette.dart';

/// Numeric, color, and log-type constants used across the ISpect UI. The
/// large icon / color / description tables live in sibling `part` files;
/// this class re-exposes them so call sites stay on a single namespace.
final class ISpectConstants {
  const ISpectConstants._();

  // ===== UI Sizing & Layout =====

  static const double draggableButtonWidth = 60;
  static const double draggableButtonHeight = 60;

  static const double logCardIconSize = 16;
  static const double iconButtonDimension = 24;
  static const double iconButtonIconSize = 16;
  static const double actionControlHeight = 28;

  static const double smallBorderRadius = 4;
  static const double mediumBorderRadius = 6;
  static const double standardBorderRadius = 8;
  static const double largeBorderRadius = 10;
  static const double cardBorderRadius = 12;
  static const double snackbarBorderRadius = 16;
  static const double panelBorderRadius = 16;

  static const double standardHorizontalPadding = 12;
  static const double standardVerticalPadding = 8;
  static const double standardGap = 6;

  /// The space between a row of a list and the side of the window.
  static const double rowHorizontalPadding = 16;

  /// The space between the rounded surface of a row and the side of the window.
  static const double rowSurfaceInset = 8;

  /// The space between the surface of a row and its content.
  static const double rowContentInset = rowHorizontalPadding - rowSurfaceInset;
  static const double rowVerticalPadding = 6;

  /// The space between the columns of a row.
  static const double rowGap = 10;
  static const double rowIconSize = 18;
  static const double badgeIconSize = 14;
  static const double settingsTileMinWidth = 240;
  static const double wideModalMaxWidth = 720;
  static const double pageMaxWidth = 720;

  // ===== Limits =====

  static const int stackTraceMaxLines = 50;

  // ===== Opacities =====

  static const double standardBackgroundOpacity = 0.08;
  static const double badgeTintOpacity = 0.12;
  static const double iconButtonBackgroundOpacity = 0.1;
  static const double disabledOpacity = 0.5;
  static const double stashedPanelOpacity = 0.65;

  // ===== Colors =====

  static const Color toastBackgroundColor = Color.fromARGB(255, 49, 49, 49);
  static const Color toastForegroundColor = Colors.white;

  // ===== Misc =====

  static const String hidden = 'Hidden';

  // ===== Log-type tables (defined in part files) =====

  static final Map<String, IconData> typeIcons = _kTypeIcons;
  static final Map<String, Color> lightTypeColors = _kLightTypeColors;
  static final Map<String, Color> darkTypeColors = _kDarkTypeColors;

  static List<LogDescription> defaultLogDescriptions(BuildContext context) =>
      _buildDefaultLogDescriptions(context);
}
