import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_expand_icon.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:material_ui/material_ui.dart';

/// A row of a card in the bug report form. With [isExpanded] it unfolds what
/// follows.
class BugReportRow extends StatelessWidget {
  const BugReportRow({
    required this.icon,
    this.title,
    this.identifier,
    this.note,
    this.details = const [],
    this.detailsMaxLines,
    this.detailsDirection,
    this.isHeader = false,
    this.isExpanded,
    this.onPressed,
    this.trailing,
    this.child,
    super.key,
  });

  /// The space between the side of a card and its content.
  static const double inset = 14;
  static const double _iconSize = 20;
  static const double _iconGap = 12;

  final IconData icon;
  final String? title;
  final String? identifier;

  /// A quiet remark after [title].
  final String? note;

  /// Quiet lines below [title].
  final List<String> details;
  final int? detailsMaxLines;
  final TextDirection? detailsDirection;

  /// Whether the row is the title of a card.
  final bool isHeader;
  final bool? isExpanded;
  final VoidCallback? onPressed;
  final Widget? trailing;

  /// The controls of the row, below [details].
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final mutedColor = context.ispectMutedColor;
    final isExpanded = this.isExpanded;
    final onPressed = this.onPressed;
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: inset, vertical: 10),
        child: Row(
          crossAxisAlignment: child == null
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Icon(icon, size: _iconSize, color: mutedColor),
            const Gap(_iconGap),
            Expanded(child: _RowText(row: this)),
            if (trailing case final trailing?) ...[const Gap(8), trailing],
            if (isExpanded != null) ...[
              const Gap(8),
              ISpectExpandIcon(isExpanded: isExpanded, color: mutedColor),
            ],
          ],
        ),
      ),
    );
    if (onPressed == null) {
      return Semantics(
        identifier: identifier,
        container: true,
        explicitChildNodes: true,
        child: content,
      );
    }
    return Material(
      type: MaterialType.transparency,
      child: Semantics(
        identifier: identifier,
        button: true,
        expanded: isExpanded,
        child: InkWell(
          onTap: onPressed,
          customBorder: ISpectSquircle.border(),
          child: content,
        ),
      ),
    );
  }
}

class _RowText extends StatelessWidget {
  const _RowText({required this.row});

  final BugReportRow row;

  @override
  Widget build(BuildContext context) {
    final mutedStyle = TextStyle(
      color: context.ispectMutedColor,
      fontSize: ISpectFontSize.title,
    );
    final maxLines = row.detailsMaxLines;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (row.title case final title?)
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: context.appTheme.textColor,
                  fontSize: ISpectFontSize.value,
                  fontWeight: row.isHeader ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (row.note case final note?) Text(note, style: mutedStyle),
            ],
          ),
        for (final line in row.details)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              line,
              maxLines: maxLines,
              overflow: maxLines == null ? null : TextOverflow.ellipsis,
              textDirection: row.detailsDirection,
              style: mutedStyle,
            ),
          ),
        if (row.child case final child?) ...[const Gap(8), child],
      ],
    );
  }
}
