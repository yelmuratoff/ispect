import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/core/res/ispect_default_palette.dart';
import 'package:ispect_layout/ispect_layout.dart';
import 'package:material_ui/material_ui.dart';

/// Layout inspector in ISpect's own colors and in the app's language.
class ThemedInspector extends StatelessWidget {
  const ThemedInspector({
    required this.isEnabled,
    required this.panelBuilder,
    required this.child,
    super.key,
  });

  final bool isEnabled;
  final Widget Function(
    BuildContext context,
    InspectorController controller,
    Widget child,
  )
  panelBuilder;
  final Widget child;

  @override
  Widget build(BuildContext context) => Inspector(
    isPanelVisible: isEnabled,
    isEnabled: isEnabled,
    theme: isEnabled ? _theme(context) : null,
    labels: isEnabled ? _labels(context) : null,
    panelBuilder: panelBuilder,
    child: child,
  );

  static InspectorTheme _theme(BuildContext context) {
    if (context.ispectTheme.useHostColors) {
      final scheme = context.appTheme.colorScheme;
      return InspectorTheme(
        chromeAccentColor: scheme.primary,
        chromeOnAccentColor: scheme.onPrimary,
        chromeSurfaceColor: scheme.surfaceContainerHigh,
        chromeOnSurfaceColor: scheme.onSurface,
        chromeOutlineColor: scheme.outlineVariant,
      );
    }
    final dark = context.ispectIsDark;
    return InspectorTheme(
      chromeAccentColor: ISpectDefaultPalette.primaryFill.pick(isDark: dark)!,
      chromeSurfaceColor: ISpectDefaultPalette.card.pick(isDark: dark)!,
      chromeOnSurfaceColor: ISpectDefaultPalette.foreground.pick(isDark: dark)!,
      chromeOutlineColor: ISpectDefaultPalette.divider.pick(isDark: dark)!,
    );
  }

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
