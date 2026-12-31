import 'package:ispect_layout/src/inspector_controller.dart';
import 'package:ispect_layout/src/labels.dart';
import 'package:ispect_layout/src/theme.dart';
import 'package:ispect_layout/src/widgets/multi_value_listenable.dart';
import 'package:ispect_layout/src/widgets/squircle.dart';
import 'package:material_ui/material_ui.dart';

/// Gives the inspector's own controls their colors, shapes and texts, so they
/// look the same over any host app.
class InspectorChrome extends StatelessWidget {
  const InspectorChrome({
    super.key,
    required this.controller,
    required this.child,
  });

  final InspectorController controller;
  final Widget child;

  static const double controlHeight = 40;

  static double minTapTargetOf(BuildContext context) =>
      switch (Theme.of(context).platform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.fuchsia => 48,
        TargetPlatform.macOS ||
        TargetPlatform.windows ||
        TargetPlatform.linux => 32,
      };

  static InspectorLabels labelsOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_LabelsScope>()?.labels ??
      InspectorLabels.defaults;

  static ThemeData themeDataOf(InspectorTheme theme) {
    final surface = theme.chromeSurfaceColor;
    final onSurface = theme.chromeOnSurfaceColor;
    final accent = theme.chromeAccentColor;
    final onAccent = theme.chromeOnAccentColor;
    final accentSoft = Color.alphaBlend(accent.withValues(alpha: 0.2), surface);
    final onAccentSoft = Color.lerp(accent, onSurface, 0.5) ?? onSurface;
    Color raised(double alpha) =>
        Color.alphaBlend(onSurface.withValues(alpha: alpha), surface);

    final scheme = ColorScheme(
      brightness: ThemeData.estimateBrightnessForColor(surface),
      primary: accent,
      onPrimary: onAccent,
      primaryContainer: accentSoft,
      onPrimaryContainer: onAccentSoft,
      secondary: accent,
      onSecondary: onAccent,
      secondaryContainer: raised(0.08),
      onSecondaryContainer: onSurface,
      error: const Color(0xFFD32F2F),
      onError: const Color(0xFFFFFFFF),
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: onSurface.withValues(alpha: 0.7),
      surfaceContainerLow: raised(0.04),
      surfaceContainerHighest: raised(0.08),
      outline: onSurface.withValues(alpha: 0.4),
      outlineVariant: theme.chromeOutlineColor,
    );
    final shape = InspectorSquircle.border();
    return ThemeData(
      colorScheme: scheme,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape: shape,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(controlHeight),
          padding: EdgeInsets.zero,
          iconSize: 20,
          shape: shape,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MultiValueListenableBuilder(
    valueListenables: [controller.themeNotifier, controller.labelsNotifier],
    builder: (context) => _LabelsScope(
      labels: controller.labels,
      child: Theme(data: themeDataOf(controller.theme), child: child),
    ),
  );
}

class InspectorControlId extends StatelessWidget {
  const InspectorControlId(this.id, {super.key, required this.child});

  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(identifier: 'ispect-inspector-$id', child: child),
  );
}

class _LabelsScope extends InheritedWidget {
  const _LabelsScope({required this.labels, required super.child});

  final InspectorLabels labels;

  @override
  bool updateShouldNotify(_LabelsScope oldWidget) => labels != oldWidget.labels;
}

/// Shows [content] as a short message in the inspector's own colors.
///
/// Does nothing when the app has no [ScaffoldMessenger]. Colors come from
/// [chrome], or from the theme around [context] when it is null. A message
/// with an [action] stays open while a screen reader is on.
void showInspectorMessage(
  BuildContext context, {
  required Widget content,
  ThemeData? chrome,
  Duration duration = const Duration(seconds: 3),
  ({String label, VoidCallback onPressed})? action,
  double? bottomClearance,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;

  final theme = chrome ?? Theme.of(context);
  final scheme = theme.colorScheme;
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: bottomClearance == null
            ? null
            : EdgeInsets.fromLTRB(
                15,
                5,
                15,
                bottomClearance -
                    MediaQuery.viewPaddingOf(messenger.context).bottom +
                    8,
              ),
        backgroundColor: scheme.surface,
        elevation: 6,
        shape: InspectorSquircle.border(
          radius: 16,
          side: BorderSide(color: scheme.outlineVariant),
        ),
        duration: duration,
        persist: action != null && MediaQuery.accessibleNavigationOf(context),
        content: Theme(
          data: theme,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: scheme.onSurface),
            child: content,
          ),
        ),
        action: action == null
            ? null
            : SnackBarAction(
                label: action.label,
                textColor: scheme.onPrimaryContainer,
                onPressed: action.onPressed,
              ),
      ),
    );
}
