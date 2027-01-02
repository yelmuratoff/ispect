import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:material_ui/material_ui.dart';

/// A button of [BugReportActions].
@immutable
final class BugReportAction {
  const BugReportAction({
    required this.identifier,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final String identifier;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
}

/// Secondary buttons of equal size that share the width, or stack when their
/// labels would not fit.
class BugReportActions extends StatelessWidget {
  const BugReportActions({required this.actions, super.key});

  static const double _gap = 8;
  static const double _minWidth = 100;
  static const double _minWidthBesideIcon = 170;

  final List<BugReportAction> actions;

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            (constraints.maxWidth - _gap * (actions.length - 1)) /
            actions.length;
        final isRow =
            actions.length == 1 || width >= textScaler.scale(_minWidth);
        final isIconAbove =
            isRow &&
            actions.length > 1 &&
            width < textScaler.scale(_minWidthBesideIcon);
        if (!isRow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, action) in actions.indexed) ...[
                if (index > 0) const Gap(_gap),
                _ActionButton(action: action),
              ],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, action) in actions.indexed) ...[
                if (index > 0) const Gap(_gap),
                Expanded(
                  child: _ActionButton(
                    action: action,
                    isIconAbove: isIconAbove,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.action, this.isIconAbove = false});

  static const double _iconSize = 20;

  final BugReportAction action;
  final bool isIconAbove;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(action.icon, size: _iconSize);
    final label = Text(
      action.label,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: ISpectFontSize.title,
        fontWeight: FontWeight.w500,
      ),
    );
    return Semantics(
      identifier: action.identifier,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, kMinInteractiveDimension),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          visualDensity: VisualDensity.standard,
          tapTargetSize: context.ispectTapTargetSize,
          backgroundColor: context.ispectCardColor,
          foregroundColor: context.appTheme.textColor,
          side: BorderSide(color: context.ispectSubtleBorderColor),
        ),
        onPressed: action.onPressed,
        child: isIconAbove
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [icon, const Gap(4), label],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  icon,
                  const Gap(8),
                  Flexible(child: label),
                ],
              ),
      ),
    );
  }
}
