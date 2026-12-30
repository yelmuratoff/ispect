import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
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

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final textColor = theme.textColor;
    final errorColor = theme.colorScheme.error;
    final primary = theme.colorScheme.primary;
    final time = [
      step.time.hour,
      step.time.minute,
      step.time.second,
    ].map((part) => part.toString().padLeft(2, '0')).join(':');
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
    final metaStyle = TextStyle(
      fontSize: 11,
      color: theme.colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final highlight = isFocusedMatch
        ? primary.withValues(alpha: 0.2)
        : isSelected
        ? primary.withValues(alpha: 0.12)
        : isMatch
        ? primary.withValues(alpha: 0.07)
        : Colors.transparent;

    final row = Semantics(
      identifier: 'ispect-step',
      container: true,
      button: onTap != null,
      selected: isSelected,
      label: ['$number', time, step.text, ?failure].join(', '),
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
                  Text(time, style: metaStyle),
                  const Gap(10),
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
                        Text(
                          step.text,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(fontSize: 13, color: textColor),
                        ),
                        if (failure != null)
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
