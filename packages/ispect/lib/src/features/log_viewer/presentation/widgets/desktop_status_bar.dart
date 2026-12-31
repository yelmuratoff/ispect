import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:material_ui/material_ui.dart';

/// Status bar at the bottom of the desktop log view.
class DesktopStatusBar extends StatelessWidget {
  const DesktopStatusBar({
    required this.filteredCount,
    required this.totalCount,
    required this.isFiltered,
    required this.useRelativeTime,
    required this.onToggleTimestamp,
    this.selectedLog,
    this.isLiveTailActive = false,
    this.isLiveTailPaused = false,
    this.onToggleLiveTail,
    this.canJumpBetweenErrors = false,
    super.key,
  });

  final int filteredCount;
  final int totalCount;
  final bool isFiltered;
  final ISpectLogData? selectedLog;
  final bool isLiveTailActive;
  final bool isLiveTailPaused;
  final bool useRelativeTime;
  final VoidCallback onToggleTimestamp;
  final VoidCallback? onToggleLiveTail;
  final bool canJumpBetweenErrors;

  @override
  Widget build(BuildContext context) {
    final cardColor = context.ispectRowCardColor;
    final onSurface = context.appTheme.colorScheme.onSurface;
    final borderColor = onSurface.withValues(alpha: 0.1);
    final labelColor = context.ispectMutedColor;
    final brightness = context.appTheme.brightness;

    final l10n = context.ispectL10n;
    final countText = isFiltered
        ? l10n.filteredLogCount(filteredCount, totalCount)
        : l10n.logCount(totalCount);
    final selectedLogTitle = context.ispectTheme.getTypeTitle(
      context,
      key: selectedLog?.key,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: cardColor,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          6,
          16,
          6 + MediaQuery.paddingOf(context).bottom,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showAllHints = constraints.maxWidth >= 700;
            final showAnyHints = constraints.maxWidth >= 500;

            return Row(
              children: [
                // Live tail indicator (clickable to pause/resume)
                if (isLiveTailActive || isLiveTailPaused) ...[
                  _StatusBarButton(
                    identifier: 'ispect-live-tail',
                    tooltip: isLiveTailPaused
                        ? l10n.resumeLiveTail
                        : l10n.pauseLiveTail,
                    onTap: onToggleLiveTail,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isLiveTailPaused)
                          const Icon(
                            Icons.pause_circle_filled_rounded,
                            size: 12,
                            color: JsonColors.statusWarning,
                          )
                        else
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: JsonColors.statusSuccess,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: JsonColors.statusSuccess.withValues(
                                    alpha: 0.4,
                                  ),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                        const Gap(6),
                        Text(
                          isLiveTailPaused
                              ? l10n.liveTailPaused
                              : l10n.liveTailLive,
                          style: TextStyle(
                            fontSize: ISpectFontSize.meta,
                            fontWeight: FontWeight.w700,
                            color: JsonColors.statusTextColorFor(
                              isLiveTailPaused
                                  ? JsonColors.statusWarning
                                  : JsonColors.statusSuccess,
                              brightness,
                            ),
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Gap(10),
                ],
                Icon(Icons.list_alt_rounded, size: 14, color: labelColor),
                const Gap(6),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          countText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: ISpectFontSize.body,
                            color: labelColor,
                          ),
                        ),
                      ),
                      if (selectedLog != null) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: SizedBox(
                            height: 12,
                            child: VerticalDivider(
                              width: 1,
                              thickness: 1,
                              color: onSurface.withValues(alpha: 0.12),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            '${selectedLogTitle ?? ''} \u2014 '
                            '${selectedLog!.formattedTime}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: ISpectFontSize.body,
                              color: labelColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // Timestamp format toggle
                _StatusBarButton(
                  identifier: 'ispect-time-format',
                  tooltip: useRelativeTime
                      ? l10n.absoluteTime
                      : l10n.relativeTime,
                  onTap: onToggleTimestamp,
                  child: Icon(
                    useRelativeTime
                        ? Icons.access_time_rounded
                        : Icons.schedule_rounded,
                    size: 14,
                    color: useRelativeTime
                        ? context.ispectPrimaryColor
                        : labelColor,
                  ),
                ),
                // Keyboard hints - hidden when there's not enough space
                if (showAnyHints) ...[
                  const Gap(10),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth / 2,
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const NeverScrollableScrollPhysics(),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _KeyHint(
                            badge: '\u2191\u2193',
                            label: l10n.navigate.toLowerCase(),
                            labelColor: labelColor,
                          ),
                          const Gap(12),
                          _KeyHint(
                            badge: '\u23CE',
                            label: l10n.open.toLowerCase(),
                            labelColor: labelColor,
                          ),
                          if (showAllHints) ...[
                            if (canJumpBetweenErrors) ...[
                              const Gap(12),
                              _KeyHint(
                                badge: 'E',
                                label: l10n.nextError.toLowerCase(),
                                labelColor: labelColor,
                              ),
                            ],
                            const Gap(12),
                            _KeyHint(
                              badge:
                                  Theme.of(context).platform ==
                                      TargetPlatform.macOS
                                  ? '\u2318C'
                                  : 'Ctrl+C',
                              label: l10n.copy.toLowerCase(),
                              labelColor: labelColor,
                            ),
                            const Gap(12),
                            _KeyHint(
                              badge: '/',
                              label: l10n.search.toLowerCase(),
                              labelColor: labelColor,
                            ),
                            const Gap(12),
                            _KeyHint(
                              badge: 'Esc',
                              label: l10n.close.toLowerCase(),
                              labelColor: labelColor,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StatusBarButton extends StatelessWidget {
  const _StatusBarButton({
    required this.identifier,
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String identifier;
  final String tooltip;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    identifier: identifier,
    button: true,
    child: Tooltip(
      message: tooltip,
      child: InkWell(
        customBorder: ISpectSquircle.border(
          radius: ISpectConstants.smallBorderRadius,
        ),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 24, minWidth: 24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// A keyboard shortcut hint: [badge] + label.
class _KeyHint extends StatelessWidget {
  const _KeyHint({
    required this.badge,
    required this.label,
    required this.labelColor,
  });

  final String badge;
  final String label;
  final Color labelColor;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _KeyBadge(label: badge),
      const Gap(4),
      Text(
        label,
        style: TextStyle(fontSize: ISpectFontSize.meta, color: labelColor),
      ),
    ],
  );
}

class _KeyBadge extends StatelessWidget {
  const _KeyBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return DecoratedBox(
      decoration: ISpectSquircle.decoration(
        color: onSurface.withValues(alpha: 0.06),
        radius: ISpectConstants.smallBorderRadius,
        side: BorderSide(color: onSurface.withValues(alpha: 0.12)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        child: Text(
          label,
          style: TextStyle(
            fontSize: ISpectFontSize.meta,
            fontWeight: FontWeight.w600,
            color: context.ispectMutedColor,
            height: 1.3,
          ),
        ),
      ),
    );
  }
}
