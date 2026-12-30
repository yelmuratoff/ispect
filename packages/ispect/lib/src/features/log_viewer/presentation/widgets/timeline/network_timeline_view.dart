import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_badges.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_helpers.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/time_gap_divider.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/timeline_painters.dart';
import 'package:material_ui/material_ui.dart';

const _horizontalPadding = 16.0;
const _maxSpokenGaps = 20;
const _barColumnShare = 0.45;
const _columnSpace = 12.0;

/// The width of the column of bars, or null when a window [width] wide is too
/// narrow for it and the bars go below the text.
double? _barColumnOf(BuildContext context, double width) =>
    width >= MediaQuery.textScalerOf(context).scale(10) * 60
    ? (width - 2 * _horizontalPadding) * _barColumnShare
    : null;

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
    final hasWebSocket = timeline.webSocket.isNotEmpty;
    final hasDatabase = timeline.database.isNotEmpty;

    return ColoredBox(
      color: backgroundColor,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final barColumn = _barColumnOf(context, constraints.maxWidth);
          return Padding(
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
                _TrackLine(
                  label: timeline.requests.isEmpty
                      ? null
                      : [
                          l10n.requestCount(timeline.requests.length),
                          if (timeline.errorCount > 0)
                            l10n.errorCount(timeline.errorCount),
                        ].join(' · '),
                  barColumn: barColumn,
                  child: _Axis(timeline: timeline),
                ),
                if (hasWebSocket && showWebSocket)
                  _Lane(
                    key: const ValueKey('timeline-websocket-lane'),
                    label: l10n.timelineWebSocket,
                    marks: timeline.webSocket,
                    errors: timeline.webSocketErrors,
                    gaps: timeline.gaps,
                    barColumn: barColumn,
                  ),
                if (hasDatabase && showDatabase)
                  _Lane(
                    key: const ValueKey('timeline-database-lane'),
                    label: l10n.timelineDatabase,
                    marks: timeline.database,
                    errors: timeline.databaseErrors,
                    gaps: timeline.gaps,
                    barColumn: barColumn,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A label with a track beside it, or above it when there is no column of bars.
class _TrackLine extends StatelessWidget {
  const _TrackLine({
    required this.label,
    required this.barColumn,
    required this.child,
  });

  final String? label;
  final double? barColumn;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final label = this.label;
    final text = label == null
        ? null
        : Text(
            label,
            style: TextStyle(
              color: context.appTheme.textColor.withValues(alpha: 0.7),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          );
    return barColumn == null
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (text != null) ...[text, const Gap(2)],
              child,
            ],
          )
        : Row(
            children: [
              Expanded(child: text ?? const SizedBox.shrink()),
              const Gap(_columnSpace),
              SizedBox(width: barColumn, child: child),
            ],
          );
  }
}

class _Axis extends StatelessWidget {
  const _Axis({required this.timeline});

  final NetworkTimeline timeline;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final textColor = context.appTheme.textColor;
    final textScaler = MediaQuery.textScalerOf(context);
    final origin = timeline.origin;
    final end = timeline.end;
    String offsetOf(DateTime time) =>
        l10n.durationLabel(time.difference(origin ?? time), inSeconds: true);
    final startLabel = l10n.durationLabel(Duration.zero, inSeconds: true);
    final endLabel = end == null ? startLabel : offsetOf(end);
    final spokenGaps = timeline.gaps
        .take(_maxSpokenGaps)
        .map((gap) => TimeGapDivider.labelOf(gap.length, l10n))
        .join(', ');
    return Semantics(
      container: true,
      label: [
        '$startLabel – $endLabel',
        if (spokenGaps.isNotEmpty) l10n.timelineIdleGaps(spokenGaps),
      ].join('. '),
      child: CustomPaint(
        size: Size(double.infinity, textScaler.scale(10) + 8),
        painter: TimelineAxisPainter(
          gaps: timeline.gaps,
          startLabel: startLabel,
          resumeLabels: [
            for (final gap in timeline.gaps)
              offsetOf(gap.start.add(gap.length)),
          ],
          endLabel: endLabel,
          textStyle: DefaultTextStyle.of(context).style.copyWith(
            color: textColor.withValues(alpha: 0.7),
            fontSize: 10,
          ),
          textScaler: textScaler,
          lineColor: textColor.withValues(alpha: 0.3),
          gapColor: _gapColor(context),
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
    required this.barColumn,
    super.key,
  });

  final String label;
  final List<TimelineMark> marks;
  final int errors;
  final List<TimelineGap> gaps;
  final double? barColumn;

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
      child: _TrackLine(
        label: label,
        barColumn: barColumn,
        child: CustomPaint(
          size: Size(
            double.infinity,
            barColumn == null ? 10 : MediaQuery.textScalerOf(context).scale(16),
          ),
          painter: TimelineLanePainter(
            marks: marks,
            gaps: gaps,
            color: textColor.withValues(alpha: 0.6),
            errorColor: JsonColors.statusError,
            gapColor: _gapColor(context),
          ),
        ),
      ),
    );
  }
}

/// One request: its method, path, outcome and duration, and its bar beside or
/// below them.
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
    final duration = request.duration;
    final durationText = duration == null ? null : l10n.durationLabel(duration);
    final reported = request.statusCode?.toString() ?? request.grpcStatus;
    final statusText = switch (request.status) {
      TimelineStatus.pending => l10n.pending,
      TimelineStatus.error => reported ?? l10n.error,
      TimelineStatus.success => reported ?? l10n.timelineSuccess,
    };
    final action = request.networkRuleAction;
    final offset = l10n.durationLabel(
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

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (request.gapBefore case final gap?)
          TimeGapDivider(
            gap: gap,
            icon: Icons.more_horiz_rounded,
            label: l10n.timelineNoRequests(
              l10n.durationLabel(Duration(seconds: gap.inSeconds)),
            ),
          ),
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
              child: LayoutBuilder(
                builder: (context, constraints) => _RowContent(
                  request: request,
                  timeline: timeline,
                  statusText: statusText,
                  durationText: durationText,
                  barColumn: _barColumnOf(context, constraints.maxWidth),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RowContent extends StatelessWidget {
  const _RowContent({
    required this.request,
    required this.timeline,
    required this.statusText,
    required this.durationText,
    required this.barColumn,
  });

  final TimelineRequest request;
  final NetworkTimeline timeline;
  final String statusText;
  final String? durationText;
  final double? barColumn;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final textScaler = MediaQuery.textScalerOf(context);
    final barColumn = this.barColumn;
    final isTable = barColumn != null;
    final muted = theme.textColor.withValues(alpha: 0.7);
    final outcome = switch (request.status) {
      TimelineStatus.success => null,
      TimelineStatus.error => JsonColors.statusTextColorFor(
        JsonColors.statusError,
        theme.brightness,
      ),
      TimelineStatus.pending => JsonColors.statusTextColorFor(
        JsonColors.statusWarning,
        theme.brightness,
      ),
    };
    final isError = request.status == TimelineStatus.error;
    final path = timeline.sharedPath.isEmpty
        ? request.path
        : '…${request.path.substring(timeline.sharedPath.length)}';

    final methodCell = _Cell(
      request.method,
      minWidth: textScaler.scale(48),
      color:
          JsonColors.methodColorFor(request.method, theme.brightness) ??
          theme.textColor,
      weight: FontWeight.w700,
    );
    final statusCell = _Cell(
      statusText,
      minWidth: isTable ? textScaler.scale(28) : 0,
      maxWidth: textScaler.scale(110),
      color: outcome ?? muted,
      weight: FontWeight.w600,
    );
    final durationCell = _Cell(
      durationText ?? '',
      minWidth: isTable ? textScaler.scale(48) : 0,
      color: muted,
      align: TextAlign.end,
    );
    final pathText = Text(
      path,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textDirection: TextDirection.ltr,
      textAlign: Directionality.of(context) == TextDirection.rtl
          ? TextAlign.right
          : TextAlign.left,
      style: TextStyle(
        fontSize: 12.5,
        color: isError ? outcome : theme.textColor,
      ),
    );
    final bar = CustomPaint(
      painter: TimelineBarPainter(
        request: request,
        gaps: timeline.gaps,
        color: transactionColor(request.transaction),
        gapColor: _gapColor(context),
        breakColor: theme.textColor,
        barHeight: isTable ? 10 : 5,
      ),
    );
    final action = request.networkRuleAction;
    final rule = action == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: NetworkRuleBadge(action: action),
            ),
          );
    final minHeight = context.ispectMinTargetSize;

    if (isTable) {
      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [
            PositionedDirectional(
              top: 0,
              bottom: 0,
              end: _horizontalPadding,
              width: barColumn,
              child: bar,
            ),
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                _horizontalPadding,
                4,
                _horizontalPadding + barColumn + _columnSpace,
                4,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      methodCell,
                      const Gap(4),
                      statusCell,
                      const Gap(10),
                      Expanded(child: pathText),
                      const Gap(8),
                      durationCell,
                    ],
                  ),
                  ?rule,
                ],
              ),
            ),
          ],
        ),
      );
    }

    final hasLargeText = textScaler.scale(10) > 13;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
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
                methodCell,
                const Gap(4),
                Expanded(
                  child: hasLargeText
                      ? Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: statusCell,
                        )
                      : pathText,
                ),
                if (!hasLargeText) ...[const Gap(8), statusCell],
                if (durationText != null) ...[const Gap(8), durationCell],
              ],
            ),
            if (hasLargeText) pathText,
            ?rule,
            const Gap(4),
            SizedBox(height: 8, child: bar),
          ],
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell(
    this.text, {
    required this.color,
    this.minWidth = 0,
    this.maxWidth = double.infinity,
    this.weight,
    this.align,
  });

  final String text;
  final Color color;
  final double minWidth;
  final double maxWidth;
  final FontWeight? weight;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minWidth: minWidth, maxWidth: maxWidth),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: TextStyle(
        fontSize: 11,
        fontWeight: weight,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}
