import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_badges.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_helpers.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/timeline_bar_painter.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/timeline_group_header.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/viewer_row.dart';
import 'package:material_ui/material_ui.dart';

const _startPadding = 16.0;
const _barColumnShare = 0.45;
const _columnSpace = 12.0;
const _nestedIndent = 12.0;

/// The width of the column of bars, or null when a window [width] wide is too
/// narrow for it and the bars go below the text.
double? _barColumnOf(BuildContext context, double width) =>
    width >= MediaQuery.textScalerOf(context).scale(10) * 60
    ? (width - _startPadding - timelineEndPadding) * _barColumnShare
    : null;

/// One entry of the timeline, or several in a row, with its bar beside or
/// below the text.
class TimelineEntryRow extends StatelessWidget {
  const TimelineEntryRow({
    required this.entry,
    required this.timeline,
    required this.onTap,
    this.isSelected = false,
    this.isMatch = false,
    this.isFocusedMatch = false,
    super.key,
  });

  final TimelineEntry entry;
  final NetworkTimeline timeline;
  final VoidCallback onTap;
  final bool isSelected;
  final bool isMatch;
  final bool isFocusedMatch;

  @override
  Widget build(BuildContext context) {
    final entry = this.entry;
    final look = _EntryLook.of(context, entry, timeline);
    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      expanded: entry is TimelineRun ? entry.isExpanded : null,
      label: look.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: rowHighlight(
          context,
          isSelected: isSelected,
          isMatch: isMatch,
          isFocusedMatch: isFocusedMatch,
        ),
        child: InkWell(
          onTap: onTap,
          child: LayoutBuilder(
            builder: (context, constraints) => _RowContent(
              entry: entry,
              look: look,
              barColumn: _barColumnOf(context, constraints.maxWidth),
            ),
          ),
        ),
      ),
    );
  }
}

/// The words and colors of an entry.
final class _EntryLook {
  const _EntryLook({
    required this.type,
    required this.typeColor,
    required this.text,
    required this.label,
    required this.barColor,
    this.status,
    this.outcomeColor,
    this.isFailure = false,
    this.isPhrase = false,
    this.duration,
    this.isSlowest = false,
    this.isPending = false,
    this.ruleAction,
  });

  factory _EntryLook.of(
    BuildContext context,
    TimelineEntry entry,
    NetworkTimeline timeline,
  ) {
    final l10n = context.ispectL10n;
    final brightness = context.appTheme.brightness;
    final offset = l10n.durationLabel(
      entry.start.difference(timeline.origin ?? entry.start),
    );
    final duration = switch (entry.duration) {
      final duration? => l10n.durationLabel(duration),
      null => null,
    };
    final errorText = JsonColors.statusTextColorFor(
      JsonColors.statusError,
      brightness,
    );
    (String, Color) markOf(TimelineSource source) => switch (source) {
      TimelineSource.database => (
        'DB',
        JsonColors.databaseColorFor(brightness),
      ),
      TimelineSource.webSocket => (
        'WS',
        JsonColors.webSocketColorFor(brightness),
      ),
      TimelineSource.sse => ('SSE', JsonColors.sseColorFor(brightness)),
      TimelineSource.graphql => ('GQL', JsonColors.graphqlColorFor(brightness)),
      TimelineSource.appError => ('ERR', errorText),
    };
    switch (entry) {
      case final TimelineRequest request:
        return _EntryLook._ofRequest(
          context,
          request,
          timeline,
          offset: offset,
          duration: duration,
        );
      case TimelineEvent(:final source, :final connection, :final isError):
        final (type, color) = markOf(source);
        final text = connection == null
            ? entry.text
            : [
                l10n.timelineConnectionState(connection.state),
                if (connection.address.isNotEmpty) connection.address,
              ].join(' · ');
        final isAppError = source == TimelineSource.appError;
        return _EntryLook(
          type: type,
          typeColor: isError ? errorText : color,
          text: text,
          status: isError && !isAppError ? l10n.error : null,
          outcomeColor: isError ? errorText : null,
          isFailure: isError,
          isPhrase: connection != null,
          duration: duration,
          barColor: isError ? JsonColors.statusError : color,
          label: [
            if (!isAppError) type,
            if (isError) l10n.error,
            text,
            offset,
            ?duration,
          ].join(', '),
        );
      case TimelineRun(:final logs, :final source, errorText: final text?):
        final repeats = '×${logs.length}';
        return _EntryLook(
          type: markOf(source).$1,
          typeColor: errorText,
          text: text,
          status: repeats,
          outcomeColor: errorText,
          isFailure: true,
          barColor: JsonColors.statusError,
          label: [l10n.error, text, repeats, offset].join(', '),
        );
      case TimelineRun(:final logs, :final source):
        final (type, color) = markOf(source);
        final text = l10n.timelineMessageCount(logs.length);
        return _EntryLook(
          type: type,
          typeColor: color,
          text: text,
          isPhrase: true,
          duration: duration,
          barColor: color.withValues(alpha: 0.45),
          label: [type, text, offset, ?duration].join(', '),
        );
    }
  }

  factory _EntryLook._ofRequest(
    BuildContext context,
    TimelineRequest request,
    NetworkTimeline timeline, {
    required String offset,
    required String? duration,
  }) {
    final l10n = context.ispectL10n;
    final theme = context.appTheme;
    final reported = request.statusCode?.toString() ?? request.grpcStatus;
    final status = switch (request.status) {
      TimelineStatus.pending => l10n.pending,
      TimelineStatus.error => reported ?? l10n.error,
      TimelineStatus.success => reported ?? l10n.timelineSuccess,
    };
    final isFailure = request.status == TimelineStatus.error;
    final isPending = request.status == TimelineStatus.pending;
    final isSlowest = identical(request, timeline.slowest);
    final action = request.networkRuleAction;
    final shownPath = timeline.sharedPath.isEmpty
        ? request.path
        : '…${request.path.substring(timeline.sharedPath.length)}';
    final operation = request.operationName;
    return _EntryLook(
      type: request.method,
      typeColor:
          JsonColors.methodColorFor(request.method, theme.brightness) ??
          theme.textColor,
      text: [shownPath, ?operation].join(' · '),
      status: status,
      outcomeColor: isFailure || isPending
          ? JsonColors.statusTextColorFor(
              isFailure ? JsonColors.statusError : JsonColors.statusWarning,
              theme.brightness,
            )
          : null,
      isFailure: isFailure,
      duration: duration,
      isSlowest: isSlowest,
      isPending: isPending,
      ruleAction: action,
      barColor: isSlowest && !isFailure
          ? JsonColors.statusWarning
          : transactionColor(request.transaction),
      label: [
        l10n.timelineRowSemantics(
          request.method,
          request.path,
          status,
          offset,
          duration ?? l10n.pending,
        ),
        ?operation,
        if (isSlowest) l10n.timelineSlowest,
        if (action != null) _ruleLabelOf(l10n, action),
      ].join(', '),
    );
  }

  final String type;
  final Color typeColor;
  final String text;

  /// What a screen reader says for the row.
  final String label;
  final Color barColor;
  final String? status;

  /// The color of a failed or pending status.
  final Color? outcomeColor;
  final bool isFailure;

  /// Whether [text] is in the language of the interface.
  final bool isPhrase;
  final String? duration;
  final bool isSlowest;
  final bool isPending;
  final String? ruleAction;

  static String _ruleLabelOf(ISpectGeneratedLocalization l10n, String action) =>
      switch (action) {
        'respond' => l10n.mockedByIspect,
        'fail' => l10n.failedByIspect,
        _ => l10n.delayedByIspect,
      };
}

class _RowContent extends StatelessWidget {
  const _RowContent({
    required this.entry,
    required this.look,
    required this.barColumn,
  });

  final TimelineEntry entry;
  final _EntryLook look;
  final double? barColumn;

  @override
  Widget build(BuildContext context) {
    final barColumn = this.barColumn;
    final isTable = barColumn != null;
    final type = SizedBox(
      width: MediaQuery.textScalerOf(context).scale(48),
      child: _Cell(look.type, color: look.typeColor, weight: FontWeight.w700),
    );
    final bar = _Bar(bar: entry.bar, look: look, height: isTable ? 10 : 5);
    final indent = switch (entry) {
      TimelineEvent(isNested: true) => _nestedIndent,
      _ => 0.0,
    };
    final minHeight = BoxConstraints(minHeight: context.ispectMinTargetSize);

    if (isTable) {
      return ConstrainedBox(
        constraints: minHeight,
        child: Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [
            PositionedDirectional(
              top: 0,
              bottom: 0,
              end: timelineEndPadding,
              width: barColumn,
              child: bar,
            ),
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                _startPadding + indent,
                4,
                timelineEndPadding + barColumn + _columnSpace,
                4,
              ),
              child: Row(
                children: [
                  type,
                  const Gap(4),
                  Expanded(
                    child: _EntryText(entry: entry, look: look, isTable: true),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return ConstrainedBox(
      constraints: minHeight,
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          _startPadding + indent,
          6,
          timelineEndPadding,
          6,
        ),
        child: Row(
          crossAxisAlignment: entry.bar == null
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.only(top: 1), child: type),
            const Gap(4),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _EntryText(entry: entry, look: look, isTable: false),
                  if (entry.bar != null) ...[
                    const Gap(4),
                    SizedBox(height: 8, child: bar),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the entry is about, how it ended and how long it took.
class _EntryText extends StatelessWidget {
  const _EntryText({
    required this.entry,
    required this.look,
    required this.isTable,
  });

  final TimelineEntry entry;
  final _EntryLook look;
  final bool isTable;

  @override
  Widget build(BuildContext context) {
    final entry = this.entry;
    final textColor = context.appTheme.textColor;
    final muted = context.ispectMutedColor;
    final textScaler = MediaQuery.textScalerOf(context);
    final stacksTimes = stacksRowFacts(context) && !isTable;
    final text = Text(
      look.text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textDirection: look.isPhrase ? null : TextDirection.ltr,
      textAlign:
          !look.isPhrase && Directionality.of(context) == TextDirection.rtl
          ? TextAlign.right
          : null,
      style: TextStyle(
        fontSize: ISpectFontSize.title,
        color: look.isFailure ? look.outcomeColor : textColor,
      ),
    );
    final times = [
      if (look.status case final status?)
        _Cell(
          status,
          maxWidth: textScaler.scale(110),
          color: look.outcomeColor ?? muted,
          weight: look.outcomeColor == null ? null : FontWeight.w600,
        ),
      if (look.duration case final duration?)
        _Cell(
          duration,
          minWidth: isTable ? textScaler.scale(48) : 0,
          color: look.isSlowest ? textColor : muted,
          weight: look.isSlowest ? FontWeight.w700 : null,
          align: TextAlign.end,
        ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: entry is TimelineRun
                  ? Row(
                      children: [
                        Flexible(child: text),
                        const Gap(2),
                        Icon(
                          entry.isExpanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 16,
                          color: muted,
                        ),
                      ],
                    )
                  : text,
            ),
            if (!stacksTimes)
              for (final time in times) ...[const Gap(8), time],
          ],
        ),
        if (stacksTimes && times.isNotEmpty) Wrap(spacing: 8, children: times),
        if (look.ruleAction case final action?)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: NetworkRuleBadge(action: action),
            ),
          ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.bar, required this.look, required this.height});

  final TimelineBar? bar;
  final _EntryLook look;
  final double height;

  @override
  Widget build(BuildContext context) {
    final bar = this.bar;
    return bar == null
        ? const SizedBox.shrink()
        : CustomPaint(
            painter: TimelineBarPainter(
              bar: bar,
              color: look.barColor,
              breakColor: context.appTheme.textColor,
              barHeight: height,
              isPending: look.isPending,
              textDirection: Directionality.of(context),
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
        fontSize: ISpectFontSize.meta,
        fontWeight: weight,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}
