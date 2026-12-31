import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/common/utils/screen_size.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_badge.dart';
import 'package:ispect/src/common/widgets/ispect_search_highlight_surface.dart';
import 'package:ispect/src/common/widgets/repeat_count_badge.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/log_card.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/log_context_menu.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_badges.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_desktop_row.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_details.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_helpers.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/repeats_footer.dart';
import 'package:material_ui/material_ui.dart';

/// Displays a grouped HTTP transaction (request + response/error).
///
/// Adapts between mobile card style and desktop table-row style
/// based on screen size.
class NetworkTransactionCard extends StatelessWidget {
  const NetworkTransactionCard({
    required this.transaction,
    this.onTap,
    this.onOpenRequestDetail,
    this.onOpenResponseDetail,
    this.typeColumnWidth = 100,
    this.timeColumnWidth = 140,
    this.searchMatchState = SearchMatchState.none,
    this.compactUrl = true,
    this.useRelativeTime = false,
    this.repeats,
    this.onShowRepeats,
    this.isSelected = false,
    this.isExpanded = false,
    this.onExpansionChanged,
    super.key,
  });

  final NetworkTransaction transaction;
  final VoidCallback? onTap;
  final VoidCallback? onOpenRequestDetail;
  final VoidCallback? onOpenResponseDetail;
  final double typeColumnWidth;
  final double timeColumnWidth;
  final SearchMatchState searchMatchState;
  final bool useRelativeTime;

  /// The run of identical requests this row stands for, or null for a single
  /// one. [transaction] is then the latest of them.
  final RepeatedRequests? repeats;
  final VoidCallback? onShowRepeats;

  /// Whether one of the logs of this row is open in the detail pane. Shown by
  /// the desktop row only.
  final bool isSelected;

  /// Whether the details are shown. A tap also toggles them, and a later
  /// change of this value overrides the toggle.
  final bool isExpanded;
  final ValueChanged<bool>? onExpansionChanged;

  /// Strips the scheme and host from the collapsed-row URL, leaving the path
  /// and query. The expanded details keep the full URL.
  final bool compactUrl;

  @override
  Widget build(BuildContext context) {
    void openMenuAt(Offset position) => showLogContextMenu(
      context: context,
      position: position,
      data: transaction.request,
      correlatedData: transaction.error ?? transaction.response,
      onShareTap: () => shareTransaction(context, transaction),
      onOpenDetail: onOpenResponseDetail ?? onOpenRequestDetail,
      repeatCount: repeats?.count,
      onShowRepeats: onShowRepeats,
    );

    void openMenu() => openMenuAt(Offset.zero);

    if (context.screenSize.isDesktop) {
      return NetworkTransactionDesktopRow(
        transaction: transaction,
        isSelected: isSelected,
        onTap: onTap,
        onLongPress: openMenu,
        onSecondaryTapUp: (details) => openMenuAt(details.globalPosition),
        onOpenRequestDetail: onOpenRequestDetail,
        onOpenResponseDetail: onOpenResponseDetail,
        typeColumnWidth: typeColumnWidth,
        timeColumnWidth: timeColumnWidth,
        searchMatchState: searchMatchState,
        compactUrl: compactUrl,
        useRelativeTime: useRelativeTime,
        repeats: repeats,
        onShowRepeats: onShowRepeats,
        isExpanded: isExpanded,
        onExpansionChanged: onExpansionChanged,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: _MobileTransactionCard(
        transaction: transaction,
        onTap: onTap,
        onLongPress: openMenu,
        onOpenRequestDetail: onOpenRequestDetail,
        onOpenResponseDetail: onOpenResponseDetail,
        searchMatchState: searchMatchState,
        compactUrl: compactUrl,
        useRelativeTime: useRelativeTime,
        repeats: repeats,
        onShowRepeats: onShowRepeats,
        isExpanded: isExpanded,
        onExpansionChanged: onExpansionChanged,
      ),
    );
  }
}

class _MobileTransactionCard extends StatefulWidget {
  const _MobileTransactionCard({
    required this.transaction,
    required this.onLongPress,
    this.onTap,
    this.onOpenRequestDetail,
    this.onOpenResponseDetail,
    this.searchMatchState = SearchMatchState.none,
    this.compactUrl = true,
    this.useRelativeTime = false,
    this.repeats,
    this.onShowRepeats,
    this.isExpanded = false,
    this.onExpansionChanged,
  });

  final NetworkTransaction transaction;
  final VoidCallback onLongPress;
  final VoidCallback? onTap;
  final VoidCallback? onOpenRequestDetail;
  final VoidCallback? onOpenResponseDetail;
  final SearchMatchState searchMatchState;
  final bool compactUrl;
  final bool useRelativeTime;
  final RepeatedRequests? repeats;
  final VoidCallback? onShowRepeats;
  final bool isExpanded;
  final ValueChanged<bool>? onExpansionChanged;

  @override
  State<_MobileTransactionCard> createState() => _MobileTransactionCardState();
}

class _MobileTransactionCardState extends State<_MobileTransactionCard> {
  late bool _expanded = widget.isExpanded;

  NetworkTransaction get tx => widget.transaction;

  @override
  void didUpdateWidget(_MobileTransactionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isExpanded != widget.isExpanded) {
      _expanded = widget.isExpanded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = transactionColor(tx);
    final accentColor = color.withValues(alpha: _expanded ? 0.9 : 0.7);
    final displayUrl = transactionDisplayUrl(tx);
    final repeats = widget.repeats;

    void toggleExpanded() {
      setState(() => _expanded = !_expanded);
      widget.onExpansionChanged?.call(_expanded);
    }

    final openDetail =
        widget.onOpenResponseDetail ?? widget.onOpenRequestDetail;

    void handleTap() {
      widget.onTap?.call();
      (openDetail ?? toggleExpanded)();
    }

    return ISpectSearchHighlightSurface(
      searchMatchState: widget.searchMatchState,
      child: AnimatedContainer(
        duration: ISpectMotion.short,
        curve: ISpectMotion.standardCurve,
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: accentColor, width: _expanded ? 5 : 3),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              container: true,
              explicitChildNodes: true,
              button: true,
              expanded: openDetail == null ? _expanded : null,
              label: [
                '${tx.method ?? "HTTP"} $displayUrl - ${transactionStatusLabel(tx, context.ispectL10n)}',
                if (repeats != null)
                  context.ispectL10n.identicalRequestCount(repeats.count),
              ].join(', '),
              onTap: handleTap,
              onLongPress: widget.onLongPress,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  excludeFromSemantics: true,
                  onTap: handleTap,
                  onLongPress: widget.onLongPress,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: _MobileHeader(
                      tx: tx,
                      color: color,
                      expanded: _expanded,
                      compactUrl: widget.compactUrl,
                      displayUrl: displayUrl,
                      useRelativeTime: widget.useRelativeTime,
                      repeats: repeats,
                      onToggleExpanded: toggleExpanded,
                      onMenuTap: widget.onLongPress,
                    ),
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: ISpectMotion.short,
              curve: ISpectMotion.standardCurve,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (transactionHasInlineDetails(tx)) ...[
                            TransactionDetails(tx: tx, color: color),
                            const Gap(8),
                          ],
                          Row(
                            children: buildActionWidgets(
                              context: context,
                              tx: tx,
                              color: color,
                              useDesktopStyle: false,
                              onOpenRequestDetail: widget.onOpenRequestDetail,
                              onOpenResponseDetail: widget.onOpenResponseDetail,
                            ),
                          ),
                          if (repeats != null)
                            RepeatsFooter(
                              first: repeats.first.request,
                              latest: repeats.latest.request,
                              count: repeats.count,
                              onShowRepeats: widget.onShowRepeats,
                            ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _MobileHeader extends StatelessWidget {
  const _MobileHeader({
    required this.tx,
    required this.color,
    required this.expanded,
    required this.compactUrl,
    required this.displayUrl,
    required this.useRelativeTime,
    required this.repeats,
    required this.onToggleExpanded,
    required this.onMenuTap,
  });

  final NetworkTransaction tx;
  final Color color;
  final bool expanded;
  final bool compactUrl;
  final String displayUrl;
  final bool useRelativeTime;
  final RepeatedRequests? repeats;
  final VoidCallback onToggleExpanded;
  final VoidCallback onMenuTap;

  @override
  Widget build(BuildContext context) {
    final stackMetadata =
        repeats != null ||
        tx.isGrpc ||
        MediaQuery.textScalerOf(context).scale(12) > 18;
    final badges = <Widget>[
      if (repeats case final repeats?) RepeatCountBadge(count: repeats.count),
      if (transactionStatusText(tx) case final status?)
        ISpectBadge(label: status, color: color),
      if (transactionDurationText(context.ispectL10n, tx, repeats)
          case final duration?)
        ISpectBadge.neutral(label: duration),
      if (tx.isPending)
        ISpectBadge(
          label: ISpectLocalization.of(context).pending,
          color: JsonColors.statusWarning,
        ),
    ];
    return Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ISpectBadge(
                      label: tx.method ?? 'HTTP',
                      color: transactionMethodColor(
                        tx,
                        context.appTheme.brightness,
                      ),
                    ),
                    const Gap(6),
                    Expanded(
                      child: Text(
                        transactionListUrl(displayUrl, compact: compactUrl),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.ispectMutedColor,
                          fontWeight: FontWeight.w500,
                          fontSize: ISpectFontSize.body,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  context.formatLogTime(
                    tx.request.time,
                    relative: useRelativeTime,
                    absolute: tx.request.formattedTime,
                  ),
                  maxLines: 1,
                  style: TextStyle(
                    color: context.ispectMutedColor,
                    fontSize: ISpectFontSize.meta,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (stackMetadata && badges.isNotEmpty) ...[
                  const Gap(4),
                  Wrap(spacing: 4, runSpacing: 4, children: badges),
                ],
                if (tx.networkRule?['action'] case final String action) ...[
                  const Gap(4),
                  NetworkRuleBadge(action: action),
                ],
              ],
            ),
          ),
        ),
        if (!stackMetadata)
          for (final badge in badges) ...[const Gap(4), badge],
        if (!stackMetadata && badges.isNotEmpty) const Gap(4),
        Semantics(
          expanded: expanded,
          child: SquareIconButton(
            icon: expanded
                ? Icons.keyboard_arrow_up_rounded
                : Icons.keyboard_arrow_down_rounded,
            color: context.ispectActionColor,
            tooltip: expanded
                ? context.ispectL10n.collapseLogs
                : context.ispectL10n.expandLogs,
            chipPlacement: ChipPlacement.lead,
            onPressed: onToggleExpanded,
          ),
        ),
        SquareIconButton(
          icon: Icons.more_vert_rounded,
          color: context.ispectActionColor,
          tooltip: context.ispectL10n.actions,
          chipPlacement: ChipPlacement.trail,
          onPressed: onMenuTap,
        ),
      ],
    );
  }
}
