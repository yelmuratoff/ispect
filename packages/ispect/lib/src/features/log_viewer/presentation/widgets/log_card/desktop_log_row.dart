import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/utils/default_curl_redactor.dart';
import 'package:ispect/src/common/utils/severity_bar.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/repeat_count_badge.dart';
import 'package:ispect/src/common/widgets/slow_badge.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/logs_screen_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/navigation_flow.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/column_widths.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/log_context_menu.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_badges.dart';
import 'package:material_ui/material_ui.dart';

/// A compact, single-line log row optimized for desktop/web layouts.
///
/// Displays log entries in a table-like format with columns:
/// [accent bar] [icon] [type] [timestamp] [message] [actions]
///
/// Desktop UX features:
/// - Zebra striping for readability
/// - Hover highlight
/// - Tooltip on truncated message
/// - Right-click context menu
class DesktopLogRow extends StatefulWidget {
  const DesktopLogRow({
    required this.icon,
    required this.color,
    required this.data,
    required this.isSelected,
    required this.onTap,
    this.index = 0,
    this.observer,
    this.onShareTap,
    this.onOpenDetail,
    this.onTypeFilterTap,
    this.useRelativeTime = false,
    this.typeColumnWidth = 100,
    this.timeColumnWidth = 140,
    this.searchMatchState = SearchMatchState.none,
    this.repeats,
    this.onShowRepeats,
    super.key,
  });

  final ISpectLogData data;
  final IconData icon;
  final Color color;
  final int index;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onOpenDetail;
  final VoidCallback? onShareTap;
  final LogTypeFilterCallback? onTypeFilterTap;
  final ISpectNavigatorObserver? observer;
  final bool useRelativeTime;
  final double typeColumnWidth;
  final double timeColumnWidth;
  final SearchMatchState searchMatchState;
  final RepeatedLogs? repeats;
  final VoidCallback? onShowRepeats;

  @override
  State<DesktopLogRow> createState() => _DesktopLogRowState();
}

class _DesktopLogRowState extends State<DesktopLogRow> {
  bool _isHovered = false;
  OverlayEntry? _tooltipOverlay;
  Timer? _tooltipTimer;
  Offset _mousePosition = Offset.zero;

  static const _tooltipDelay = Duration(milliseconds: 400);

  String get _message {
    final msg = widget.data.isHttpLog
        ? widget.data.httpLogText
        : widget.data.textMessage;
    return msg ?? '';
  }

  String get _displayTime => context.formatLogTime(
    widget.data.time,
    relative: widget.useRelativeTime,
    absolute: widget.data.formattedTime,
  );

  void _scheduleTooltip(String text) {
    _cancelTooltip();
    if (text.isEmpty) return;

    _tooltipTimer = Timer(_tooltipDelay, () {
      if (!mounted) return;
      _showOverlayTooltip(text);
    });
  }

  void _showOverlayTooltip(String text) {
    _removeTooltip();

    // Capture position at the moment of showing
    final position = _mousePosition;
    final overlay = Overlay.of(context);
    _tooltipOverlay = OverlayEntry(
      builder: (context) {
        final screenSize = MediaQuery.sizeOf(context);
        const tooltipMaxWidth = 400.0;

        // Position near cursor
        var left = position.dx + 12;
        var top = position.dy - 32;

        // Keep tooltip within screen bounds
        if (left + tooltipMaxWidth > screenSize.width - 8) {
          left = position.dx - tooltipMaxWidth - 12;
        }
        if (top < 8) {
          top = position.dy + 20;
        }

        return Positioned(
          left: left,
          top: top,
          child: IgnorePointer(
            child: Material(
              elevation: 4,
              shadowColor: Colors.black26,
              shape: ISpectSquircle.border(
                radius: ISpectConstants.standardBorderRadius,
              ),
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Container(
                constraints: const BoxConstraints(maxWidth: tooltipMaxWidth),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Text(
                  text,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: ISpectFontSize.body,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    overlay.insert(_tooltipOverlay!);
  }

  void _cancelTooltip() {
    _tooltipTimer?.cancel();
    _tooltipTimer = null;
    _removeTooltip();
  }

  void _removeTooltip() {
    _tooltipOverlay?.remove();
    _tooltipOverlay?.dispose();
    _tooltipOverlay = null;
  }

  /// Single tap opens the detail panel immediately.
  void _handleTap() {
    widget.onOpenDetail?.call();
  }

  @override
  void dispose() {
    _tooltipTimer?.cancel();
    _removeTooltip();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cardColor = context.ispectRowCardColor;
    final onSurface = context.appTheme.colorScheme.onSurface;
    final borderColor = context.ispectFaintBorderColor;

    // Zebra striping
    final isOdd = widget.index.isOdd;
    final zebraColor = isOdd ? onSurface.withValues(alpha: 0.015) : cardColor;

    final primaryColor = context.ispectPrimaryColor;
    final isFocused = widget.searchMatchState == SearchMatchState.focused;
    final isMatch = widget.searchMatchState == SearchMatchState.match;

    final Color bgColor;
    if (isFocused) {
      bgColor = primaryColor.withValues(alpha: 0.16);
    } else if (isMatch) {
      bgColor = primaryColor.withValues(alpha: 0.08);
    } else if (widget.isSelected) {
      bgColor = widget.color.withValues(alpha: 0.16);
    } else if (_isHovered) {
      bgColor = onSurface.withValues(alpha: 0.08);
    } else {
      bgColor = zebraColor;
    }

    final typeKey = widget.data.key;
    final repeatCount = widget.repeats?.count;
    final semanticLabel = [
      if (typeKey == null || typeKey.isEmpty)
        _message
      else
        '$typeKey: $_message',
      if (repeatCount != null)
        context.ispectL10n.identicalLogCount(repeatCount),
    ].join(', ');
    final semanticTap = widget.onOpenDetail != null ? _handleTap : widget.onTap;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onHover: (event) => _mousePosition = event.position,
      onExit: (_) {
        setState(() => _isHovered = false);
        _cancelTooltip();
      },
      child: Semantics(
        button: true,
        selected: widget.isSelected,
        label: semanticLabel,
        onTap: semanticTap,
        child: GestureDetector(
          excludeFromSemantics: true,
          onTap: semanticTap,
          onSecondaryTapUp: (details) =>
              _showContextMenu(context, details.globalPosition),
          onLongPress: () => _showContextMenu(context, _mousePosition),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: bgColor,
              border: Border(
                bottom: BorderSide(color: borderColor),
                left: BorderSide(
                  color: isFocused
                      ? primaryColor
                      : isMatch
                      ? primaryColor.withValues(alpha: 0.6)
                      : widget.isSelected
                      ? widget.color
                      : widget.color.withValues(
                          alpha: severityBar(widget.data).alpha,
                        ),
                  width: isFocused || widget.isSelected
                      ? severityBar(widget.data).width + 1
                      : severityBar(widget.data).width,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final grpcStatus = grpcStatusOf(widget.data);
                  final statusWidth = grpcStatus != null ? kGrpcStatusWidth : 0;
                  final isCompact =
                      constraints.maxWidth - statusWidth <
                      kDesktopLogCompactBreakpoint;
                  final scaled = scaleColumnWidths(
                    available: constraints.maxWidth,
                    typeWidth: isCompact
                        ? kCompactTypeColumnWidth
                        : widget.typeColumnWidth,
                    timeWidth: isCompact ? 0 : widget.timeColumnWidth,
                  );
                  return Row(
                    children: [
                      Icon(widget.icon, size: 16, color: widget.color),
                      const Gap(8),
                      // Type column
                      SizedBox(
                        width: scaled.typeWidth,
                        child: MouseRegion(
                          cursor: widget.onTypeFilterTap != null
                              ? SystemMouseCursors.click
                              : SystemMouseCursors.basic,
                          onEnter: (_) {
                            final desc = ISpect.read(context).theme
                                .getTypeDescription(
                                  context,
                                  key: widget.data.key,
                                );
                            if (desc != null) _scheduleTooltip(desc);
                          },
                          onExit: (_) => _cancelTooltip(),
                          child: _TypeFilterTarget(
                            typeKey: widget.data.key,
                            color: widget.color,
                            onTypeFilterTap: widget.onTypeFilterTap,
                          ),
                        ),
                      ),
                      const Gap(8),
                      if (!isCompact) ...[
                        SizedBox(
                          width: scaled.timeWidth,
                          child: Text(
                            _displayTime,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.ispectMutedColor,
                              fontSize: ISpectFontSize.meta,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                        const Gap(12),
                      ],
                      if (repeatCount != null) ...[
                        RepeatCountBadge(count: repeatCount),
                        const Gap(8),
                      ],
                      if (widget.data.httpStatusCode
                          case final int statusCode) ...[
                        StatusCodeBadge(statusCode: statusCode),
                        const Gap(8),
                      ],
                      if ((widget.data.traceSlow ?? false) &&
                          widget.data.traceDurationMs != null) ...[
                        SlowBadge(durationMs: widget.data.traceDurationMs!),
                        const Gap(8),
                      ],
                      Expanded(
                        child: GrpcStatusRowSlot(
                          status: grpcStatus,
                          color: widget.color,
                          child: NetworkRuleRowSlot(
                            action: networkRuleActionOf(widget.data),
                            child: MouseRegion(
                              onEnter: _message.isNotEmpty
                                  ? (_) => _scheduleTooltip(_message)
                                  : null,
                              onExit: (_) => _cancelTooltip(),
                              child: Text(
                                _message,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.ispectMutedColor,
                                  fontSize: ISpectFontSize.body,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Actions (visible on hover or selected)
                      if (_isHovered || widget.isSelected) ...[
                        const Gap(8),
                        _DesktopRowActions(
                          color: widget.color,
                          data: widget.data,
                          observer: widget.observer,
                          onShareTap: widget.onShareTap,
                          onOpenDetail: widget.onOpenDetail ?? widget.onTap,
                          repeatCount: repeatCount,
                          onShowRepeats: widget.onShowRepeats,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showContextMenu(BuildContext context, Offset position) =>
      showLogContextMenu(
        context: context,
        position: position,
        data: widget.data,
        onShareTap: widget.onShareTap,
        onOpenDetail: widget.onOpenDetail ?? widget.onTap,
        onTypeFilterTap: widget.onTypeFilterTap,
        repeatCount: widget.repeats?.count,
        onShowRepeats: widget.onShowRepeats,
      );
}

class _DesktopRowActions extends StatelessWidget {
  const _DesktopRowActions({
    required this.color,
    required this.data,
    required this.observer,
    required this.onShareTap,
    required this.onOpenDetail,
    required this.repeatCount,
    required this.onShowRepeats,
  });

  final Color color;
  final ISpectLogData data;
  final ISpectNavigatorObserver? observer;
  final VoidCallback? onShareTap;
  final VoidCallback onOpenDetail;
  final int? repeatCount;
  final VoidCallback? onShowRepeats;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (repeatCount case final count?)
        _DesktopActionIcon(
          icon: Icons.repeat_rounded,
          color: color,
          tooltip: context.ispectL10n.showAllRepeats(count),
          onPressed: onShowRepeats,
        ),
      if (data.isRouteLog && observer != null)
        _DesktopActionIcon(
          icon: Icons.compare_arrows_rounded,
          color: color,
          tooltip: context.ispectL10n.navigationFlow,
          onPressed: () => ISpectNavigationFlowScreen(
            observer: observer!,
            log: data,
          ).push(context),
        ),
      _DesktopActionIcon(
        icon: Icons.share_rounded,
        color: color,
        tooltip: context.ispectL10n.share,
        onPressed: onShareTap,
      ),
      if (data.curlCommandWith(redactor: defaultCurlRedactor) case final curl?)
        _DesktopActionIcon(
          icon: Icons.terminal_rounded,
          color: color,
          tooltip: context.ispectL10n.copyAsCurl,
          onPressed: () => copyClipboard(context, value: curl),
        ),
      _DesktopActionIcon(
        icon: Icons.open_in_full_rounded,
        color: color,
        tooltip: context.ispectL10n.open,
        onPressed: onOpenDetail,
      ),
    ],
  );
}

class _DesktopActionIcon extends StatelessWidget {
  const _DesktopActionIcon({
    required this.icon,
    required this.color,
    required this.onPressed,
    this.tooltip,
  });

  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip ?? '',
    onTap: onPressed,
    child: Tooltip(
      message: tooltip ?? '',
      excludeFromSemantics: true,
      child: InkWell(
        excludeFromSemantics: true,
        customBorder: ISpectSquircle.border(
          radius: ISpectConstants.smallBorderRadius,
        ),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(4.5),
          child: Icon(icon, size: 15, color: color.withValues(alpha: 0.6)),
        ),
      ),
    ),
  );
}

class _TypeFilterTarget extends StatelessWidget {
  const _TypeFilterTarget({
    required this.typeKey,
    required this.color,
    required this.onTypeFilterTap,
  });

  final String? typeKey;
  final Color color;
  final LogTypeFilterCallback? onTypeFilterTap;

  @override
  Widget build(BuildContext context) {
    final isInteractive = onTypeFilterTap != null && typeKey != null;
    final onTap = isInteractive
        ? () => onTypeFilterTap!(typeKey!, LogTypeFilterAction.toggle)
        : null;
    final text = Text(
      typeKey ?? '',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: color,
        fontWeight: FontWeight.w600,
        fontSize: ISpectFontSize.body,
      ),
    );
    if (!isInteractive) {
      return text;
    }
    return Semantics(
      button: true,
      label: context.ispectL10n.filterByType(typeKey!),
      onTap: onTap,
      child: GestureDetector(
        excludeFromSemantics: true,
        onTap: onTap,
        child: text,
      ),
    );
  }
}
