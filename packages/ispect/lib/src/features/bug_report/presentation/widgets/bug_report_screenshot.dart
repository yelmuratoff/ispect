import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/presentation/screens/screenshot_editor_screen.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/report_image_view.dart';
import 'package:material_ui/material_ui.dart';

/// The screenshot part of the form.
class BugReportScreenshot extends StatelessWidget {
  const BugReportScreenshot({required this.controller, super.key});

  final BugReportController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final style = TextStyle(color: context.appTheme.textColor);
    final isSending = controller.isSending;
    final covered = Text(l10n.bugReportScreenshotCovered, style: style);

    final List<Widget> children;
    if (controller.screenshot case final screenshot?) {
      children = [
        ReportImageView(
          image: screenshot,
          semanticsLabel: l10n.reportScreenshot,
        ),
        const Gap(4),
        covered,
        Wrap(
          spacing: 8,
          children: [
            _action(
              context,
              identifier: 'ispect-bug-report-edit-screenshot',
              icon: Icons.edit_outlined,
              label: l10n.bugReportEditScreenshot,
              onPressed: isSending
                  ? null
                  : () => unawaited(_edit(context, screenshot)),
            ),
            _action(
              context,
              identifier: 'ispect-bug-report-remove-screenshot',
              icon: Icons.delete_outline_rounded,
              label: l10n.bugReportRemoveScreenshot,
              onPressed: isSending ? null : controller.removeScreenshot,
            ),
            if (controller.canUseCurrentScreen)
              _action(
                context,
                identifier: 'ispect-bug-report-use-current-screen',
                icon: Icons.refresh_rounded,
                label: l10n.bugReportUseCurrentScreen,
                onPressed: isSending ? null : controller.attachScreenshot,
              ),
          ],
        ),
      ];
    } else {
      children = switch (controller.screenshotState) {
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
                  child: Text(l10n.bugReportCapturing, style: style),
                ),
              ),
            ],
          ),
          const Gap(4),
          covered,
        ],
        ScreenshotState.available => [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Semantics(
              identifier: 'ispect-bug-report-add-screenshot',
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: context.ispectMinButtonSize,
                ),
                onPressed: isSending ? null : controller.attachScreenshot,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(l10n.bugReportAddScreenshot),
              ),
            ),
          ),
          const Gap(4),
          covered,
        ],
        ScreenshotState.unavailable => [
          Text(l10n.bugReportScreenshotUnavailable, style: style),
        ],
      };
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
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

  Widget _action(
    BuildContext context, {
    required String identifier,
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) => Semantics(
    identifier: identifier,
    child: TextButton.icon(
      style: TextButton.styleFrom(minimumSize: context.ispectMinButtonSize),
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    ),
  );
}
