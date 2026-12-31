import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/core/res/ispect_default_palette.dart';
import 'package:ispect/src/core/res/ispect_theme.dart';
import 'package:ispect/src/features/performance/performance.dart';
import 'package:material_ui/material_ui.dart';

/// Wraps [child] with an [ISpectPerformanceOverlay] gated by
/// [isPerformanceTrackingEnabled]. Keeps the host's ambient [Directionality]
/// and only supplies `TextDirection.ltr` when none is inherited.
class ISpectPerformanceOverlayBuilder extends StatelessWidget {
  const ISpectPerformanceOverlayBuilder({
    required this.child,
    required this.isPerformanceTrackingEnabled,
    super.key,
    this.enableJankLogging = false,
    this.severeJankFactor = 2.0,
  });

  static const _uiColor = ISpectDynamicColor(
    dark: Color(0xFF2DD4BF),
    light: Color(0xFF0F766E),
  );
  static const _rasterColor = ISpectDynamicColor(
    dark: Color(0xFF60A5FA),
    light: Color(0xFF1D4ED8),
  );
  static const _totalColor = ISpectDynamicColor(
    dark: Color(0xFFC084FC),
    light: Color(0xFF7E22CE),
  );

  final Widget child;
  final bool isPerformanceTrackingEnabled;
  final bool enableJankLogging;
  final double severeJankFactor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.appTheme.colorScheme;
    final theme = context.ispectTheme;
    final useHost = theme.useHostColors;
    final dark = context.ispectIsDark;

    final background =
        (useHost
                ? theme.card?.resolve(context) ??
                      colorScheme.surfaceContainerHighest
                : context.ispectOwnedColor(
                    theme.card,
                    ISpectDefaultPalette.card,
                  ))
            .withValues(alpha: 0.95);
    final textColor = useHost
        ? theme.foreground?.resolve(context) ?? colorScheme.onSurface
        : context.ispectOwnedColor(
            theme.foreground,
            ISpectDefaultPalette.foreground,
          );
    final overTarget = useHost
        ? colorScheme.error
        : ISpectDefaultPalette.error.pick(isDark: dark)!;

    final overlay = ISpectPerformanceOverlay(
      enabled: isPerformanceTrackingEnabled,
      alignment: Alignment.topCenter,
      backgroundColor: background,
      textColor: textColor,
      uiColor: _uiColor.pick(isDark: dark)!,
      rasterColor: _rasterColor.pick(isDark: dark)!,
      totalColor: _totalColor.pick(isDark: dark)!,
      overTargetColor: overTarget,
      enableJankLogging: enableJankLogging,
      severeJankFactor: severeJankFactor,
      child: child,
    );
    if (Directionality.maybeOf(context) != null) return overlay;
    return Directionality(textDirection: TextDirection.ltr, child: overlay);
  }
}
