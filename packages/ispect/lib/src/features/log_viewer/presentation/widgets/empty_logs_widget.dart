import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_empty_view.dart';
import 'package:material_ui/material_ui.dart';

enum EmptyLogsReason {
  noLogs,
  noMatches,
  noSessions,
  noErrors,
  noRequests,
  noSteps,
  tapsNotRecorded,
}

class EmptyLogsWidget extends StatelessWidget {
  const EmptyLogsWidget({
    required this.reason,
    this.onClearFilters,
    this.action,
    super.key,
  });

  final EmptyLogsReason reason;

  final VoidCallback? onClearFilters;

  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final (icon, badgeIcon, title, hint) = switch (reason) {
      EmptyLogsReason.noLogs => (
        Icons.terminal_rounded,
        null,
        l10n.noLogsYet,
        l10n.noLogsYetHint,
      ),
      EmptyLogsReason.noMatches => (
        Icons.terminal_rounded,
        Icons.search_off_rounded,
        l10n.noMatchingLogs,
        l10n.noResultsHint,
      ),
      EmptyLogsReason.noSessions => (
        Icons.history_rounded,
        null,
        l10n.noSavedSessions,
        l10n.noSavedSessionsHint,
      ),
      EmptyLogsReason.noErrors => (
        Icons.check_circle_outline_rounded,
        null,
        l10n.noErrors,
        l10n.noErrorsHint,
      ),
      EmptyLogsReason.noRequests => (
        Icons.view_timeline_rounded,
        null,
        l10n.timelineEmpty,
        l10n.timelineEmptyHint,
      ),
      EmptyLogsReason.noSteps => (
        Icons.format_list_numbered_rounded,
        null,
        l10n.stepsEmpty,
        l10n.stepsEmptyHint,
      ),
      EmptyLogsReason.tapsNotRecorded => (
        Icons.touch_app_rounded,
        null,
        l10n.stepsTapsOff,
        l10n.stepsTapsOffHint,
      ),
    };

    return ISpectEmptyView(
      icon: icon,
      badgeIcon: badgeIcon,
      title: title,
      hint: hint,
      action: onClearFilters == null
          ? action
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton.icon(
                  onPressed: onClearFilters,
                  icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                  label: Text(l10n.clearAllFilters),
                ),
                if (action case final action?) ...[const Gap(12), action],
              ],
            ),
    );
  }
}
