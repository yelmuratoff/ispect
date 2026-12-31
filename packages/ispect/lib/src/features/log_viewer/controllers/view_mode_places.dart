import 'package:flutter/widgets.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect_list/ispect_list.dart';

/// The row a list opens at and the distance of its edge from the viewport's.
typedef InitialRow = ({int index, double offset});

/// Remembers where each view of the log viewer was left, because all of them
/// share one scroll position.
final class ViewModePlaces {
  final _places =
      <LogsViewMode, ({double pixels, String? logId, double offset})>{};

  void save(
    LogsViewMode mode, {
    required ScrollController scrollController,
    required ListController listController,
    required String Function(int row) logIdOf,
  }) {
    if (!scrollController.hasClients) return;
    final anchor = listController.isAttached ? listController.anchor : null;
    final isScrolledIntoList =
        anchor != null && (anchor.index > 0 || anchor.offsetInItem > 0);
    _places[mode] = (
      pixels: scrollController.offset,
      logId: isScrolledIntoList ? logIdOf(anchor.index) : null,
      offset: isScrolledIntoList ? -anchor.offsetInItem : 0,
    );
  }

  /// Scrolls to the place [mode] was left at, or to the top when it was not
  /// shown yet. Returns the row to open the list at, unless the row is gone.
  InitialRow? restore(
    LogsViewMode mode, {
    required ScrollController scrollController,
    required int? Function(String logId) rowOf,
  }) {
    final place = _places[mode];
    if (scrollController.hasClients) {
      scrollController.jumpTo(place?.pixels ?? 0);
    }
    final logId = place?.logId;
    final row = logId == null ? null : rowOf(logId);
    return row == null ? null : (index: row, offset: place!.offset);
  }
}
