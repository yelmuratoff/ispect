import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/session_steps_service.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/viewer_row.dart';
import 'package:material_ui/material_ui.dart';

/// The screen that the steps below it happened on.
class StepsScreenHeader extends StatelessWidget {
  const StepsScreenHeader({
    required this.screen,
    required this.onTap,
    this.isSelected = false,
    this.isMatch = false,
    this.isFocusedMatch = false,
    super.key,
  });

  final StepsScreenRow screen;
  final VoidCallback? onTap;
  final bool isSelected;
  final bool isMatch;
  final bool isFocusedMatch;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final metaStyle = context.ispectMetaStyle;
    final number = screen.number;
    final name = screen.name ?? l10n.stepsUnnamedScreen;
    final time = [
      formatClockTime(screen.start),
      if (screen.duration > Duration.zero)
        l10n.durationLabel(screen.duration, inSeconds: true),
    ].join(' · ');
    final stacksTime = stacksRowFacts(context);

    return Semantics(
      identifier: 'ispect-steps-screen',
      container: true,
      header: true,
      button: onTap != null,
      selected: isSelected,
      label: [
        if (number != null) '$number',
        screen.step?.text ?? name,
        time,
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(top: ISpectConstants.rowVerticalPadding),
        child: Material(
          color: rowHighlight(
            context,
            isSelected: isSelected,
            isMatch: isMatch,
            isFocusedMatch: isFocusedMatch,
            base: context.ispectCardColor,
          ),
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: context.ispectMinTargetSize,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ISpectConstants.rowHorizontalPadding,
                  vertical: ISpectConstants.rowVerticalPadding,
                ),
                child: Row(
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: MediaQuery.textScalerOf(context).scale(20),
                      ),
                      child: Text(
                        number == null ? '' : '$number',
                        textAlign: TextAlign.end,
                        style: metaStyle,
                      ),
                    ),
                    const Gap(ISpectConstants.rowGap),
                    Icon(
                      screen.isReturn
                          ? Icons.arrow_back_rounded
                          : Icons.route_rounded,
                      size: ISpectConstants.rowIconSize,
                      color: context.ispectPrimaryColor,
                    ),
                    const Gap(ISpectConstants.rowGap),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            textDirection: screen.name == null
                                ? null
                                : TextDirection.ltr,
                            style: context.ispectGroupTitleStyle,
                          ),
                          if (stacksTime) Text(time, style: metaStyle),
                        ],
                      ),
                    ),
                    if (!stacksTime) ...[
                      const Gap(ISpectConstants.rowGap),
                      Text(time, style: metaStyle),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
