import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:material_ui/material_ui.dart';

/// The main action of the form, with the progress and the failure of it.
class BugReportSubmitBar extends StatelessWidget {
  const BugReportSubmitBar({
    required this.canShare,
    required this.isSending,
    required this.hasFailed,
    required this.onSubmit,
    super.key,
  });

  final bool canShare;
  final bool isSending;
  final bool hasFailed;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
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
          if (hasFailed) ...[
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
                      l10n.bugReportFailed,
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
                minimumSize: Size.fromHeight(
                  context.ispectMinButtonSize.height,
                ),
              ),
              onPressed: isSending ? null : onSubmit,
              icon: Icon(
                canShare ? Icons.send_rounded : Icons.save_alt_rounded,
              ),
              label: Text(canShare ? l10n.composerSend : l10n.bugReportSave),
            ),
          ),
        ],
      ),
    );
  }
}
