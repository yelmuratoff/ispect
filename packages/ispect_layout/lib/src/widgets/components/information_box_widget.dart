import 'package:ispect_layout/src/number_format.dart';
import 'package:material_ui/material_ui.dart';

class InformationBoxWidget extends StatelessWidget {
  const InformationBoxWidget({
    super.key,
    required this.child,
    this.color,
    this.foregroundColor,
  });

  factory InformationBoxWidget.size({
    Key? key,
    required Size size,
    int decimalPlaces = 1,
    Color? color,
  }) {
    return InformationBoxWidget(
      key: key,
      color: color,
      child: Text(formatInspectorSize(size, decimalPlaces: decimalPlaces)),
    );
  }

  final Widget child;

  /// Falls back to the theme's surface.
  final Color? color;

  /// Falls back to white on [color], or to the theme's text color.
  final Color? foregroundColor;

  static const double preferredHeight = 24.0;

  static const double _maxTextScale = 1.3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground =
        foregroundColor ??
        (color == null ? theme.colorScheme.onSurface : Colors.white);
    final box = MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: Container(
        height: preferredHeight,
        decoration: BoxDecoration(
          color: color ?? theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(6.0),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8.0),
        child: Center(
          widthFactor: 1,
          child: DefaultTextStyle.merge(
            style: theme.textTheme.labelMedium?.copyWith(
              color: foreground,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            child: child,
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: Directionality(textDirection: TextDirection.ltr, child: box),
    );
  }
}
