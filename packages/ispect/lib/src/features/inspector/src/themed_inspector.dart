import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/core/res/ispect_default_palette.dart';
import 'package:ispect/src/core/res/ispect_theme.dart';
import 'package:ispect_layout/ispect_layout.dart';
import 'package:material_ui/material_ui.dart';

/// Layout inspector in ISpect's own colors and in the app's language.
class ThemedInspector extends StatelessWidget {
  const ThemedInspector({
    required this.isEnabled,
    required this.panelBuilder,
    required this.child,
    super.key,
    this.underlay,
  });

  final bool isEnabled;
  final Widget Function(
    BuildContext context,
    InspectorController controller,
    Widget child,
  )
  panelBuilder;
  final Widget child;
  final Widget? underlay;

  @override
  Widget build(BuildContext context) => Inspector(
    isPanelVisible: isEnabled,
    isEnabled: isEnabled,
    theme: isEnabled ? _theme(context) : null,
    labels: isEnabled ? _labels(context) : null,
    panelBuilder: panelBuilder,
    underlay: underlay,
    child: child,
  );

  static InspectorTheme _theme(BuildContext context) {
    final theme = context.ispectTheme;
    final scheme = context.appTheme.colorScheme;
    Color color(
      ISpectDynamicColor? override, {
      required Color host,
      required ISpectDynamicColor owned,
    }) => theme.useHostColors
        ? override?.resolve(context) ?? host
        : context.ispectOwnedColor(override, owned);

    final accent = color(
      theme.primary,
      host: scheme.primary,
      owned: ISpectDefaultPalette.primaryFill,
    );
    return InspectorTheme(
      chromeAccentColor: accent,
      chromeOnAccentColor: accent == scheme.primary
          ? scheme.onPrimary
          : _readableOn(accent),
      chromeSurfaceColor: color(
        theme.card,
        host: scheme.surfaceContainerHigh,
        owned: ISpectDefaultPalette.card,
      ),
      chromeOnSurfaceColor: color(
        theme.foreground,
        host: scheme.onSurface,
        owned: ISpectDefaultPalette.foreground,
      ),
      chromeOutlineColor: color(
        theme.divider,
        host: scheme.outlineVariant,
        owned: ISpectDefaultPalette.divider,
      ),
    );
  }

  static Color _readableOn(Color background) =>
      switch (ThemeData.estimateBrightnessForColor(background)) {
        Brightness.dark => Colors.white,
        Brightness.light => Colors.black,
      };

  static InspectorLabels _labels(BuildContext context) {
    final l10n = context.ispectL10n;
    return InspectorLabels(
      cancel: l10n.cancel,
      done: l10n.screenshotEditorDone,
      copy: l10n.copy,
      copied: l10n.inspectorCopied,
      compare: l10n.compare,
      selectFirst: l10n.inspectorSelectFirst,
      copyRenderTree: l10n.inspectorCopyRenderTree,
      renderTreeCopied: l10n.inspectorRenderTreeCopied,
      renderTreePartlyCopied: l10n.inspectorRenderTreePartlyCopied,
      details: l10n.inspectorDetails,
      zoomIn: l10n.inspectorZoomIn,
      zoomOut: l10n.inspectorZoomOut,
      selectColor: l10n.inspectorSelectColor,
      chooseColorHint: l10n.inspectorChooseColorHint,
      themeColor: l10n.inspectorThemeColor,
      whiteText: l10n.inspectorWhiteText,
      blackText: l10n.inspectorBlackText,
    );
  }
}
