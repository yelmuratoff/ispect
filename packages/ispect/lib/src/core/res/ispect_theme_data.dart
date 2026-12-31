import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/core/res/ispect_default_palette.dart';
import 'package:material_ui/material_ui.dart';

/// Builds the [ThemeData] ISpect injects above its own surfaces (via
/// `ISpectThemeScope`) so every `Theme.of(context)` inside ISpect resolves to
/// the owned flat, tonal design language. [dark] selects the dark (default) or
/// light variant.
///
/// The token getters in `ISpectColorTokens` fall back to `colorScheme.*`, so
/// mapping the owned palette onto the surface-container scale here re-skins
/// those call sites without rewiring each getter.
ThemeData buildISpectThemeData({required bool dark}) {
  final background = ISpectDefaultPalette.background.pick(isDark: dark)!;
  final card = ISpectDefaultPalette.card.pick(isDark: dark)!;
  final rowCard = ISpectDefaultPalette.rowCard.pick(isDark: dark)!;
  final foreground = ISpectDefaultPalette.foreground.pick(isDark: dark)!;
  final divider = ISpectDefaultPalette.divider.pick(isDark: dark)!;
  final primary = ISpectDefaultPalette.primary.pick(isDark: dark)!;
  final primaryFill = ISpectDefaultPalette.primaryFill.pick(isDark: dark)!;
  final primarySoft = ISpectDefaultPalette.primarySoft.pick(isDark: dark)!;
  final onPrimarySoft = ISpectDefaultPalette.onPrimarySoft.pick(isDark: dark)!;
  final brightness = dark ? Brightness.dark : Brightness.light;

  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: primary,
    onPrimary: Colors.white,
    secondary: primary,
    onSecondary: Colors.white,
    secondaryContainer: primarySoft,
    onSecondaryContainer: onPrimarySoft,
    surface: background,
    onSurface: foreground,
    surfaceContainerLowest: background,
    surfaceContainerLow: rowCard,
    surfaceContainer: card,
    surfaceContainerHigh: card,
    surfaceContainerHighest: card,
    onSurfaceVariant: foreground.withValues(alpha: 0.7),
    outline: foreground.withValues(alpha: 0.12),
    outlineVariant: foreground.withValues(alpha: 0.08),
    error: ISpectDefaultPalette.error.pick(isDark: dark)!,
    onError: Colors.white,
  );

  final cardShape = ISpectSquircle.border();
  final smallShape = ISpectSquircle.border(
    radius: ISpectConstants.standardBorderRadius,
  );
  final surfaceShape = ISpectSquircle.border(
    radius: ISpectConstants.snackbarBorderRadius,
  );
  final squircle = WidgetStatePropertyAll<OutlinedBorder>(cardShape);
  final smallSquircle = WidgetStatePropertyAll<OutlinedBorder>(smallShape);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: background,
    canvasColor: background,
    cardColor: rowCard,
    dividerColor: divider,
    dividerTheme: DividerThemeData(color: divider, space: 1, thickness: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        shape: squircle,
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.disabled) ? null : primaryFill,
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ButtonStyle(
        shape: squircle,
        elevation: const WidgetStatePropertyAll(0),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: ButtonStyle(shape: squircle)),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(shape: squircle),
    ),
    chipTheme: ChipThemeData(
      shape: smallShape,
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected)
              ? primary.withValues(alpha: 0.5)
              : foreground.withValues(alpha: 0.12),
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.white
            : foreground.withValues(alpha: _switchOffAlpha(states)),
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => !states.contains(WidgetState.selected)
            ? foreground.withValues(alpha: 0.1)
            : states.contains(WidgetState.disabled)
            ? primaryFill.withValues(alpha: 0.4)
            : primaryFill,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.transparent
            : foreground.withValues(alpha: _switchOffAlpha(states)),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: primary,
      selectionColor: primary.withValues(alpha: 0.35),
      selectionHandleColor: primary,
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(shape: smallSquircle),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(shape: smallSquircle),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(shape: smallSquircle),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(shape: cardShape),
    cardTheme: CardThemeData(shape: cardShape),
    listTileTheme: ListTileThemeData(shape: cardShape),
    expansionTileTheme: ExpansionTileThemeData(
      shape: cardShape,
      collapsedShape: cardShape,
    ),
    popupMenuTheme: PopupMenuThemeData(shape: cardShape),
    menuTheme: MenuThemeData(style: MenuStyle(shape: squircle)),
    dropdownMenuTheme: DropdownMenuThemeData(
      menuStyle: MenuStyle(shape: squircle),
    ),
    snackBarTheme: SnackBarThemeData(shape: cardShape),
    dialogTheme: DialogThemeData(
      shape: ISpectSquircle.border(
        radius: ISpectConstants.snackbarBorderRadius,
        side: BorderSide(color: divider),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(shape: surfaceShape),
    searchBarTheme: SearchBarThemeData(shape: squircle),
    searchViewTheme: SearchViewThemeData(shape: surfaceShape),
    tooltipTheme: TooltipThemeData(
      decoration: ISpectSquircle.decoration(
        color: card,
        radius: ISpectConstants.standardBorderRadius,
        side: BorderSide(color: divider),
      ),
      textStyle: TextStyle(color: foreground, fontSize: ISpectFontSize.body),
    ),
  );
}

double _switchOffAlpha(Set<WidgetState> states) =>
    states.contains(WidgetState.disabled) ? 0.3 : 0.65;
