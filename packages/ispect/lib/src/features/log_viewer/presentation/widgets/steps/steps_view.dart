import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/session_steps_service.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/view_mode_places.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:ispect_list/ispect_list.dart';
import 'package:material_ui/material_ui.dart';

/// The line of code that turns tap recording on.
const stepsSetupLine = 'ISpectOptions(recordUserActions: true)';

/// Actions of the steps view.
class StepsActions extends StatelessWidget {
  const StepsActions({
    required this.steps,
    required this.backgroundColor,
    super.key,
  });

  final List<SessionStep> steps;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) => Material(
    color: backgroundColor,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Semantics(
          identifier: 'ispect-steps-copy',
          child: TextButton.icon(
            style: TextButton.styleFrom(
              minimumSize: const Size.square(kMinInteractiveDimension),
              foregroundColor: context.appTheme.textColor,
            ),
            onPressed: () => copyClipboard(
              context,
              value: SessionSteps.toMarkdown(steps),
              showValue: false,
            ),
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: Text(context.ispectL10n.stepsCopyMarkdown),
          ),
        ),
      ),
    ),
  );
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
          style: TextButton.styleFrom(
            minimumSize: const Size.square(kMinInteractiveDimension),
          ),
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
    this.initialRow,
    super.key,
  });

  final SessionStepList steps;
  final ListController listController;
  final InitialRow? initialRow;
  final ISpectViewController viewController;
  final ValueChanged<ISpectLogData> onOpen;

  @override
  Widget build(BuildContext context) => SuperSliverList.builder(
    listController: listController,
    keepVisibleItem: true,
    initialIndex: initialRow?.index,
    initialOffset: initialRow?.offset ?? 0,
    itemCount: steps.steps.length,
    findChildIndexCallback: (key) =>
        key is ValueKey<String> ? steps.rowOf(key.value) : null,
    itemBuilder: (context, index) {
      final step = steps.steps[index];
      final log = steps.logOf(step.logId);
      final match = log == null
          ? SearchMatchState.none
          : viewController.matchStateForRow(log);
      return StepTile(
        key: ValueKey(step.logId),
        step: step,
        isSelected: viewController.activeData?.id == step.logId,
        isMatch: match == SearchMatchState.match,
        isFocusedMatch: match == SearchMatchState.focused,
        onTap: log == null ? null : () => onOpen(log),
      );
    },
  );
}
