import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_reveal.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/bug_report/controllers/unsent_reports.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_actions.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_row.dart';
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
  Widget build(BuildContext context) => ISpectBorderedSurface(
    backgroundColor: context.ispectCardColor,
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BugReportRow(
          identifier: 'ispect-bug-report-unsent',
          icon: Icons.schedule_send_rounded,
          title: context.ispectL10n.bugReportUnsent(unsent.reports.length),
          isHeader: true,
          isExpanded: isExpanded,
          onPressed: onToggle,
        ),
        ISpectReveal(
          isExpanded: isExpanded,
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final report in unsent.reports) ...[
                const Divider(),
                _UnsentReport(
                  key: ValueKey(report.id),
                  report: report,
                  isSending: unsent.isSendingReport(report),
                  hasFailed: unsent.hasFailed(report),
                  onSend: unsent.isSending ? null : onSend,
                  canSend: onSend != null,
                  onDelete: onDelete,
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class _UnsentReport extends StatelessWidget {
  const _UnsentReport({
    required this.report,
    required this.isSending,
    required this.hasFailed,
    required this.canSend,
    required this.onSend,
    required this.onDelete,
    super.key,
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
    return Padding(
      padding: const EdgeInsets.all(BugReportRow.inset),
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
          BugReportActions(
            actions: [
              if (canSend)
                BugReportAction(
                  identifier: 'ispect-bug-report-send-again',
                  icon: Icons.refresh_rounded,
                  label: l10n.retry,
                  onPressed: onSend == null ? null : () => onSend(report),
                ),
              BugReportAction(
                identifier: 'ispect-bug-report-delete-unsent',
                icon: Icons.delete_outline_rounded,
                label: l10n.bugReportDeleteUnsent,
                onPressed: isSending ? null : () => onDelete(report),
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
