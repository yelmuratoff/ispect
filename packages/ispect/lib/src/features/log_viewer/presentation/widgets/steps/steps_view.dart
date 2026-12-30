import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/session_steps_service.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/logs_view_pipeline.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/time_gap_divider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

/// The line of code that turns tap recording on.
const stepsSetupLine = 'ISpectOptions(recordUserActions: true)';

/// The number of steps and a button that copies them.
class StepsActions extends StatelessWidget {
  const StepsActions({
    required this.steps,
    required this.backgroundColor,
    super.key,
  });

  final List<SessionStep> steps;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final colorScheme = context.appTheme.colorScheme;
    return Material(
      color: backgroundColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                l10n.stepCount(steps.length),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const Gap(8),
            Semantics(
              identifier: 'ispect-steps-copy',
              child: Tooltip(
                message: l10n.stepsCopyMarkdown,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: context.ispectMinButtonSize,
                    padding: const EdgeInsetsDirectional.only(start: 12),
                    foregroundColor: colorScheme.onSurface,
                  ),
                  onPressed: () => copyClipboard(
                    context,
                    value: SessionSteps.toMarkdown(steps),
                    showValue: false,
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: Text(l10n.copy),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Says that the steps hold no taps because recording is off.
class StepsTapsOffNotice extends StatelessWidget {
  const StepsTapsOffNotice({required this.onDismiss, super.key});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final color = context.appTheme.textColor;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: color),
          const Gap(8),
          Expanded(
            child: Text(
              context.ispectL10n.stepsTapsOff,
              style: TextStyle(fontSize: 12, color: color),
            ),
          ),
          Semantics(
            identifier: 'ispect-steps-notice-dismiss',
            child: IconButton(
              tooltip: context.ispectL10n.close,
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

/// The setup line with a button that copies it.
class StepsSetupLine extends StatelessWidget {
  const StepsSetupLine({super.key});

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        stepsSetupLine,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 12,
          color: context.appTheme.textColor,
        ),
      ),
      const Gap(4),
      Semantics(
        identifier: 'ispect-steps-setup-copy',
        child: TextButton.icon(
          style: TextButton.styleFrom(minimumSize: context.ispectMinButtonSize),
          onPressed: () => copyClipboard(context, value: stepsSetupLine),
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: Text(context.ispectL10n.copy),
        ),
      ),
    ],
  );
}

/// The steps as a lazy list.
class StepsList extends StatelessWidget {
  const StepsList({
    required this.steps,
    required this.listController,
    required this.viewController,
    required this.onOpen,
    super.key,
  });

  final SessionStepList steps;
  final ListController listController;
  final ISpectViewController viewController;
  final ValueChanged<ISpectLogData> onOpen;

  @override
  Widget build(BuildContext context) => SuperSliverList.builder(
    listController: listController,
    itemCount: steps.steps.length,
    findChildIndexCallback: (key) =>
        key is ValueKey<String> ? steps.rowOf(key.value) : null,
    itemBuilder: (context, index) {
      final step = steps.steps[index];
      final log = steps.logOf(step.logId);
      final match = log == null
          ? SearchMatchState.none
          : viewController.matchStateForRow(log);
      final gap = steps.gapBefore(index, atLeast: LogsViewPipeline.minTimeGap);
      return Column(
        key: ValueKey(step.logId),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (gap != null) TimeGapDivider(gap: gap),
          StepTile(
            number: index + 1,
            step: step,
            isSelected: viewController.activeData?.id == step.logId,
            isMatch: match == SearchMatchState.match,
            isFocusedMatch: match == SearchMatchState.focused,
            onTap: log == null ? null : () => onOpen(log),
          ),
        ],
      );
    },
  );
}
