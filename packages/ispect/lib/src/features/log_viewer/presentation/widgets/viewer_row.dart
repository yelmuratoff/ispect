import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:material_ui/material_ui.dart';

/// [time] as hours, minutes and seconds.
String formatClockTime(DateTime time) => [
  time.hour,
  time.minute,
  time.second,
].map((part) => part.toString().padLeft(2, '0')).join(':');

/// Whether the facts at the end of a row go below its text because the text
/// is large.
bool stacksRowFacts(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

/// The tint of a selected or found row over [base].
Color rowHighlight(
  BuildContext context, {
  required bool isSelected,
  required bool isMatch,
  required bool isFocusedMatch,
  Color base = Colors.transparent,
}) {
  final alpha = isFocusedMatch
      ? 0.2
      : isSelected
      ? 0.12
      : isMatch
      ? 0.07
      : 0.0;
  return alpha == 0
      ? base
      : Color.alphaBlend(
          context.appTheme.colorScheme.primary.withValues(alpha: alpha),
          base,
        );
}

/// The rounded surface of a row, with feedback on hover, focus and press.
class ViewerRowSurface extends StatelessWidget {
  const ViewerRowSurface({
    required this.child,
    this.onTap,
    this.color = Colors.transparent,
    this.semantics,
    this.trailing,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color color;

  /// Wraps the tap area, without [trailing], in what a screen reader says.
  final Widget Function(Widget child)? semantics;

  /// A control on the surface that a tap on the row does not reach.
  final Widget? trailing;

  static final _shape = ISpectSquircle.border(
    radius: ISpectConstants.largeBorderRadius,
  );

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    final tapArea = InkWell(
      onTap: onTap,
      customBorder: _shape,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: context.ispectMinTargetSize),
        child: child,
      ),
    );
    final row = semantics?.call(tapArea) ?? tapArea;
    final surface = Material(
      type: MaterialType.transparency,
      child: trailing == null
          ? row
          : Row(
              children: [
                Expanded(child: row),
                trailing,
              ],
            ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ISpectConstants.rowSurfaceInset,
      ),
      child: color.a == 0
          ? surface
          : DecoratedBox(
              decoration: ShapeDecoration(color: color, shape: _shape),
              child: surface,
            ),
    );
  }
}
