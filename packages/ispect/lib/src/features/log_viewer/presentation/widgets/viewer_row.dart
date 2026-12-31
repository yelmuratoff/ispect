import 'package:ispect/src/common/extensions/context.dart';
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
