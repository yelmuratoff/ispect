import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/session_steps_service.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/view_mode_places.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/steps_screen_header.dart';
import 'package:ispect_list/ispect_list.dart';
import 'package:material_ui/material_ui.dart';

/// The line of code that turns tap recording on.
const stepsSetupLine = 'ISpectOptions(recordUserActions: true)';

/// The number of steps and screens, such as "10 steps · 2 screens".
String stepsSummaryOf(
  ISpectGeneratedLocalization l10n,
  SessionStepList steps,
) => [
  l10n.stepCount(steps.steps.length),
  if (steps.screenCount > 0) l10n.screenCount(steps.screenCount),
].join(' · ');

/// The line above the steps with their number.
class StepsSummary extends StatelessWidget {
  const StepsSummary({
    required this.steps,
    required this.backgroundColor,
    super.key,
  });

  final SessionStepList steps;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) => Material(
    color: backgroundColor,
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ISpectConstants.rowHorizontalPadding,
        vertical: ISpectConstants.standardVerticalPadding,
      ),
      child: Text(
        stepsSummaryOf(context.ispectL10n, steps),
        style: TextStyle(
          fontSize: ISpectFontSize.body,
          fontWeight: FontWeight.w500,
          color: context.ispectMutedColor,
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
      padding: const EdgeInsetsDirectional.only(
        start: ISpectConstants.rowHorizontalPadding,
        end: 4,
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: ISpectConstants.rowIconSize,
            color: color,
          ),
          const Gap(8),
          Expanded(
            child: Text(
              context.ispectL10n.stepsTapsOff,
              style: TextStyle(fontSize: ISpectFontSize.body, color: color),
            ),
          ),
          Semantics(
            identifier: 'ispect-steps-notice-dismiss',
            child: IconButton(
              tooltip: context.ispectL10n.close,
              onPressed: onDismiss,
              icon: const Icon(
                Icons.close_rounded,
                size: ISpectConstants.rowIconSize,
              ),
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
          fontSize: ISpectFontSize.body,
          color: context.appTheme.textColor,
        ),
      ),
      const Gap(4),
      Semantics(
        identifier: 'ispect-steps-setup-copy',
        child: TextButton.icon(
          style: TextButton.styleFrom(minimumSize: context.ispectMinButtonSize),
          onPressed: () => copyClipboard(context, value: stepsSetupLine),
          icon: const Icon(
            Icons.copy_rounded,
            size: ISpectConstants.rowIconSize,
          ),
          label: Text(context.ispectL10n.copy),
        ),
      ),
    ],
  );
}

/// The steps under their screens as a lazy list.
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
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final activeId = viewController.activeData?.id;
    final activeRow = activeId == null ? null : steps.rowOf(activeId);
    return SuperSliverList.builder(
      listController: listController,
      keepVisibleItem: true,
      initialIndex: initialRow?.index,
      initialOffset: initialRow?.offset ?? 0,
      itemCount: steps.rows.length,
      findChildIndexCallback: (key) =>
          key is ValueKey<String> ? steps.rowOfKey(key.value) : null,
      itemBuilder: (context, index) {
        final row = steps.rows[index];
        final logs = [for (final id in row.logIds) ?steps.logOf(id)];
        final log = logs.firstOrNull;
        final matches = logs.map(viewController.matchStateForRow).toSet();
        final isFocusedMatch = matches.contains(SearchMatchState.focused);
        final isMatch =
            !isFocusedMatch && matches.contains(SearchMatchState.match);
        final onTap = log == null ? null : () => onOpen(log);
        final key = ValueKey(row.key);
        return switch (row) {
          StepsScreenRow() => StepsScreenHeader(
            key: key,
            screen: row,
            isSelected: activeRow == index,
            isMatch: isMatch,
            isFocusedMatch: isFocusedMatch,
            onTap: onTap,
          ),
          StepsEntryRow(:final step, :final offset) => StepTile(
            key: key,
            number: row.number,
            step: step,
            repeats: row.repeats,
            trailing: offset == null
                ? null
                : '+${l10n.durationLabel(offset, inSeconds: true)}',
            isSelected: activeRow == index,
            isMatch: isMatch,
            isFocusedMatch: isFocusedMatch,
            onTap: onTap,
          ),
        };
      },
    );
  }
}
