import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/bug_report/controllers/marked_moments.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_field.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/viewer_row.dart';
import 'package:material_ui/material_ui.dart';

/// The moments that go into the report.
class BugReportMarks extends StatelessWidget {
  const BugReportMarks({
    required this.moments,
    required this.onRemove,
    super.key,
  });

  final List<MarkedMoment> moments;
  final ValueChanged<MarkedMoment>? onRemove;

  @override
  Widget build(BuildContext context) => Semantics(
    identifier: 'ispect-bug-report-marks',
    container: true,
    explicitChildNodes: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BugReportFieldLabel(context.ispectL10n.bugReportMarks),
        const Gap(8),
        ISpectBorderedSurface(
          backgroundColor: context.ispectCardColor,
          child: Column(
            children: [
              for (final moment in moments)
                _MomentRow(
                  key: ValueKey(moment.logId),
                  moment: moment,
                  onRemove: onRemove,
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _MomentRow extends StatelessWidget {
  const _MomentRow({required this.moment, required this.onRemove, super.key});

  final MarkedMoment moment;
  final ValueChanged<MarkedMoment>? onRemove;

  @override
  Widget build(BuildContext context) {
    final color = context.appTheme.textColor;
    final onRemove = this.onRemove;
    return Row(
      children: [
        Icon(Icons.bookmark_rounded, color: context.ispectMutedColor),
        const Gap(8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                formatClockTime(moment.time),
                textDirection: TextDirection.ltr,
                style: TextStyle(color: color),
              ),
              if (moment.label.isNotEmpty)
                Text(
                  moment.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.ispectMutedColor,
                    fontSize: ISpectFontSize.meta,
                  ),
                ),
            ],
          ),
        ),
        Semantics(
          identifier: 'ispect-bug-report-remove-mark',
          child: IconButton(
            style: IconButton.styleFrom(
              minimumSize: context.ispectMinButtonSize,
            ),
            icon: const Icon(Icons.close_rounded),
            tooltip: context.ispectL10n.bugReportRemoveMark,
            onPressed: onRemove == null ? null : () => onRemove(moment),
          ),
        ),
      ],
    );
  }
}
