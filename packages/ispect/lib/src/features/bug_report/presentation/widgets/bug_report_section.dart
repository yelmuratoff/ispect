import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_expand_icon.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_field.dart';
import 'package:material_ui/material_ui.dart';

/// The header of a folded part of the form. It tells what is inside while the
/// part is closed.
class BugReportSectionHeader extends StatelessWidget {
  const BugReportSectionHeader({
    required this.identifier,
    required this.title,
    required this.summary,
    required this.isExpanded,
    required this.onPressed,
    this.note,
    super.key,
  });

  final String identifier;
  final String title;

  /// A quiet remark after [title].
  final String? note;
  final String summary;
  final bool isExpanded;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final mutedStyle = TextStyle(
      color: context.ispectMutedColor,
      fontSize: ISpectFontSize.title,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.ispectSubtleBorderColor)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          identifier: identifier,
          button: true,
          expanded: isExpanded,
          child: InkWell(
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: context.ispectMinButtonSize.height,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              BugReportFieldLabel(title),
                              if (note case final note?)
                                Text(note, style: mutedStyle),
                            ],
                          ),
                          if (!isExpanded) ...[
                            const Gap(4),
                            Text(
                              summary,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: mutedStyle,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Gap(12),
                    ISpectExpandIcon(
                      isExpanded: isExpanded,
                      color: context.ispectMutedColor,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
