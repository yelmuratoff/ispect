import 'package:ispect/src/common/utils/screen_size.dart';
import 'package:material_ui/material_ui.dart';

/// Centralized UI metrics for ISpect's compact desktop chrome.
abstract final class ISpectDesktopMetrics {
  static const VisualDensity buttonDensity = VisualDensity(
    horizontal: -4,
    vertical: -4,
  );
  static const double inputMinHeight = 30;
  static const double squareControlSize = 30;
  static const double toolbarHeight = 44;
  static const double titleScale = 0.85;
  static const double iconSize = 18;
  static const double minTargetSize = 32;

  static const double defaultInputMinHeight = 40;
  static const double defaultSquareControlSize = 40;
  static const double defaultIconSize = 22;
}

extension ISpectDesktopMetricsContextExtension on BuildContext {
  bool get _isPointerPlatform => switch (Theme.of(this).platform) {
    TargetPlatform.linux ||
    TargetPlatform.macOS ||
    TargetPlatform.windows => true,
    TargetPlatform.android ||
    TargetPlatform.fuchsia ||
    TargetPlatform.iOS => false,
  };

  /// Whether the app bar uses its compact metrics: on macOS, Windows and Linux
  /// at any width, elsewhere on wide windows only.
  bool get isIspectCompact => _isPointerPlatform || screenSize.isDesktop;

  /// The smallest row or control that is easy to hit on this platform.
  double get ispectMinTargetSize => _isPointerPlatform
      ? ISpectDesktopMetrics.minTargetSize
      : kMinInteractiveDimension;

  /// A `minimumSize` that gives a button [ispectMinTargetSize] after the
  /// theme's visual density on macOS, Windows and Linux.
  Size get ispectMinButtonSize {
    final target = ispectMinTargetSize;
    if (!_isPointerPlatform) return Size.square(target);
    final density = Theme.of(this).visualDensity.baseSizeAdjustment;
    return Size(target - density.dx, target - density.dy);
  }

  MaterialTapTargetSize get ispectTapTargetSize => _isPointerPlatform
      ? MaterialTapTargetSize.shrinkWrap
      : MaterialTapTargetSize.padded;

  VisualDensity? get ispectAppBarButtonDensity =>
      isIspectCompact ? ISpectDesktopMetrics.buttonDensity : null;

  double get ispectInputMinHeight => isIspectCompact
      ? ISpectDesktopMetrics.inputMinHeight
      : ISpectDesktopMetrics.defaultInputMinHeight;

  double get ispectSquareControlSize => isIspectCompact
      ? ISpectDesktopMetrics.squareControlSize
      : ISpectDesktopMetrics.defaultSquareControlSize;

  double? get ispectAppBarToolbarHeight =>
      isIspectCompact ? ISpectDesktopMetrics.toolbarHeight : null;

  double get ispectAppBarIconSize => isIspectCompact
      ? ISpectDesktopMetrics.iconSize
      : ISpectDesktopMetrics.defaultIconSize;
}
