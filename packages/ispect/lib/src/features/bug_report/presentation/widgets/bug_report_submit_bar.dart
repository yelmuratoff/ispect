import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_actions.dart';
import 'package:material_ui/material_ui.dart';

/// The actions of the form, with the progress and the failure of them.
class BugReportSubmitBar extends StatelessWidget {
  const BugReportSubmitBar({
    required this.canShare,
    required this.sendsReport,
    required this.isSending,
    required this.isBusy,
    required this.failure,
    required this.onSubmit,
    required this.onExportFile,
    required this.onCopyText,
    required this.onSendLater,
    super.key,
  });

  final bool canShare;

  /// Whether the main action sends the report to a tracker.
  final bool sendsReport;
  final bool isSending;

  /// Whether the actions have to wait.
  final bool isBusy;
  final String? failure;
  final VoidCallback onSubmit;

  /// Shares or saves the file when the main action does something else.
  final VoidCallback onExportFile;
  final VoidCallback onCopyText;

  /// Keeps the report that was not sent, or null when that is not possible.
  final VoidCallback? onSendLater;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final sends = sendsReport || canShare;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isSending) ...[
            LinearProgressIndicator(semanticsLabel: l10n.bugReportSending),
            const Gap(8),
          ],
          if (failure case final failure?) ...[
            Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: context.appTheme.colorScheme.error,
                  ),
                  const Gap(8),
                  Expanded(
                    child: Text(
                      failure,
                      style: TextStyle(
                        color: context.appTheme.colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Gap(8),
          ],
          Semantics(
            identifier: 'ispect-bug-report-send',
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(kMinInteractiveDimension),
                visualDensity: VisualDensity.standard,
              ),
              onPressed: isBusy ? null : onSubmit,
              icon: Icon(sends ? Icons.send_rounded : Icons.save_alt_rounded),
              label: Text(sends ? l10n.composerSend : l10n.bugReportSave),
            ),
          ),
          const Gap(8),
          BugReportActions(
            actions: [
              if (onSendLater case final onSendLater?)
                BugReportAction(
                  identifier: 'ispect-bug-report-send-later',
                  icon: Icons.schedule_send_rounded,
                  label: l10n.bugReportSendLater,
                  onPressed: isBusy ? null : onSendLater,
                ),
              BugReportAction(
                identifier: 'ispect-bug-report-copy-text',
                icon: Icons.copy_rounded,
                label: l10n.bugReportCopyText,
                onPressed: isBusy ? null : onCopyText,
              ),
              if (sendsReport)
                BugReportAction(
                  identifier: 'ispect-bug-report-file',
                  icon: canShare ? Icons.share_rounded : Icons.save_alt_rounded,
                  label: canShare
                      ? l10n.bugReportShareFile
                      : l10n.bugReportSave,
                  onPressed: isBusy ? null : onExportFile,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
