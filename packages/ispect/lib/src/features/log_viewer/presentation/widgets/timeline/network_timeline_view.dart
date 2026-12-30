import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_badges.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_helpers.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/time_gap_divider.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/timeline_painters.dart';
import 'package:material_ui/material_ui.dart';

const _horizontalPadding = 16.0;
const _maxSpokenGaps = 20;

Color _gapColor(BuildContext context) =>
    context.appTheme.textColor.withValues(alpha: 0.08);

/// The time axis, and a lane with its toggle for WebSocket and Database
/// entries when there are any.
class NetworkTimelineHeader extends StatelessWidget {
  const NetworkTimelineHeader({
    required this.timeline,
    required this.showWebSocket,
    required this.showDatabase,
    required this.onToggleWebSocket,
    required this.onToggleDatabase,
    required this.backgroundColor,
    super.key,
  });

  final NetworkTimeline timeline;
  final bool showWebSocket;
  final bool showDatabase;
  final VoidCallback onToggleWebSocket;
  final VoidCallback onToggleDatabase;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final textColor = context.appTheme.textColor;
    final textScaler = MediaQuery.textScalerOf(context);
    final gapLabels = [
      for (final gap in timeline.gaps) TimeGapDivider.labelOf(gap.length, l10n),
    ];
    final origin = timeline.origin;
    final end = timeline.end;
    final endLabel = origin == null || end == null
        ? '0ms'
        : formatTransactionDuration(end.difference(origin));
    final spokenGaps = gapLabels.take(_maxSpokenGaps).join(', ');
    final hasWebSocket = timeline.webSocket.isNotEmpty;
    final hasDatabase = timeline.database.isNotEmpty;
    final axisLabel = [
      '0ms – $endLabel',
      if (gapLabels.isNotEmpty) l10n.timelineIdleGaps(spokenGaps),
    ].join('. ');

    return ColoredBox(
      color: backgroundColor,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          _horizontalPadding,
          0,
          _horizontalPadding,
          4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasWebSocket || hasDatabase) ...[
              Wrap(
                spacing: 8,
                children: [
                  if (hasWebSocket)
                    _LaneToggle(
                      key: const ValueKey('timeline-websocket-toggle'),
                      label: l10n.timelineWebSocket,
                      count: timeline.webSocket.length,
                      selected: showWebSocket,
                      onPressed: onToggleWebSocket,
                    ),
                  if (hasDatabase)
                    _LaneToggle(
                      key: const ValueKey('timeline-database-toggle'),
                      label: l10n.timelineDatabase,
                      count: timeline.database.length,
                      selected: showDatabase,
                      onPressed: onToggleDatabase,
                    ),
                ],
              ),
              const Gap(4),
            ],
            Semantics(
              container: true,
              label: axisLabel,
              child: CustomPaint(
                size: Size(double.infinity, textScaler.scale(10) + 8),
                painter: TimelineAxisPainter(
                  gaps: timeline.gaps,
                  gapLabels: gapLabels,
                  endLabel: endLabel,
                  textStyle: TextStyle(
                    color: textColor.withValues(alpha: 0.7),
                    fontSize: 10,
                  ),
                  textScaler: textScaler,
                  lineColor: textColor.withValues(alpha: 0.3),
                  gapColor: _gapColor(context),
                ),
              ),
            ),
            if (hasWebSocket && showWebSocket)
              _Lane(
                key: const ValueKey('timeline-websocket-lane'),
                label: l10n.timelineWebSocket,
                marks: timeline.webSocket,
                errors: timeline.webSocketErrors,
                gaps: timeline.gaps,
              ),
            if (hasDatabase && showDatabase)
              _Lane(
                key: const ValueKey('timeline-database-lane'),
                label: l10n.timelineDatabase,
                marks: timeline.database,
                errors: timeline.databaseErrors,
                gaps: timeline.gaps,
              ),
          ],
        ),
      ),
    );
  }
}

class _LaneToggle extends StatelessWidget {
  const _LaneToggle({
    required this.label,
    required this.count,
    required this.selected,
    required this.onPressed,
    super.key,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final foreground = context.appTheme.colorScheme.onSurfaceVariant;
    return FilterChip(
      label: Text(
        '$label · $count',
        semanticsLabel: context.ispectL10n.timelineLaneEvents(label, count),
      ),
      labelStyle: TextStyle(fontSize: 12, color: foreground),
      checkmarkColor: foreground,
      selectedColor: context.ispectCardColor,
      side: BorderSide(color: context.ispectSubtleBorderColor),
      selected: selected,
      onSelected: (_) => onPressed(),
      materialTapTargetSize: context.ispectTapTargetSize,
      visualDensity: VisualDensity.standard,
    );
  }
}

class _Lane extends StatelessWidget {
  const _Lane({
    required this.label,
    required this.marks,
    required this.errors,
    required this.gaps,
    super.key,
  });

  final String label;
  final List<TimelineMark> marks;
  final int errors;
  final List<TimelineGap> gaps;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final textColor = context.appTheme.textColor;
    return Semantics(
      container: true,
      label: [
        l10n.timelineLaneEvents(label, marks.length),
        if (errors > 0) l10n.errorCount(errors),
      ].join(', '),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              color: textColor.withValues(alpha: 0.7),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          CustomPaint(
            size: const Size(double.infinity, 10),
            painter: TimelineLanePainter(
              marks: marks,
              gaps: gaps,
              color: textColor.withValues(alpha: 0.6),
              errorColor: JsonColors.statusError,
              gapColor: _gapColor(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// One request: its method and path, its outcome and its bar.
class NetworkTimelineRow extends StatelessWidget {
  const NetworkTimelineRow({
    required this.request,
    required this.timeline,
    required this.onTap,
    this.isSelected = false,
    this.isMatch = false,
    this.isFocusedMatch = false,
    super.key,
  });

  final TimelineRequest request;
  final NetworkTimeline timeline;
  final VoidCallback onTap;
  final bool isSelected;
  final bool isMatch;
  final bool isFocusedMatch;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final textColor = context.appTheme.textColor;
    final color = transactionColor(request.transaction);
    final statusCode = request.statusCode;
    final duration = request.duration;
    final durationText = duration == null
        ? null
        : formatTransactionDuration(duration);
    final reported = statusCode?.toString() ?? request.grpcStatus;
    final statusText = switch (request.status) {
      TimelineStatus.pending => l10n.pending,
      TimelineStatus.error => reported ?? l10n.error,
      TimelineStatus.success => reported ?? l10n.timelineSuccess,
    };
    final action = request.networkRuleAction;
    final offset = formatTransactionDuration(
      request.start.difference(timeline.origin ?? request.start),
    );
    final label = [
      l10n.timelineRowSemantics(
        request.method,
        request.path,
        statusText,
        offset,
        durationText ?? l10n.pending,
      ),
      if (action != null)
        switch (action) {
          'respond' => l10n.mockedByIspect,
          'fail' => l10n.failedByIspect,
          _ => l10n.delayedByIspect,
        },
    ].join(', ');
    final primary = context.appTheme.colorScheme.primary;
    final highlight = isFocusedMatch
        ? primary.withValues(alpha: 0.2)
        : isSelected
        ? primary.withValues(alpha: 0.12)
        : isMatch
        ? primary.withValues(alpha: 0.06)
        : Colors.transparent;

    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: _horizontalPadding,
        vertical: 6,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              MethodBadge(method: request.method, color: color),
              const Gap(6),
              Expanded(
                child: Text(
                  request.path,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const Gap(4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (request.status == TimelineStatus.pending)
                PendingBadge(label: statusText)
              else if (statusCode != null)
                DesktopStatusBadge(statusCode: statusCode)
              else
                StatusBadge(text: statusText, color: color),
              if (durationText != null) DurationBadge(text: durationText),
              if (action != null) NetworkRuleBadge(action: action),
            ],
          ),
          const Gap(4),
          SizedBox(
            height: 14,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final trackWidth = constraints.maxWidth - timelineIconSlot;
                final bounds = timelineBarBounds(
                  request.from,
                  request.to,
                  trackWidth,
                );
                return Stack(
                  textDirection: TextDirection.ltr,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: TimelineBarPainter(
                          request: request,
                          gaps: timeline.gaps,
                          color: color,
                          gapColor: _gapColor(context),
                          breakColor: textColor,
                        ),
                      ),
                    ),
                    if (request.status == TimelineStatus.error)
                      Positioned(
                        left: bounds.left + bounds.width + 2,
                        top: 0,
                        child: Icon(
                          Icons.error_outline_rounded,
                          size: 14,
                          color: color,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (request.gapBefore case final gap?) TimeGapDivider(gap: gap),
        Semantics(
          container: true,
          button: true,
          selected: isSelected,
          label: label,
          excludeSemantics: true,
          onTap: onTap,
          child: Material(
            color: highlight,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: context.ispectMinTargetSize,
                ),
                child: content,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
