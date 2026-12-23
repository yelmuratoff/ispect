import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/common/utils/screen_size.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/controllers/logs_screen_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/desktop_log_row.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/log_card.dart';
import 'package:material_ui/material_ui.dart';

/// A widget that represents a single log entry in the list.
class LogListItem extends StatelessWidget {
  const LogListItem({
    required this.logData,
    required this.itemIndex,
    required this.statusIcon,
    required this.statusColor,
    required this.isExpanded,
    required this.onItemTapped,
    required this.onSharePressed,
    this.observer,
    this.onOpenDetail,
    this.onShowRelated,
    this.onTypeFilterTap,
    this.useRelativeTime = false,
    this.typeColumnWidth = 100,
    this.timeColumnWidth = 100,
    this.searchMatchState = SearchMatchState.none,
    this.logBuilder,
    this.timeTicker,
    this.repeats,
    this.onShowRepeats,
    super.key,
  });

  final ISpectLogData logData;
  final int itemIndex;
  final IconData statusIcon;
  final Color statusColor;
  final bool isExpanded;
  final VoidCallback onItemTapped;
  final VoidCallback onSharePressed;
  final ISpectNavigatorObserver? observer;
  final VoidCallback? onOpenDetail;
  final void Function(String id)? onShowRelated;
  final LogTypeFilterCallback? onTypeFilterTap;
  final bool useRelativeTime;
  final double typeColumnWidth;
  final double timeColumnWidth;
  final SearchMatchState searchMatchState;

  /// Custom row builder resolved once by the list instead of per row.
  final ISpectLogDataBuilder? logBuilder;

  /// Ticks while relative timestamps are shown so only rows re-render.
  final Listenable? timeTicker;

  final RepeatedLogs? repeats;
  final VoidCallback? onShowRepeats;

  @override
  Widget build(BuildContext context) {
    final ticker = timeTicker;
    if (useRelativeTime && ticker != null) {
      return ListenableBuilder(
        listenable: ticker,
        builder: (context, _) => _buildRow(context),
      );
    }
    return _buildRow(context);
  }

  Widget _buildRow(BuildContext context) {
    final logBuilder = this.logBuilder;
    if (logBuilder != null) {
      return logBuilder(context, logData);
    }

    if (context.screenSize.isDesktop) {
      return DesktopLogRow(
        icon: statusIcon,
        color: statusColor,
        data: logData,
        index: itemIndex,
        isSelected: isExpanded,
        searchMatchState: searchMatchState,
        onShareTap: onSharePressed,
        onTap: onItemTapped,
        onOpenDetail: onOpenDetail,
        onTypeFilterTap: onTypeFilterTap,
        observer: observer,
        useRelativeTime: useRelativeTime,
        typeColumnWidth: typeColumnWidth,
        timeColumnWidth: timeColumnWidth,
        repeats: repeats,
        onShowRepeats: onShowRepeats,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: LogCard(
        icon: statusIcon,
        color: statusColor,
        data: logData,
        index: itemIndex,
        isExpanded: isExpanded,
        searchMatchState: searchMatchState,
        onShareTap: onSharePressed,
        onTap: onItemTapped,
        observer: observer,
        onShowRelated: onShowRelated,
        useRelativeTime: useRelativeTime,
        repeats: repeats,
        onShowRepeats: onShowRepeats,
      ),
    );
  }
}
