import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/bug_report/controllers/unsent_reports.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_expander.dart';
import 'package:material_ui/material_ui.dart';

/// The reports that wait to be sent again, folded until they are asked for.
class BugReportUnsent extends StatelessWidget {
  const BugReportUnsent({
    required this.unsent,
    required this.isExpanded,
    required this.onToggle,
    required this.onSend,
    required this.onDelete,
    super.key,
  });

  final UnsentReports unsent;
  final bool isExpanded;
  final VoidCallback onToggle;

  /// Null when the app no longer sends reports itself.
  final ValueChanged<UnsentReport>? onSend;
  final ValueChanged<UnsentReport> onDelete;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      BugReportExpander(
        identifier: 'ispect-bug-report-unsent',
        label: context.ispectL10n.bugReportUnsent(unsent.reports.length),
        isExpanded: isExpanded,
        onPressed: onToggle,
      ),
      if (isExpanded)
        for (final report in unsent.reports)
          Padding(
            key: ValueKey(report.id),
            padding: const EdgeInsets.only(top: 8),
            child: _UnsentReportCard(
              report: report,
              isSending: unsent.isSendingReport(report),
              hasFailed: unsent.hasFailed(report),
              onSend: unsent.isSending ? null : onSend,
              canSend: onSend != null,
              onDelete: onDelete,
            ),
          ),
    ],
  );
}

class _UnsentReportCard extends StatelessWidget {
  const _UnsentReportCard({
    required this.report,
    required this.isSending,
    required this.hasFailed,
    required this.canSend,
    required this.onSend,
    required this.onDelete,
  });

  final UnsentReport report;
  final bool isSending;
  final bool hasFailed;
  final bool canSend;
  final ValueChanged<UnsentReport>? onSend;
  final ValueChanged<UnsentReport> onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final onSend = this.onSend;
    return ISpectBorderedSurface(
      backgroundColor: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            report.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.appTheme.textColor),
          ),
          const Gap(4),
          Text(
            _timeOf(context),
            style: TextStyle(
              color: context.ispectMutedColor,
              fontSize: ISpectFontSize.meta,
            ),
          ),
          if (isSending) ...[
            const Gap(8),
            LinearProgressIndicator(semanticsLabel: l10n.bugReportSending),
          ] else if (hasFailed) ...[
            const Gap(8),
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.bugReportStillUnsent,
                style: TextStyle(color: context.appTheme.colorScheme.error),
              ),
            ),
          ],
          const Gap(8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (canSend)
                Semantics(
                  identifier: 'ispect-bug-report-send-again',
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: context.ispectMinButtonSize,
                    ),
                    onPressed: onSend == null ? null : () => onSend(report),
                    child: Text(l10n.retry),
                  ),
                ),
              Semantics(
                identifier: 'ispect-bug-report-delete-unsent',
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: context.ispectMinButtonSize,
                  ),
                  onPressed: isSending ? null : () => onDelete(report),
                  child: Text(l10n.bugReportDeleteUnsent),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _timeOf(BuildContext context) {
    final texts = MaterialLocalizations.of(context);
    final time = report.createdAt;
    return '${texts.formatShortMonthDay(time)}, '
        '${texts.formatTimeOfDay(TimeOfDay.fromDateTime(time), alwaysUse24HourFormat: true)}';
  }
}
