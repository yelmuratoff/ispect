import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:material_ui/material_ui.dart';

class BugReportWindowSelector extends StatelessWidget {
  const BugReportWindowSelector({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final BugReportWindow selected;
  final ValueChanged<BugReportWindow>? onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final onSelected = this.onSelected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.bugReportWindow,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: context.appTheme.textColor,
          ),
        ),
        const Gap(8),
        Wrap(
          spacing: 8,
          children: [
            for (final window in BugReportWindow.values)
              Semantics(
                identifier: 'ispect-bug-report-window-${window.name}',
                child: ChoiceChip(
                  label: Text(switch (window.duration) {
                    null => l10n.bugReportWindowSession,
                    final duration => l10n.bugReportWindowMinutes(
                      duration.inMinutes,
                    ),
                  }),
                  selected: window == selected,
                  materialTapTargetSize: context.ispectTapTargetSize,
                  onSelected: onSelected == null
                      ? null
                      : (_) => onSelected(window),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
