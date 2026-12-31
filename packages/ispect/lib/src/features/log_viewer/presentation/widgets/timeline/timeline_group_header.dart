import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/viewer_row.dart';
import 'package:material_ui/material_ui.dart';

/// The space after a row, which the parked ISpect panel covers in part.
const timelineEndPadding = 32.0;

/// Heads the rows of a [TimelineGroup] and folds them on tap.
///
/// A screen says when it opened and how soon its data came, any other group
/// when it began, how many entries it holds and how long they took. A folded
/// group says how many entries and errors it hides.
class TimelineGroupHeader extends StatelessWidget {
  const TimelineGroupHeader({
    required this.group,
    required this.onToggle,
    required this.onOpenLog,
    this.isSelected = false,
    this.isMatch = false,
    this.isFocusedMatch = false,
    super.key,
  });

  final TimelineGroup group;
  final VoidCallback onToggle;

  /// Opens the log entry of the screen.
  final ValueChanged<ISpectLogData> onOpenLog;
  final bool isSelected;
  final bool isMatch;
  final bool isFocusedMatch;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final group = this.group;
    final time = formatClockTime(group.start);
    final events = l10n.timelineEventCount(group.eventCount);
    final errorCount = group.hiddenErrorCount;
    final errors = errorCount == 0 ? null : l10n.errorCount(errorCount);
    final content = switch (group) {
      TimelineScreen(:final visit, :final dataAfter) => _GroupTitle(
        icon: visit.isReturn ? Icons.arrow_back_rounded : Icons.route_rounded,
        iconColor: context.ispectPrimaryColor,
        title: visit.name ?? l10n.stepsUnnamedScreen,
        titleDirection: visit.name == null ? null : TextDirection.ltr,
        details: [
          time,
          if (group.isCollapsed)
            events
          else if (dataAfter != null)
            l10n.timelineDataAfter(l10n.durationLabel(dataAfter)),
        ],
        errors: errors,
        isCollapsed: group.isCollapsed,
      ),
      TimelineBurst(:final duration) => _GroupTitle(
        icon: Icons.schedule_rounded,
        iconColor: context.ispectMutedColor,
        title: time,
        details: [
          events,
          if (duration > Duration.zero) l10n.durationLabel(duration),
        ],
        errors: errors,
        isCollapsed: group.isCollapsed,
      ),
    };

    return Padding(
      padding: const EdgeInsets.only(top: ISpectConstants.rowVerticalPadding),
      child: Material(
        color: rowHighlight(
          context,
          isSelected: isSelected,
          isMatch: isMatch,
          isFocusedMatch: isFocusedMatch,
          base: group is TimelineScreen
              ? context.ispectCardColor
              : Colors.transparent,
        ),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                identifier: 'ispect-timeline-group',
                container: true,
                header: true,
                button: true,
                selected: isSelected,
                expanded: !group.isCollapsed,
                label: content.label,
                excludeSemantics: true,
                onTap: onToggle,
                child: InkWell(
                  onTap: onToggle,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: context.ispectMinTargetSize,
                    ),
                    child: Padding(
                      padding: EdgeInsetsDirectional.fromSTEB(
                        ISpectConstants.rowHorizontalPadding,
                        ISpectConstants.rowVerticalPadding,
                        group is TimelineScreen
                            ? ISpectConstants.standardGap
                            : timelineEndPadding,
                        ISpectConstants.rowVerticalPadding,
                      ),
                      child: content,
                    ),
                  ),
                ),
              ),
            ),
            if (group is TimelineScreen)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  end: timelineEndPadding,
                ),
                child: IconButton(
                  onPressed: () => onOpenLog(group.visit.log),
                  tooltip: l10n.inspectorDetails,
                  style: IconButton.styleFrom(
                    minimumSize: context.ispectMinButtonSize,
                    padding: EdgeInsets.zero,
                  ),
                  icon: const Icon(
                    Icons.info_outline_rounded,
                    size: ISpectConstants.rowIconSize,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle({
    required this.title,
    required this.details,
    required this.errors,
    required this.isCollapsed,
    required this.icon,
    required this.iconColor,
    this.titleDirection,
  });

  final String title;
  final TextDirection? titleDirection;
  final List<String> details;
  final String? errors;
  final IconData icon;
  final Color iconColor;
  final bool isCollapsed;

  String get label => [title, ...details, ?errors].join(', ');

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final metaStyle = context.ispectMetaStyle;
    final titleText = Text(
      title,
      textDirection: titleDirection,
      style: context.ispectGroupTitleStyle,
    );
    final chevron = Icon(
      isCollapsed ? Icons.expand_more_rounded : Icons.expand_less_rounded,
      size: ISpectConstants.rowIconSize,
      color: metaStyle.color,
    );
    final trailing = Text.rich(
      TextSpan(
        text: details.join(' · '),
        children: [
          if (errors case final errors?) ...[
            const TextSpan(text: ' · '),
            TextSpan(
              text: errors,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: JsonColors.statusTextColorFor(
                  JsonColors.statusError,
                  theme.brightness,
                ),
              ),
            ),
          ],
        ],
      ),
      style: metaStyle,
    );
    return Row(
      children: [
        Icon(icon, size: ISpectConstants.rowIconSize, color: iconColor),
        const Gap(ISpectConstants.rowGap),
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: ISpectConstants.rowGap,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: titleText),
                  const Gap(2),
                  chevron,
                ],
              ),
              trailing,
            ],
          ),
        ),
      ],
    );
  }
}
