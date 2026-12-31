import 'dart:math' as math;

import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:material_ui/material_ui.dart';

/// Marks the time that passed between two rows.
class TimeGapDivider extends StatelessWidget {
  const TimeGapDivider({required this.gap, this.label, this.icon, super.key});

  static const double _minLine = 16;

  final Duration gap;

  /// Replaces the words for [gap].
  final String? label;
  final IconData? icon;

  /// The words for [gap], in its two largest units.
  static String labelOf(Duration gap, ISpectGeneratedLocalization l10n) {
    final hours = gap.inHours % Duration.hoursPerDay;
    final minutes = gap.inMinutes % Duration.minutesPerHour;
    final seconds = gap.inSeconds % Duration.secondsPerMinute;
    return switch (gap) {
      Duration(inDays: final days) when days > 0 =>
        hours == 0
            ? l10n.timeGapDays(days)
            : l10n.timeGapDaysHours(days, hours),
      Duration(inHours: > 0) =>
        minutes == 0
            ? l10n.timeGapHours(hours)
            : l10n.timeGapHoursMinutes(hours, minutes),
      Duration(inMinutes: > 0) =>
        seconds == 0
            ? l10n.timeGapMinutes(minutes)
            : l10n.timeGapMinutesSeconds(minutes, seconds),
      _ => l10n.timeGapSeconds(seconds),
    };
  }

  @override
  Widget build(BuildContext context) {
    final line = Expanded(
      child: Divider(height: 1, color: context.ispectSubtleBorderColor),
    );
    final color = context.ispectMutedColor;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ISpectConstants.rowHorizontalPadding,
        vertical: ISpectConstants.rowVerticalPadding,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            line,
            const Gap(8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.max(
                  0,
                  constraints.maxWidth - 2 * (8 + _minLine),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon case final icon?) ...[
                    Icon(
                      icon,
                      size: ISpectConstants.badgeIconSize,
                      color: color,
                    ),
                    const Gap(6),
                  ],
                  Flexible(
                    child: Text(
                      label ?? labelOf(gap, context.ispectL10n),
                      textAlign: TextAlign.center,
                      style: context.ispectMetaStyle,
                    ),
                  ),
                ],
              ),
            ),
            const Gap(8),
            line,
          ],
        ),
      ),
    );
  }
}
