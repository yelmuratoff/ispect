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
      if (statusCode case final code?) _StatusCodeBadge(statusCode: code),
      if (grpcStatus case final status?)
        StatusBadge(text: status, color: color),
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
                      fontSize: 13,
                      height: 1.1,
                      letterSpacing: -0.1,
                    ),
                  ),
                  Text(
                    dateTime,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.appTheme.textColor.withValues(alpha: 0.7),
                      fontSize: 10.5,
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
                        color: context.appTheme.textColor.withValues(
                          alpha: 0.7,
                        ),
                        fontSize: 10.5,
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
        if (onToggleExpanded != null)
          Semantics(
            expanded: expanded,
            child: SquareIconButton(
              icon: expanded
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              color: context.ispectActionColor,
              tooltip: expanded
                  ? context.ispectL10n.collapseLogs
                  : context.ispectL10n.expandLogs,
              chipPadding: SquareIconButton.leadPadding,
              onPressed: onToggleExpanded,
            ),
          )
        else
          SquareIconButton(
            icon: Icons.open_in_full_rounded,
            color: context.ispectActionColor,
            tooltip: context.ispectL10n.open,
            chipPadding: SquareIconButton.leadPadding,
            onPressed: onExpandTap,
          ),
        SquareIconButton(
          icon: Icons.more_vert_rounded,
          color: context.ispectActionColor,
          tooltip: context.ispectL10n.actions,
          chipPadding: SquareIconButton.trailPadding,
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
          color: context.appTheme.textColor.withValues(alpha: 0.7),
          fontSize: 11,
          height: 1.25,
          fontWeight: FontWeight.w400,
        ),
      ),
    );
  }
}

class SquareIconButton extends StatelessWidget {
  const SquareIconButton({
    required this.icon,
    required this.color,
    required this.onPressed,
    this.tooltip,
    this.dense = false,
    this.chipPadding,
    super.key,
  });

  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;
  final String? tooltip;

  /// When `true`, hugs the icon width while keeping a full-height tap target,
  /// so action-row controls sit tight instead of spreading across fixed squares.
  final bool dense;

  /// Where the chip sits inside its full-size tap target; centered when null.
  ///
  /// [leadPadding] and [trailPadding] let two targets tile at the end of a
  /// row while their chips keep a tight gap and a narrow end margin.
  final EdgeInsetsDirectional? chipPadding;

  static const double _targetSlack =
      kMinInteractiveDimension - ISpectConstants.actionControlHeight;

  static const EdgeInsetsDirectional leadPadding = EdgeInsetsDirectional.only(
    start: _targetSlack,
  );

  static const EdgeInsetsDirectional trailPadding = EdgeInsetsDirectional.only(
    start: _targetSlack - ISpectConstants.standardGap,
    end: ISpectConstants.standardGap,
  );

  @override
  Widget build(BuildContext context) {
    const feedbackInset =
        (kMinInteractiveDimension - ISpectConstants.actionControlHeight) / 2;
    final horizontal =
        (chipPadding ??
                const EdgeInsetsDirectional.symmetric(
                  horizontal: feedbackInset,
                ))
            .resolve(Directionality.of(context));
    final chip = SizedBox.square(
      dimension: ISpectConstants.actionControlHeight,
      child: Ink(
        decoration: ISpectSquircle.decoration(
          color: color.withValues(alpha: 0.06),
          radius: ISpectConstants.mediumBorderRadius,
        ),
        child: Center(
          child: Icon(icon, size: 16, color: color.withValues(alpha: 0.75)),
        ),
      ),
    );

    Widget button = Semantics(
      button: true,
      label: tooltip ?? '',
      onTap: onPressed,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          excludeFromSemantics: true,
          customBorder: ISpectSquircle.insetBorder(
            radius: ISpectConstants.mediumBorderRadius,
            insets: dense
                ? const EdgeInsets.symmetric(vertical: feedbackInset)
                : horizontal.copyWith(
                    top: feedbackInset,
                    bottom: feedbackInset,
                  ),
          ),
          onTap: onPressed,
          child: dense
              ? ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: kMinInteractiveDimension,
                  ),
                  child: Center(widthFactor: 1, child: chip),
                )
              : SizedBox(
                  width: kMinInteractiveDimension,
                  height: kMinInteractiveDimension,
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

class _StatusCodeBadge extends StatelessWidget {
  const _StatusCodeBadge({required this.statusCode});

  final int statusCode;

  @override
  Widget build(BuildContext context) {
    final (color, _) = JsonColors.statusCodeColors(statusCode);
    return Semantics(
      container: true,
      label: context.ispectL10n.httpStatus(statusCode),
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ISpectSquircle.decoration(
          color: color.withValues(alpha: 0.12),
          radius: ISpectConstants.mediumBorderRadius,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Text(
            '$statusCode',
            style: TextStyle(
              color: JsonColors.statusTextColorFor(
                color,
                context.appTheme.brightness,
              ),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
