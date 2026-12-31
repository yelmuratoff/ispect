import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/repeat_count_badge.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/viewer_row.dart';
import 'package:material_ui/material_ui.dart';

/// One [SessionStep] as a row.
class StepTile extends StatelessWidget {
  const StepTile({
    required this.number,
    required this.step,
    required this.onTap,
    this.isSelected = false,
    this.isMatch = false,
    this.isFocusedMatch = false,
    this.onShowMoment,
    this.trailing,
    this.repeats = 1,
    super.key,
  });

  final int number;
  final SessionStep step;
  final VoidCallback? onTap;
  final bool isSelected;
  final bool isMatch;
  final bool isFocusedMatch;

  /// Adds a trailing button that shows the replay at this step.
  final VoidCallback? onShowMoment;

  /// The text at the end; the clock time of [step] by default.
  final String? trailing;

  /// How many equal steps the row stands for.
  final int repeats;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final textColor = theme.textColor;
    final errorColor = JsonColors.statusTextColorFor(
      JsonColors.statusError,
      theme.brightness,
    );
    final time = formatClockTime(step.time);
    final failure = step.isFailure ? context.ispectL10n.requestFailed : null;
    final icon = step.isFailure
        ? Icons.error_outline_rounded
        : switch (step.kind) {
            SessionStepKind.navigation => Icons.route_rounded,
            SessionStepKind.action => Icons.touch_app_rounded,
            SessionStepKind.lifecycle => Icons.web_asset_rounded,
            SessionStepKind.request => Icons.cloud_off_rounded,
            SessionStepKind.error => Icons.bug_report_rounded,
            SessionStepKind.change => Icons.tune_rounded,
          };
    final metaStyle = context.ispectMetaStyle;
    final stacksTrailing = stacksRowFacts(context);
    final trailingText = Text(trailing ?? time, style: metaStyle);
    final text = Text(
      step.text,
      textDirection: TextDirection.ltr,
      style: context.ispectRowTitleStyle.copyWith(
        color: step.isFailure ? errorColor : textColor,
      ),
    );
    final highlight = rowHighlight(
      context,
      isSelected: isSelected,
      isMatch: isMatch,
      isFocusedMatch: isFocusedMatch,
    );

    final row = Semantics(
      identifier: 'ispect-step',
      container: true,
      button: onTap != null,
      selected: isSelected,
      label: [
        '$number',
        time,
        step.text,
        if (repeats > 1) '×$repeats',
        ?failure,
      ].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: onShowMoment == null ? highlight : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: context.ispectMinTargetSize),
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
                      '$number',
                      textAlign: TextAlign.end,
                      style: metaStyle,
                    ),
                  ),
                  const Gap(ISpectConstants.rowGap),
                  Icon(
                    icon,
                    size: ISpectConstants.rowIconSize,
                    color: step.isFailure ? errorColor : textColor,
                  ),
                  const Gap(ISpectConstants.rowGap),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (repeats > 1)
                          Row(
                            children: [
                              Flexible(child: text),
                              const Gap(ISpectConstants.standardGap),
                              RepeatCountBadge(count: repeats),
                            ],
                          )
                        else
                          text,
                        if (stacksTrailing) trailingText,
                      ],
                    ),
                  ),
                  if (!stacksTrailing) ...[
                    const Gap(ISpectConstants.rowGap),
                    trailingText,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (onShowMoment == null) return row;

    return Material(
      color: highlight,
      child: Row(
        children: [
          Expanded(child: row),
          Semantics(
            identifier: 'ispect-step-show-moment',
            child: IconButton(
              style: IconButton.styleFrom(
                minimumSize: Size.square(context.ispectMinTargetSize),
                tapTargetSize: context.ispectTapTargetSize,
                visualDensity: VisualDensity.standard,
                foregroundColor: textColor,
              ),
              onPressed: onShowMoment,
              tooltip: context.ispectL10n.replayShowMoment,
              icon: Icon(
                isSelected
                    ? Icons.play_circle_filled_rounded
                    : Icons.play_circle_outline_rounded,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
