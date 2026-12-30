import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:material_ui/material_ui.dart';

/// The space after a row, which the parked ISpect panel covers in part.
const timelineEndPadding = 32.0;

/// The screen that was open during the rows below it, when it opened and how
/// soon its data came.
class TimelineScreenHeader extends StatelessWidget {
  const TimelineScreenHeader({
    required this.screen,
    required this.onTap,
    this.isSelected = false,
    this.isMatch = false,
    this.isFocusedMatch = false,
    super.key,
  });

  final TimelineScreen screen;
  final VoidCallback onTap;
  final bool isSelected;
  final bool isMatch;
  final bool isFocusedMatch;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final visit = screen.visit;
    final name = visit.name ?? l10n.stepsUnnamedScreen;
    final offset = l10n.durationLabel(screen.offset, inSeconds: true);
    final dataAfter = switch (screen.dataAfter) {
      final time? => l10n.timelineDataAfter(l10n.durationLabel(time)),
      null => null,
    };
    return Semantics(
      identifier: 'ispect-timeline-screen',
      container: true,
      header: true,
      button: true,
      selected: isSelected,
      label: [name, offset, ?dataAfter].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: _GroupHeader(
        color: stepHighlight(
          context,
          isSelected: isSelected,
          isMatch: isMatch,
          isFocusedMatch: isFocusedMatch,
          base: context.ispectCardColor,
        ),
        onTap: onTap,
        icon: visit.isReturn ? Icons.arrow_back_rounded : Icons.route_rounded,
        title: name,
        titleDirection: visit.name == null ? null : TextDirection.ltr,
        meta: offset,
        trailing: dataAfter,
      ),
    );
  }
}

/// When the rows below it began, how many entries they hold and how long they
/// took.
class TimelineBurstHeader extends StatelessWidget {
  const TimelineBurstHeader({required this.burst, super.key});

  final TimelineBurst burst;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    return MergeSemantics(
      child: Semantics(
        header: true,
        child: _GroupHeader(
          color: context.ispectCardColor,
          title: l10n.durationLabel(burst.offset, inSeconds: true),
          trailing: [
            l10n.timelineEventCount(burst.eventCount),
            if (burst.duration > Duration.zero)
              l10n.durationLabel(burst.duration),
          ].join(' · '),
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.color,
    required this.title,
    required this.trailing,
    this.titleDirection,
    this.meta,
    this.icon,
    this.onTap,
  });

  final Color color;
  final String title;
  final TextDirection? titleDirection;
  final String? meta;
  final String? trailing;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final metaStyle = StepTile.metaStyleOf(context);
    final stacksTimes = StepTile.stacksTimes(context);
    final meta = this.meta;
    final trailing = this.trailing;
    final titleText = Text(
      title,
      textDirection: titleDirection,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: context.appTheme.textColor,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: color,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: onTap == null ? 32 : context.ispectMinTargetSize,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                16,
                6,
                timelineEndPadding,
                6,
              ),
              child: Row(
                children: [
                  if (icon case final icon?) ...[
                    Icon(icon, size: 18, color: context.ispectPrimaryColor),
                    const Gap(10),
                  ],
                  Expanded(
                    child: stacksTimes
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              titleText,
                              Text(
                                [?meta, ?trailing].join(' · '),
                                style: metaStyle,
                              ),
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(child: titleText),
                              if (meta != null) ...[
                                const Gap(8),
                                Text(meta, style: metaStyle),
                              ],
                            ],
                          ),
                  ),
                  if (trailing != null && !stacksTimes) ...[
                    const Gap(10),
                    Text(trailing, style: metaStyle),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
