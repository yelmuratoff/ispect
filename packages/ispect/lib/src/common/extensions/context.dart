import 'package:flutter/semantics.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/utils/adjust_color.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:material_ui/material_ui.dart';

/// List of extensions for `BuildContext`
extension ISpectContextExtension on BuildContext {
  // /// `theme` returns the current `ThemeData` of the `BuildContext`.
  ThemeData get appTheme => Theme.of(this);

  ISpectTheme get ispectTheme => iSpect.theme;

  bool get isDarkMode => appTheme.brightness == Brightness.dark;

  /// ISpect's own effective brightness - dark by default, independent of the
  /// host app. Falls back to the host brightness when no scope is present, when
  /// [ISpectTheme.useHostColors] is set, or for [ISpectThemeMode.system].
  bool get ispectIsDark {
    final model = ISpect.maybeRead(this);
    if (model == null) return isDarkMode;
    final theme = model.theme;
    if (theme.useHostColors) return isDarkMode;
    return switch (theme.themeMode) {
      ISpectThemeMode.dark => true,
      ISpectThemeMode.light => false,
      ISpectThemeMode.system => isDarkMode,
    };
  }

  /// Returns the current `ISpectAppLocalizations` of the `BuildContext`.
  ISpectGeneratedLocalization get ispectL10n => ISpectLocalization.of(this);

  ISpectScopeModel get iSpect => ISpect.read(this);

  /// Renders a log row's timestamp: a localized label relative to now when
  /// [relative] is set, otherwise [absolute] as the caller already formats it.
  ///
  /// Entries older than a day fall back to the absolute capture time.
  String formatLogTime(
    DateTime? time, {
    required bool relative,
    required String absolute,
  }) {
    if (!relative || time == null) return absolute;
    final l10n = ispectL10n;
    return ISpectDateTimeFormatter(time).relativeFormat(
      justNow: l10n.relativeJustNow,
      secondsAgo: l10n.relativeSecondsAgo,
      minutesAgo: l10n.relativeMinutesAgo,
      hoursAgo: l10n.relativeHoursAgo,
    );
  }

  Color adjustColor(Color color) => ispectIsDark
      ? adjustColorBrightness(color, 0.9)
      : adjustColorDarken(color, 0.1);
}

extension ISpectColorExtension on ThemeData {
  Color get textColor => colorScheme.onSurface;
}

/// Shared color tokens used across ISpect's surfaces, sheets, dialogs, and
/// inputs. Prefer these over re-declaring the same resolve/fallback chain in
/// every widget.
extension ISpectColorTokens on BuildContext {
  /// [override] when the host set it, else ISpect's own [fallback].
  Color ispectOwnedColor(
    ISpectDynamicColor? override,
    ISpectDynamicColor fallback,
  ) => override?.resolve(this) ?? fallback.pick(isDark: ispectIsDark)!;

  /// Primary accent (highlights, focus, icon tint).
  Color get ispectPrimaryColor =>
      ispectTheme.primary?.resolve(this) ?? appTheme.colorScheme.primary;

  /// Background for the outermost surface (dialogs, bottom sheets).
  Color get ispectBackgroundColor =>
      ispectTheme.background?.resolve(this) ??
      appTheme.colorScheme.surfaceContainerLowest;

  /// Nullable variant of [ispectBackgroundColor] - returns the
  /// user-configured ISpect background or `null` when nothing is set.
  ///
  /// Use this for `Scaffold.backgroundColor` and screen-level surfaces where
  /// `null` means "fall back to the host app's scaffold theme", not the sheet
  /// fallback color.
  Color? get ispectThemeBackground => ispectTheme.background?.resolve(this);

  /// Background for inset cards, tiles, and input fields living on top of the
  /// background surface.
  Color get ispectCardColor =>
      ispectTheme.card?.resolve(this) ??
      appTheme.colorScheme.surfaceContainerHigh;

  /// Row / list / status-bar surface. Falls back to [ThemeData.cardColor]
  /// (typically `surfaceContainerLow`) so it sits one elevation step *below*
  /// [ispectCardColor] tiles.
  Color get ispectRowCardColor =>
      ispectTheme.card?.resolve(this) ?? appTheme.cardColor;

  /// Neutral tint for secondary row actions such as expand and menu buttons.
  Color get ispectActionColor => appTheme.colorScheme.onSurface;

  /// Text and icons that say less than the main text of their row.
  Color get ispectMutedColor => appTheme.textColor.withValues(alpha: 0.7);

  /// Subtle 1px border tint shared by tiles, inputs, and chips.
  Color get ispectSubtleBorderColor =>
      appTheme.colorScheme.onSurface.withValues(alpha: 0.08);

  /// Even fainter (0.06 alpha) border tint used by dense rows (desktop log
  /// rows, status bar, search-match background).
  Color get ispectFaintBorderColor =>
      appTheme.colorScheme.onSurface.withValues(alpha: 0.06);
}

/// The text styles that the rows of every ISpect list share.
extension ISpectTextStyles on BuildContext {
  /// What a row is about.
  TextStyle get ispectRowTitleStyle =>
      TextStyle(fontSize: ISpectFontSize.title, color: appTheme.textColor);

  /// The title of a group of rows.
  TextStyle get ispectGroupTitleStyle =>
      ispectRowTitleStyle.copyWith(fontWeight: FontWeight.w700);

  /// Times, counts and other small facts, with digits of equal width.
  TextStyle get ispectMetaStyle => TextStyle(
    fontSize: ISpectFontSize.meta,
    color: ispectMutedColor,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

/// The durations and the curve that every ISpect surface moves with.
abstract final class ISpectMotion {
  /// Feedback on a control, and one view that takes the place of another.
  static const Duration quick = Duration(milliseconds: 150);

  /// Content that opens, folds or changes its look.
  static const Duration short = Duration(milliseconds: 200);

  /// A list that scrolls to a row or an edge.
  static const Duration scroll = Duration(milliseconds: 250);

  static const Curve standardCurve = Curves.easeOutCubic;

  /// Whether the device asks for less motion.
  static bool get isReducedByPlatform =>
      SemanticsBinding.instance.disableAnimations ||
      WidgetsBinding
          .instance
          .platformDispatcher
          .accessibilityFeatures
          .reduceMotion;
}

extension ISpectMotionExtension on BuildContext {
  /// Whether movement should give way to an immediate change.
  bool get ispectReducesMotion =>
      MediaQuery.disableAnimationsOf(this) || ISpectMotion.isReducedByPlatform;

  /// [duration], or zero when the user asked for less motion.
  Duration ispectMotion(Duration duration) =>
      ispectReducesMotion ? Duration.zero : duration;
}

extension OptionsExtension on ISpectOptions {
  /// Pushes [route] onto the navigator that owns [context].
  Future<void> push(BuildContext context, Route<dynamic> route) =>
      Navigator.of(context).push(route);

  /// Pops the current route via the navigator that owns [context].
  void pop(BuildContext context) {
    Navigator.of(context).maybePop();
  }
}
