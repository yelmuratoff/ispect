import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/last_launch_tile.dart';
import 'package:material_ui/material_ui.dart';

/// Offers to report the launch that crashed, and the way back to this one.
class BugReportLaunch extends StatelessWidget {
  const BugReportLaunch({
    required this.controller,
    required this.end,
    super.key,
  });

  final BugReportController controller;
  final LaunchEnd end;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final textTheme = context.appTheme.textTheme;
    final isChosen = controller.isAboutLastLaunch;
    final isBusy = controller.isSending || controller.isLoadingLaunch;
    return Semantics(
      identifier: 'ispect-bug-report-launch',
      container: true,
      explicitChildNodes: true,
      child: ISpectBorderedSurface(
        backgroundColor: isChosen
            ? context.ispectCardColor
            : Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isChosen ? l10n.bugReportAboutLastLaunch : l10n.lastLaunch,
              style: textTheme.titleSmall,
            ),
            const Gap(4),
            LaunchEndSummary(end: end),
            if (isChosen && !controller.hasLaunchLogs) ...[
              const Gap(4),
              Text(l10n.launchLogsMissing, style: textTheme.bodySmall),
            ],
            const Gap(8),
            Semantics(
              identifier: 'ispect-bug-report-switch-launch',
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: context.ispectMinButtonSize,
                ),
                onPressed: isBusy
                    ? null
                    : isChosen
                    ? controller.reportThisLaunch
                    : () => unawaited(controller.reportLastLaunch()),
                child: Text(
                  isChosen
                      ? l10n.bugReportCurrentLaunch
                      : l10n.bugReportLastLaunch,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
