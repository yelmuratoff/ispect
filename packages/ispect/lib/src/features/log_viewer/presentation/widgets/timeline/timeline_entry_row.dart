import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_badge.dart';
import 'package:ispect/src/common/widgets/repeat_count_badge.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_badges.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_helpers.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/timeline_bar_painter.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/timeline_group_header.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/viewer_row.dart';
import 'package:material_ui/material_ui.dart';

/// The sizes of a timeline row, before the text scale for the columns that
/// hold text.
abstract final class _Metrics {
  static const typeColumn = 58.0;
  static const durationColumn = 48.0;
  static const statusMaxWidth = 110.0;
  static const nestedIndent = 12.0;

  static const barColumnShare = 0.4;
  static const barColumnMinWindow = 600.0;
  static const columnBarHeight = 8.0;
  static const inlineBarHeight = 6.0;
}

/// The width of the column of bars, or null when a window [width] wide is too
/// narrow for it and the bars go below the text.
double? _barColumnOf(BuildContext context, double width) =>
    width >=
        MediaQuery.textScalerOf(context).scale(10) /
            10 *
            _Metrics.barColumnMinWindow
    ? (width - ISpectConstants.rowHorizontalPadding - timelineEndPadding) *
          _Metrics.barColumnShare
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
    this.isFailure = false,
    this.isPhrase = false,
    this.duration,
    this.isSlowest = false,
    this.isPending = false,
    this.repeats,
    this.ruleAction,
  });

  factory _EntryLook.of(
    BuildContext context,
    TimelineEntry entry,
    NetworkTimeline timeline,
  ) {
    final l10n = context.ispectL10n;
    final offset = l10n.durationLabel(
      entry.start.difference(timeline.origin ?? entry.start),
    );
    final duration = switch (entry.duration) {
      final duration? => l10n.durationLabel(duration),
      null => null,
    };
    return switch (entry) {
      final TimelineRequest request => _EntryLook._ofRequest(
        context,
        request,
        timeline,
        offset: offset,
        duration: duration,
      ),
      final TimelineEvent event => _EntryLook._ofEvent(
        context,
        event,
        offset: offset,
        duration: duration,
      ),
      final TimelineRun run => _EntryLook._ofRun(
        context,
        run,
        offset: offset,
        duration: duration,
      ),
    };
  }

  factory _EntryLook._ofRequest(
    BuildContext context,
    TimelineRequest request,
    NetworkTimeline timeline, {
    required String offset,
    required String? duration,
  }) {
    final l10n = context.ispectL10n;
    final transaction = request.transaction;
    final color = transactionColor(transaction);
    final reported = request.statusCode?.toString() ?? request.grpcStatus;
    final isFailure = request.status == TimelineStatus.error;
    final status = switch (request.status) {
      TimelineStatus.pending => l10n.pending,
      TimelineStatus.error => reported ?? l10n.error,
      TimelineStatus.success => reported,
    };
    final isSlowest = identical(request, timeline.slowest);
    final action = request.networkRuleAction;
    final shownPath = timeline.sharedPath.isEmpty
        ? request.path
        : '…${request.path.substring(timeline.sharedPath.length)}';
    final operation = request.operationName;
    return _EntryLook(
      type: request.method,
      typeColor: transactionMethodColor(
        transaction,
        context.appTheme.brightness,
      ),
      text: [shownPath, ?operation].join(' · '),
      status: status == null ? null : (text: status, color: color),
      isFailure: isFailure,
      duration: duration,
      isSlowest: isSlowest,
      isPending: request.status == TimelineStatus.pending,
      ruleAction: action,
      barColor: isSlowest && !isFailure ? JsonColors.statusWarning : color,
      label: [
        l10n.timelineRowSemantics(
          request.method,
          request.path,
          status ?? l10n.timelineSuccess,
          offset,
          duration ?? l10n.pending,
        ),
        ?operation,
        if (isSlowest) l10n.timelineSlowest,
        if (action != null) _ruleLabelOf(l10n, action),
      ].join(', '),
    );
  }

  factory _EntryLook._ofEvent(
    BuildContext context,
    TimelineEvent event, {
    required String offset,
    required String? duration,
  }) {
    final l10n = context.ispectL10n;
    final (type, color) = _markOf(event.source, context.appTheme.brightness);
    final isError = event.isError;
    final isAppError = event.source == TimelineSource.appError;
    final connection = event.connection;
    final text = connection == null
        ? event.text
        : [
            l10n.timelineConnectionState(connection.state),
            if (connection.address.isNotEmpty) connection.address,
          ].join(' · ');
    return _EntryLook(
      type: type,
      typeColor: color,
      text: text,
      status: isError && !isAppError
          ? (text: l10n.error, color: JsonColors.statusError)
          : null,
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
  }

  factory _EntryLook._ofRun(
    BuildContext context,
    TimelineRun run, {
    required String offset,
    required String? duration,
  }) {
    final l10n = context.ispectL10n;
    final (type, color) = _markOf(run.source, context.appTheme.brightness);
    final count = run.logs.length;
    final repeated = run.repeatedText;
    final text = repeated ?? l10n.timelineMessageCount(count);
    final shownDuration = repeated == null ? duration : null;
    return _EntryLook(
      type: type,
      typeColor: color,
      text: text,
      isFailure: run.isError,
      isPhrase: repeated == null,
      repeats: repeated == null ? null : count,
      duration: shownDuration,
      barColor: color,
      label: [
        if (run.isError) l10n.error else type,
        text,
        if (repeated != null) '×$count',
        offset,
        ?shownDuration,
      ].join(', '),
    );
  }

  final String type;
  final Color typeColor;
  final String text;

  /// What a screen reader says for the row.
  final String label;
  final Color barColor;
  final ({String text, Color color})? status;
  final bool isFailure;

  /// Whether [text] is in the language of the interface.
  final bool isPhrase;
  final String? duration;
  final bool isSlowest;
  final bool isPending;

  /// How many equal entries the row stands for.
  final int? repeats;
  final String? ruleAction;

  static (String, Color) _markOf(
    TimelineSource source,
    Brightness brightness,
  ) => switch (source) {
    TimelineSource.database => ('DB', JsonColors.databaseColorFor(brightness)),
    TimelineSource.webSocket => (
      'WS',
      JsonColors.webSocketColorFor(brightness),
    ),
    TimelineSource.sse => ('SSE', JsonColors.sseColorFor(brightness)),
    TimelineSource.graphql => ('GQL', JsonColors.graphqlColorFor(brightness)),
    TimelineSource.appError => ('ERR', JsonColors.statusError),
  };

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
    final typeColumn = MediaQuery.textScalerOf(
      context,
    ).scale(_Metrics.typeColumn);
    final start =
        ISpectConstants.rowHorizontalPadding +
        switch (entry) {
          TimelineEvent(isNested: true) => _Metrics.nestedIndent,
          _ => 0.0,
        };
    final line = Row(
      children: [
        SizedBox(
          width: typeColumn,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: ISpectBadge(label: look.type, color: look.typeColor),
          ),
        ),
        const Gap(ISpectConstants.rowGap),
        Expanded(
          child: _EntryText(
            entry: entry,
            look: look,
            isTable: barColumn != null,
          ),
        ),
      ],
    );
    final bar = switch (entry.bar) {
      final bar? => _Bar(
        bar: bar,
        look: look,
        height: barColumn == null
            ? _Metrics.inlineBarHeight
            : _Metrics.columnBarHeight,
      ),
      null => null,
    };

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: context.ispectMinTargetSize),
      child: barColumn == null
          ? Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                start,
                ISpectConstants.rowVerticalPadding,
                timelineEndPadding,
                ISpectConstants.rowVerticalPadding,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  line,
                  if (bar != null)
                    Padding(
                      padding: EdgeInsetsDirectional.only(
                        start: typeColumn + ISpectConstants.rowGap,
                        top: ISpectConstants.rowVerticalPadding,
                      ),
                      child: SizedBox(
                        height: _Metrics.inlineBarHeight,
                        width: double.infinity,
                        child: bar,
                      ),
                    ),
                ],
              ),
            )
          : Stack(
              alignment: AlignmentDirectional.centerStart,
              children: [
                if (bar != null)
                  PositionedDirectional(
                    top: 0,
                    bottom: 0,
                    end: timelineEndPadding,
                    width: barColumn,
                    child: bar,
                  ),
                Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    start,
                    ISpectConstants.rowVerticalPadding,
                    timelineEndPadding +
                        barColumn +
                        ISpectConstants.rowHorizontalPadding,
                    ISpectConstants.rowVerticalPadding,
                  ),
                  child: line,
                ),
              ],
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
    final textScaler = MediaQuery.textScalerOf(context);
    final stacksFacts = stacksRowFacts(context) && !isTable;
    final titleStyle = context.ispectRowTitleStyle;
    final metaStyle = context.ispectMetaStyle;
    final text = Text(
      look.text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textDirection: look.isPhrase ? null : TextDirection.ltr,
      textAlign:
          !look.isPhrase && Directionality.of(context) == TextDirection.rtl
          ? TextAlign.right
          : null,
      style: look.isFailure
          ? titleStyle.copyWith(
              color: JsonColors.statusTextColorFor(
                JsonColors.statusError,
                context.appTheme.brightness,
              ),
            )
          : titleStyle,
    );
    final facts = [
      if (look.status case (:final text, :final color))
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: textScaler.scale(_Metrics.statusMaxWidth),
          ),
          child: ISpectBadge(label: text, color: color),
        ),
      if (look.duration case final duration?)
        ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: stacksFacts
                ? 0
                : textScaler.scale(_Metrics.durationColumn),
          ),
          child: Text(
            duration,
            maxLines: 1,
            textAlign: TextAlign.end,
            style: look.isSlowest
                ? metaStyle.copyWith(
                    fontWeight: FontWeight.w700,
                    color: titleStyle.color,
                  )
                : metaStyle,
          ),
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
                        if (look.repeats case final count?) ...[
                          const Gap(ISpectConstants.standardGap),
                          RepeatCountBadge(count: count),
                        ],
                        Icon(
                          entry.isExpanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: ISpectConstants.rowIconSize,
                          color: metaStyle.color,
                        ),
                      ],
                    )
                  : text,
            ),
            if (!stacksFacts)
              for (final fact in facts) ...[
                const Gap(ISpectConstants.standardGap),
                fact,
              ],
          ],
        ),
        if (stacksFacts && facts.isNotEmpty)
          Wrap(
            spacing: ISpectConstants.standardGap,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: facts,
          ),
        if (look.ruleAction case final action?)
          Padding(
            padding: const EdgeInsets.only(top: ISpectConstants.standardGap),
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

  final TimelineBar bar;
  final _EntryLook look;
  final double height;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: TimelineBarPainter(
      bar: bar,
      color: look.barColor,
      trackColor: context.ispectSubtleBorderColor,
      barHeight: height,
      isPending: look.isPending,
      textDirection: Directionality.of(context),
    ),
  );
}
