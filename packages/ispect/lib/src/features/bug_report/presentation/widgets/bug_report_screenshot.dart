import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/presentation/screens/screenshot_editor_screen.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_actions.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/report_image_view.dart';
import 'package:ispect/src/features/replay/replay_player.dart';
import 'package:material_ui/material_ui.dart';

/// The screenshot part of the form.
class BugReportScreenshot extends StatelessWidget {
  const BugReportScreenshot({required this.controller, super.key});

  final BugReportController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final mutedStyle = TextStyle(color: context.ispectMutedColor);
    final isSending = controller.isSending;
    final hasReplay = controller.replayFrames.isNotEmpty;
    final pickFromReplay = BugReportAction(
      identifier: 'ispect-bug-report-choose-from-replay',
      icon: Icons.video_library_outlined,
      label: l10n.bugReportChooseFromReplay,
      onPressed: isSending ? null : () => unawaited(_pickFromReplay(context)),
    );

    if (controller.screenshot case final screenshot?) {
      final otherPictures = [
        if (hasReplay) pickFromReplay,
        if (controller.canUseCurrentScreen)
          BugReportAction(
            identifier: 'ispect-bug-report-use-current-screen',
            icon: Icons.refresh_rounded,
            label: l10n.bugReportUseCurrentScreen,
            onPressed: isSending ? null : controller.attachScreenshot,
          ),
      ];
      return ISpectBorderedSurface(
        backgroundColor: context.ispectCardColor,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReportImageView(
              image: screenshot,
              semanticsLabel: l10n.reportScreenshot,
            ),
            const Gap(8),
            Text(l10n.bugReportScreenshotCovered, style: mutedStyle),
            const Gap(12),
            BugReportActions(
              actions: [
                BugReportAction(
                  identifier: 'ispect-bug-report-edit-screenshot',
                  icon: Icons.edit_outlined,
                  label: l10n.bugReportEditScreenshot,
                  onPressed: isSending
                      ? null
                      : () => unawaited(_edit(context, screenshot)),
                ),
                BugReportAction(
                  identifier: 'ispect-bug-report-remove-screenshot',
                  icon: Icons.delete_outline_rounded,
                  label: l10n.bugReportRemoveScreenshot,
                  onPressed: isSending ? null : controller.removeScreenshot,
                ),
              ],
            ),
            if (otherPictures.isNotEmpty) ...[
              const Gap(8),
              BugReportActions(actions: otherPictures),
            ],
          ],
        ),
      );
    }

    final actions = [
      if (controller.screenshotState == ScreenshotState.available)
        BugReportAction(
          identifier: 'ispect-bug-report-add-screenshot',
          icon: Icons.add_photo_alternate_outlined,
          label: l10n.bugReportAddScreenshot,
          onPressed: isSending ? null : controller.attachScreenshot,
        ),
      if (hasReplay) pickFromReplay,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...switch (controller.screenshotState) {
          ScreenshotState.available => const [],
          ScreenshotState.capturing => [
            Row(
              children: [
                SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: l10n.bugReportCapturing,
                  ),
                ),
                const Gap(8),
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(l10n.bugReportCapturing, style: mutedStyle),
                  ),
                ),
              ],
            ),
            if (hasReplay) const Gap(8),
          ],
          ScreenshotState.unavailable => [
            Text(l10n.bugReportScreenshotUnavailable, style: mutedStyle),
            if (hasReplay) const Gap(8),
          ],
        },
        if (actions.isNotEmpty) BugReportActions(actions: actions),
      ],
    );
  }

  Future<void> _pickFromReplay(BuildContext context) async {
    final model = ISpect.read(context);
    final frames = controller.replayFrames;
    final steps = controller.contents.steps;
    final picked = await Navigator.of(context).push(
      MaterialPageRoute<ISpectReportImage>(
        builder: (_) => ISpectScopeController(
          model: model,
          child: ReplayScreen(frames: frames, steps: steps, canPickFrame: true),
        ),
        settings: const RouteSettings(name: 'ISpect Replay'),
      ),
    );
    if (picked != null) controller.useReplayFrame(picked);
  }

  Future<void> _edit(BuildContext context, ISpectReportImage image) async {
    final edited = await Navigator.of(context).push(
      ScreenshotEditorScreen.route(
        model: ISpect.read(context),
        image: image,
        maxBytes: controller.screenshotMaxBytes,
      ),
    );
    if (edited != null) controller.replaceScreenshot(edited);
  }
}
