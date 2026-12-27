import 'dart:math' as math;

import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Marks the time that passed between two rows.
class TimeGapDivider extends StatelessWidget {
  const TimeGapDivider({required this.gap, super.key});

  static const double _minLine = 16;

  final Duration gap;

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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
              child: Text(
                labelOf(gap, context.ispectL10n),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.appTheme.textColor.withValues(alpha: 0.7),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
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
