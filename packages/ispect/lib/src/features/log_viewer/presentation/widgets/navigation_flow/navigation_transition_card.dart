import 'package:intl/intl.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/observers/transition.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/log_card.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/navigation_flow/actions_sheet.dart';
import 'package:material_ui/material_ui.dart';

final _timestampFormat = DateFormat('dd.MM.yyyy HH:mm:ss');

class NavigationTransitionCard extends StatelessWidget {
  const NavigationTransitionCard({
    required this.items,
    required this.transition,
    required this.index,
    required this.totalItems,
    this.selectedTransitionId,
    this.log,
  });

  final List<RouteTransition> items;
  final ISpectLogData? log;
  final RouteTransition transition;
  final int index;
  final int totalItems;
  final String? selectedTransitionId;

  bool get _isSpecial => index == 0 || index == totalItems - 1;
  bool get _isSelected => selectedTransitionId == transition.id;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final isHighlighted = _isSpecial || _isSelected;

    return ISpectBorderedSurface(
      backgroundColor: context.ispectCardColor,
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isHighlighted) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: _buildSpecialIndicator(context)),
                if (log != null) _buildActionsButton(context, theme),
              ],
            ),
            const Gap(6),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  transition.transitionText,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: _isSpecial ? FontWeight.w600 : FontWeight.w500,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (log != null && !isHighlighted)
                _buildActionsButton(context, theme),
            ],
          ),
          const Gap(4),
          Text(
            _timestampFormat.format(transition.timestamp),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionsButton(BuildContext context, ThemeData theme) =>
      SquareIconButton(
        icon: Icons.more_horiz_rounded,
        color: theme.colorScheme.primary,
        tooltip: context.ispectL10n.moreOptions,
        onPressed: () {
          ISpectNavigationFlowActionsSheet(
            items: items,
            transition: transition,
            log: log,
          ).show(context);
        },
      );

  Widget _buildSpecialIndicator(BuildContext context) {
    final colorScheme = context.appTheme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: ISpectSquircle.decoration(
        color: context.ispectTheme.card?.resolve(context),
        radius: ISpectConstants.standardBorderRadius,
        side: BorderSide(
          color:
              context.ispectTheme.divider?.resolve(context) ??
              colorScheme.onSurface.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_headerIcon(), size: 14),
          const Gap(4),
          Flexible(
            child: Text(
              _headerText(context),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.appTheme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _headerIcon() {
    if (index == 0) return Icons.place_outlined;
    if (index == totalItems - 1) return Icons.flag_outlined;
    return Icons.swap_horiz_rounded;
  }

  String _headerText(BuildContext context) {
    if (index == 0) return context.ispectL10n.current;
    if (index == totalItems - 1) return context.ispectL10n.start;
    return context.ispectL10n.selectedTransition;
  }
}
