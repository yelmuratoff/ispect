import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:material_ui/material_ui.dart';

/// [time] as hours, minutes and seconds.
String formatStepTime(DateTime time) => [
  time.hour,
  time.minute,
  time.second,
].map((part) => part.toString().padLeft(2, '0')).join(':');

/// The tint of a selected or found row over [base].
Color stepHighlight(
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

  /// Whether times go below the text because the text is large.
  static bool stacksTimes(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(10) > 13;

  /// The style of numbers and times.
  static TextStyle metaStyleOf(BuildContext context) => TextStyle(
    fontSize: 11,
    color: context.appTheme.colorScheme.onSurfaceVariant,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  final int number;
  final SessionStep step;
  final VoidCallback? onTap;
  final bool isSelected;
  final bool isMatch;
  final bool isFocusedMatch;

  /// Adds a trailing button that shows the replay at this step.
  final VoidCallback? onShowMoment;

  /// Replaces the clock time at the start with this text at the end.
  final String? trailing;

  /// How many equal steps the row stands for.
  final int repeats;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final textColor = theme.textColor;
    final errorColor = theme.colorScheme.error;
    final time = formatStepTime(step.time);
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
    final metaStyle = metaStyleOf(context);
    final trailing = this.trailing;
    final stacksTrailing = trailing != null && stacksTimes(context);
    final trailingText = trailing == null
        ? null
        : Text(trailing, style: metaStyle);
    final emphasizesFailure = step.isFailure && trailing != null;
    final text = Text(
      step.text,
      textDirection: TextDirection.ltr,
      style: TextStyle(
        fontSize: 13,
        fontWeight: emphasizesFailure ? FontWeight.w600 : null,
        color: emphasizesFailure ? errorColor : textColor,
      ),
    );
    final highlight = stepHighlight(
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                  const Gap(10),
                  if (trailing == null) ...[
                    Text(time, style: metaStyle),
                    const Gap(10),
                  ],
                  Icon(
                    icon,
                    size: 18,
                    color: step.isFailure ? errorColor : textColor,
                  ),
                  const Gap(10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (repeats > 1)
                          Row(
                            children: [
                              Flexible(child: text),
                              const Gap(6),
                              _RepeatCount(repeats),
                            ],
                          )
                        else
                          text,
                        if (stacksTrailing) ?trailingText,
                        if (failure != null && trailing == null)
                          Text(
                            failure,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: errorColor,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (trailingText != null && !stacksTrailing) ...[
                    const Gap(10),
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

class _RepeatCount extends StatelessWidget {
  const _RepeatCount(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ISpectSquircle.decoration(
      color: context.ispectCardColor,
      radius: ISpectConstants.smallBorderRadius,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      child: Text('×$count', style: StepTile.metaStyleOf(context)),
    ),
  );
}
