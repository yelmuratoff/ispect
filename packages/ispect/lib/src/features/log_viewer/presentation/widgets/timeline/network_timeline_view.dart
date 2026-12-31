import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/network_timeline_service.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/view_mode_places.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/time_gap_divider.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/timeline_entry_row.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/timeline_group_header.dart';
import 'package:ispect_list/ispect_list.dart';
import 'package:material_ui/material_ui.dart';

/// The rows of a [NetworkTimeline] as a lazy list.
class NetworkTimelineList extends StatelessWidget {
  const NetworkTimelineList({
    required this.timeline,
    required this.listController,
    required this.viewController,
    required this.onOpenRequest,
    required this.onOpenLog,
    required this.onToggleRun,
    required this.onToggleGroup,
    this.initialRow,
    super.key,
  });

  final NetworkTimeline timeline;
  final ListController listController;
  final InitialRow? initialRow;
  final ISpectViewController viewController;
  final ValueChanged<NetworkTransaction> onOpenRequest;
  final ValueChanged<ISpectLogData> onOpenLog;

  /// Shows or hides the entries of the [TimelineRun] with the given key.
  final ValueChanged<String> onToggleRun;

  /// Shows or hides the rows of the [TimelineGroup] with the given key.
  final ValueChanged<String> onToggleGroup;

  SearchMatchState _matchStateOf(TimelineRow row) {
    final states = switch (row) {
      TimelineScreen(:final visit, :final hidden) => {
        viewController.matchStateForRow(visit.log),
        ...hidden.map(_matchStateOf),
      },
      TimelineBurst(:final hidden) => hidden.map(_matchStateOf).toSet(),
      TimelinePause() => const <SearchMatchState>{},
      TimelineRequest(:final transaction, :final operationLog) => {
        viewController.matchStateForRow(transaction),
        if (operationLog != null) viewController.matchStateForRow(operationLog),
      },
      TimelineEvent(:final log) => {viewController.matchStateForRow(log)},
      TimelineRun(isExpanded: true) => const <SearchMatchState>{},
      TimelineRun(:final logs) =>
        logs.map(viewController.matchStateForRow).toSet(),
    };
    return states.contains(SearchMatchState.focused)
        ? SearchMatchState.focused
        : states.contains(SearchMatchState.match)
        ? SearchMatchState.match
        : SearchMatchState.none;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final activeId = viewController.activeData?.id;
    final activeRow = activeId == null ? null : timeline.rowOf(activeId);
    return SuperSliverList.builder(
      listController: listController,
      keepVisibleItem: true,
      initialIndex: initialRow?.index,
      initialOffset: initialRow?.offset ?? 0,
      itemCount: timeline.rows.length,
      findChildIndexCallback: (key) =>
          key is ValueKey<String> ? timeline.rowOfKey(key.value) : null,
      itemBuilder: (context, index) {
        final row = timeline.rows[index];
        final key = ValueKey(row.key);
        final isSelected = activeRow == index;
        switch (row) {
          case TimelinePause(:final length):
            return TimeGapDivider(
              key: key,
              gap: length,
              label: l10n.timelineIdle(l10n.durationLabel(length)),
            );
          case final TimelineGroup group:
            final match = _matchStateOf(group);
            return TimelineGroupHeader(
              key: key,
              group: group,
              isSelected: isSelected,
              isMatch: match == SearchMatchState.match,
              isFocusedMatch: match == SearchMatchState.focused,
              onToggle: () => onToggleGroup(group.key),
              onOpenLog: onOpenLog,
            );
          case final TimelineEntry entry:
            final match = _matchStateOf(entry);
            return TimelineEntryRow(
              key: key,
              entry: entry,
              timeline: timeline,
              isSelected: isSelected,
              isMatch: match == SearchMatchState.match,
              isFocusedMatch: match == SearchMatchState.focused,
              onTap: () => switch (entry) {
                TimelineRequest(:final transaction) => onOpenRequest(
                  transaction,
                ),
                TimelineEvent(:final log) => onOpenLog(log),
                TimelineRun(:final key) => onToggleRun(key),
              },
            );
        }
      },
    );
  }
}
