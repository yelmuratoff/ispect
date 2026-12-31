import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:material_ui/material_ui.dart';

/// The row that unfolds a part of the bug report form.
class BugReportExpander extends StatelessWidget {
  const BugReportExpander({
    required this.identifier,
    required this.label,
    required this.isExpanded,
    required this.onPressed,
    super.key,
  });

  final String identifier;
  final String label;
  final bool isExpanded;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    identifier: identifier,
    expanded: isExpanded,
    child: TextButton.icon(
      style: TextButton.styleFrom(
        minimumSize: context.ispectMinButtonSize,
        alignment: AlignmentDirectional.centerStart,
        foregroundColor: context.appTheme.textColor,
      ),
      onPressed: onPressed,
      icon: Icon(
        isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
      ),
      label: Text(label),
    ),
  );
}
