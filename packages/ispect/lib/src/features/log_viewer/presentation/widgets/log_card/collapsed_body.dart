part of 'log_card.dart';

class CollapsedBody extends StatelessWidget {
  const CollapsedBody({
    required this.icon,
    required this.color,
    required this.title,
    required this.dateTime,
    required this.onExpandTap,
    required this.onMenuTap,
    required this.message,
    required this.errorMessage,
    required this.expanded,
    this.onToggleExpanded,
    this.subtitle,
    this.statusCode,
    this.grpcStatus,
    this.slowDurationMs,
    this.repeatCount,
    super.key,
  });

  final IconData icon;
  final Color color;
  final String? title;
  final String dateTime;
  final VoidCallback? onExpandTap;
  final VoidCallback? onToggleExpanded;
  final VoidCallback? onMenuTap;

  final String? message;
  final String? errorMessage;
  final bool expanded;

  /// Subtitle shown below the title row when [expanded] is `true`.
  /// Use it to surface stable context (log id, level, source) that is not
  /// duplicated by the message body shown beneath the divider.
  final String? subtitle;

  final int? statusCode;
  final String? grpcStatus;
  final int? slowDurationMs;
  final int? repeatCount;

  @override
  Widget build(BuildContext context) {
    final badges = [
      if (repeatCount case final count?) RepeatCountBadge(count: count),
      if (statusCode case final code?) StatusCodeBadge(statusCode: code),
      if (grpcStatus case final status?)
        ISpectBadge(label: status, color: color),
      if (slowDurationMs case final duration?) SlowBadge(durationMs: duration),
    ];
    final stackBadges =
        (repeatCount != null && badges.length > 1) ||
        grpcStatus != null ||
        MediaQuery.textScalerOf(context).scale(12) > 18;
    return Row(
      children: [
        DecoratedLeadingIcon(icon: icon, color: color),
        const Gap(ISpectConstants.standardGap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  Text(
                    title ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w700,
                      fontSize: ISpectFontSize.title,
                      height: 1.1,
                      letterSpacing: -0.1,
                    ),
                  ),
                  Text(
                    dateTime,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.ispectMutedColor,
                      fontSize: ISpectFontSize.meta,
                      fontWeight: FontWeight.w500,
                      height: 1.1,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              if (expanded) ...[
                if (subtitle != null && subtitle!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.ispectMutedColor,
                        fontSize: ISpectFontSize.meta,
                        fontWeight: FontWeight.w500,
                        height: 1.1,
                        letterSpacing: 0.1,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ] else
                _CollapsedMessage(
                  color: color,
                  message: message,
                  errorMessage: errorMessage,
                ),
              if (stackBadges && badges.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(spacing: 4, runSpacing: 4, children: badges),
                ),
            ],
          ),
        ),
        if (!stackBadges)
          for (final badge in badges) ...[const Gap(4), badge],
        if (!stackBadges && badges.isNotEmpty) const Gap(4),
        if (onToggleExpanded != null)
          ExpandLogButton(isExpanded: expanded, onPressed: onToggleExpanded)
        else
          SquareIconButton(
            icon: Icons.open_in_full_rounded,
            color: context.ispectActionColor,
            tooltip: context.ispectL10n.open,
            chipPlacement: ChipPlacement.lead,
            onPressed: onExpandTap,
          ),
        SquareIconButton(
          icon: Icons.more_vert_rounded,
          color: context.ispectActionColor,
          tooltip: context.ispectL10n.actions,
          chipPlacement: ChipPlacement.trail,
          onPressed: onMenuTap,
        ),
      ],
    );
  }
}

class _CollapsedMessage extends StatelessWidget {
  const _CollapsedMessage({
    required this.color,
    required this.message,
    required this.errorMessage,
  });

  final Color color;
  final String? message;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final displayMessage = (message == 'FlutterErrorDetails')
        ? errorMessage
        : message;

    if (displayMessage == null || displayMessage.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Text(
        displayMessage,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: context.ispectMutedColor,
          fontSize: ISpectFontSize.meta,
          height: 1.25,
          fontWeight: FontWeight.w400,
        ),
      ),
    );
  }
}

/// Unfolds and folds the details of a card.
class ExpandLogButton extends StatelessWidget {
  const ExpandLogButton({
    required this.isExpanded,
    required this.onPressed,
    super.key,
  });

  final bool isExpanded;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SquareIconButton.expand(
    isExpanded: isExpanded,
    color: context.ispectActionColor,
    tooltip: isExpanded
        ? context.ispectL10n.collapseLogs
        : context.ispectL10n.expandLogs,
    chipPlacement: ChipPlacement.lead,
    onPressed: onPressed,
  );
}

/// Where the chip of a [SquareIconButton] sits inside its tap target.
///
/// [lead] and [trail] let two targets tile at the end of a row while their
/// chips keep a tight gap and a narrow end margin.
enum ChipPlacement { center, lead, trail }

class SquareIconButton extends StatelessWidget {
  const SquareIconButton({
    required this.icon,
    required this.color,
    required this.onPressed,
    this.tooltip,
    this.dense = false,
    this.chipPlacement = ChipPlacement.center,
    super.key,
  }) : isExpanded = null;

  /// A button whose arrow turns over when the content it unfolds shows.
  const SquareIconButton.expand({
    required bool this.isExpanded,
    required this.color,
    required this.onPressed,
    this.tooltip,
    this.dense = false,
    this.chipPlacement = ChipPlacement.center,
    super.key,
  }) : icon = null;

  final IconData? icon;
  final Color color;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool? isExpanded;

  /// When `true`, hugs the icon width while keeping a full-height tap target,
  /// so action-row controls sit tight instead of spreading across fixed squares.
  final bool dense;

  final ChipPlacement chipPlacement;

  @override
  Widget build(BuildContext context) {
    final target = context.ispectMinTargetSize;
    final slack = target - ISpectConstants.actionControlHeight;
    final feedbackInset = slack / 2;
    final trail = math.min(slack, ISpectConstants.standardGap);
    final gap = math.max<double>(
      0,
      ISpectConstants.standardGap - (slack - trail),
    );
    final end = switch (chipPlacement) {
      ChipPlacement.center => feedbackInset,
      ChipPlacement.lead => math.min(slack, gap),
      ChipPlacement.trail => trail,
    };
    final horizontal = EdgeInsetsDirectional.only(
      start: slack - end,
      end: end,
    ).resolve(Directionality.of(context));
    final iconColor = color.withValues(alpha: 0.75);
    final chip = SizedBox.square(
      dimension: ISpectConstants.actionControlHeight,
      child: Ink(
        decoration: ISpectSquircle.decoration(
          color: color.withValues(alpha: 0.06),
          radius: ISpectConstants.mediumBorderRadius,
        ),
        child: Center(
          child: switch (isExpanded) {
            final isExpanded? => ISpectExpandIcon(
              isExpanded: isExpanded,
              size: ISpectConstants.iconButtonIconSize,
              color: iconColor,
            ),
            null => Icon(
              icon,
              size: ISpectConstants.iconButtonIconSize,
              color: iconColor,
            ),
          },
        ),
      ),
    );

    Widget button = Semantics(
      button: true,
      expanded: isExpanded,
      label: tooltip ?? '',
      onTap: onPressed,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          excludeFromSemantics: true,
          customBorder: ISpectSquircle.insetBorder(
            radius: ISpectConstants.mediumBorderRadius,
            insets: dense
                ? EdgeInsets.symmetric(vertical: feedbackInset)
                : horizontal.copyWith(
                    top: feedbackInset,
                    bottom: feedbackInset,
                  ),
          ),
          onTap: onPressed,
          child: dense
              ? ConstrainedBox(
                  constraints: BoxConstraints(minHeight: target),
                  child: Center(widthFactor: 1, child: chip),
                )
              : SizedBox(
                  width: target,
                  height: target,
                  child: Padding(
                    padding: horizontal.copyWith(
                      top: feedbackInset,
                      bottom: feedbackInset,
                    ),
                    child: chip,
                  ),
                ),
        ),
      ),
    );

    if (tooltip case final tooltip?) {
      button = Tooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: button,
      );
    }

    return button;
  }
}

class DecoratedLeadingIcon extends StatelessWidget {
  const DecoratedLeadingIcon({
    required this.icon,
    required this.color,
    super.key,
  });

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ISpectSquircle.decoration(
      color: color.withValues(alpha: 0.12),
      radius: ISpectConstants.mediumBorderRadius,
    ),
    child: Padding(
      padding: const EdgeInsets.all(5),
      child: Icon(icon, color: color, size: 14),
    ),
  );
}
