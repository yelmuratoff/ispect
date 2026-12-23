import 'dart:math' as math;

import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:material_ui/material_ui.dart';

/// Marks the time that passed between two rows.
class TimeGapDivider extends StatelessWidget {
  const TimeGapDivider({required this.gap, super.key});

  static const double _minLine = 16;

  final Duration gap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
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
                switch (gap) {
                  Duration(inHours: final hours) when hours > 0 =>
                    l10n.timeGapHours(hours),
                  Duration(inMinutes: final minutes) when minutes > 0 =>
                    l10n.timeGapMinutes(minutes),
                  _ => l10n.timeGapSeconds(gap.inSeconds),
                },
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
