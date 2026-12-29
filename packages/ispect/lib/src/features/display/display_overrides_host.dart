import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoTheme;
import 'package:ispect/src/features/display/display_overrides_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Applies the display overrides to the host app only.
///
/// [child] needs a [GlobalKey] to keep its state when the first override is set
/// and when the last one is dropped.
class DisplayOverridesHost extends StatelessWidget {
  const DisplayOverridesHost({
    required this.controller,
    required this.child,
    super.key,
  });

  final DisplayOverridesController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) =>
        controller.isEmpty ? child : _overridden(context, child),
  );

  Widget _overridden(BuildContext context, Widget host) {
    var result = host;
    final brightness = controller.brightness;
    final theme = brightness == null ? null : _appTheme(context, brightness);
    if (theme != null) {
      result = Theme(
        data: theme,
        child: CupertinoTheme(
          data: MaterialBasedCupertinoThemeData(materialTheme: theme),
          child: result,
        ),
      );
    }
    final direction = controller.direction;
    if (direction != null) {
      result = Directionality(textDirection: direction, child: result);
    }
    final textScale = controller.textScale;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: textScale == null ? null : TextScaler.linear(textScale),
        platformBrightness: brightness,
        boldText: controller.boldText,
        disableAnimations: controller.reduceMotion,
      ),
      child: result,
    );
  }

  ThemeData? _appTheme(BuildContext context, Brightness brightness) {
    final app = context.findAncestorWidgetOfExactType<MaterialApp>();
    if (app == null) return null;
    return brightness == Brightness.dark
        ? app.darkTheme
        : app.theme ?? ThemeData.light();
  }
}
