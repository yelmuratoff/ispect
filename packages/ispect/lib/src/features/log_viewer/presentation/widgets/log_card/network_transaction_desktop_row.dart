import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_badge.dart';
import 'package:ispect/src/common/widgets/repeat_count_badge.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/column_widths.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_badges.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_details.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_helpers.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/repeats_footer.dart';
import 'package:material_ui/material_ui.dart';

/// Desktop variant of [NetworkTransactionCard] - table-row layout with
/// inline expandable details and hover-only action buttons.
class NetworkTransactionDesktopRow extends StatefulWidget {
  const NetworkTransactionDesktopRow({
    required this.transaction,
    required this.typeColumnWidth,
    required this.timeColumnWidth,
    this.onTap,
    this.onLongPress,
    this.onSecondaryTapUp,
    this.onOpenRequestDetail,
    this.onOpenResponseDetail,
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
  final VoidCallback? onLongPress;
  final GestureTapUpCallback? onSecondaryTapUp;
  final VoidCallback? onOpenRequestDetail;
  final VoidCallback? onOpenResponseDetail;
  final double typeColumnWidth;
  final double timeColumnWidth;
  final SearchMatchState searchMatchState;
  final bool compactUrl;
  final bool useRelativeTime;
  final RepeatedRequests? repeats;
  final VoidCallback? onShowRepeats;
  final bool isSelected;
  final bool isExpanded;
  final ValueChanged<bool>? onExpansionChanged;

  @override
  State<NetworkTransactionDesktopRow> createState() =>
      _NetworkTransactionDesktopRowState();
}

class _NetworkTransactionDesktopRowState
    extends State<NetworkTransactionDesktopRow> {
  bool _isHovered = false;
  late bool _expanded = widget.isExpanded;

  NetworkTransaction get tx => widget.transaction;

  @override
  void didUpdateWidget(NetworkTransactionDesktopRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isExpanded != widget.isExpanded) {
      _expanded = widget.isExpanded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = transactionColor(tx);
    final onSurface = context.appTheme.colorScheme.onSurface;
    final borderColor = context.ispectFaintBorderColor;
    final cardColor = context.ispectRowCardColor;

    final primaryColor = context.ispectPrimaryColor;
    final isFocused = widget.searchMatchState == SearchMatchState.focused;
    final isMatch = widget.searchMatchState == SearchMatchState.match;
    final displayUrl = transactionDisplayUrl(tx);
    final repeats = widget.repeats;
    final hasInlineDetails = transactionHasInlineDetails(tx);

    final Color bgColor;
    if (isFocused) {
      bgColor = primaryColor.withValues(alpha: 0.16);
    } else if (isMatch) {
      bgColor = primaryColor.withValues(alpha: 0.08);
    } else if (widget.isSelected) {
      bgColor = color.withValues(alpha: 0.16);
    } else if (_isHovered) {
      bgColor = onSurface.withValues(alpha: 0.06);
    } else {
      bgColor = color.withValues(alpha: 0.03);
    }

    final Color leftBorderColor;
    if (isFocused) {
      leftBorderColor = primaryColor;
    } else if (isMatch) {
      leftBorderColor = primaryColor.withValues(alpha: 0.6);
    } else {
      leftBorderColor = color;
    }
    final leftBorderWidth = isFocused || widget.isSelected ? 3.0 : 2.0;

    void toggleExpanded() {
      setState(() => _expanded = !_expanded);
      widget.onExpansionChanged?.call(_expanded);
      widget.onTap?.call();
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bgColor,
          border: Border(
            bottom: BorderSide(color: borderColor),
            left: BorderSide(color: leftBorderColor, width: leftBorderWidth),
          ),
        ),
        child: Column(
          children: [
            Semantics(
              container: true,
              explicitChildNodes: true,
              button: true,
              selected: widget.isSelected,
              expanded: _expanded,
              label: [
                '${tx.method ?? "HTTP"} $displayUrl - ${transactionStatusLabel(tx, context.ispectL10n)}',
                if (repeats != null)
                  context.ispectL10n.identicalRequestCount(repeats.count),
              ].join(', '),
              onTap: toggleExpanded,
              onLongPress: widget.onLongPress,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  excludeFromSemantics: true,
                  onTap: toggleExpanded,
                  onLongPress: widget.onLongPress,
                  onSecondaryTapUp: widget.onSecondaryTapUp,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final textScale =
                            MediaQuery.textScalerOf(context).scale(12) / 12;
                        final room =
                            width / textScale -
                            (repeats != null ? kRepeatControlsWidth : 0) -
                            (tx.grpcStatus != null ? kGrpcStatusWidth : 0) -
                            (tx.networkRule != null
                                ? kNetworkRuleIconWidth
                                : 0);
                        final canShowHoverActions =
                            room >= kTransactionActionsMinWidth;
                        final isCompact = room < kDesktopLogCompactBreakpoint;
                        final compactDetailChips =
                            room < kFullChipLabelsMinWidth;
                        final scaled = scaleColumnWidths(
                          available: width,
                          typeWidth: isCompact
                              ? kCompactTypeColumnWidth
                              : widget.typeColumnWidth,
                          timeWidth: isCompact ? 0 : widget.timeColumnWidth,
                        );
                        return ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: ISpectConstants.iconButtonDimension,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.swap_vert_rounded,
                                size: 16,
                                color: color,
                              ),
                              const Gap(8),
                              if (room >= kTransactionTypeMinWidth) ...[
                                SizedBox(
                                  width: scaled.typeWidth,
                                  child: Text(
                                    tx.isGrpc
                                        ? 'grpc-transaction'
                                        : 'http-transaction',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: color,
                                      fontWeight: FontWeight.w600,
                                      fontSize: ISpectFontSize.body,
                                    ),
                                  ),
                                ),
                                const Gap(8),
                              ],
                              if (!isCompact) ...[
                                SizedBox(
                                  width: scaled.timeWidth,
                                  child: Text(
                                    context.formatLogTime(
                                      tx.request.time,
                                      relative: widget.useRelativeTime,
                                      absolute: tx.request.formattedTime,
                                    ),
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
                              ISpectBadge(
                                label: tx.method ?? 'HTTP',
                                color: transactionMethodColor(
                                  tx,
                                  context.appTheme.brightness,
                                ),
                              ),
                              const Gap(6),
                              Expanded(
                                child: GrpcStatusRowSlot(
                                  status: tx.grpcStatus,
                                  color: color,
                                  child: NetworkRuleRowSlot(
                                    action: switch (tx.networkRule?['action']) {
                                      final String action => action,
                                      _ => null,
                                    },
                                    child: Text(
                                      transactionListUrl(
                                        displayUrl,
                                        compact: widget.compactUrl,
                                      ),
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
                              if (repeats != null) ...[
                                const Gap(8),
                                RepeatCountBadge(count: repeats.count),
                              ],
                              if (tx.statusCode case final code?) ...[
                                const Gap(8),
                                StatusCodeBadge(statusCode: code),
                              ],
                              if (transactionDurationText(
                                    context.ispectL10n,
                                    tx,
                                    repeats,
                                  )
                                  case final duration?) ...[
                                const Gap(8),
                                ISpectBadge.neutral(label: duration),
                              ],
                              if (tx.isPending) ...[
                                const Gap(8),
                                ISpectBadge(
                                  label: ISpectLocalization.of(context).pending,
                                  color: JsonColors.statusWarning,
                                ),
                              ],
                              if ((_isHovered || widget.isSelected) &&
                                  canShowHoverActions) ...[
                                const Gap(8),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (repeats != null) ...[
                                      SmallActionIcon(
                                        icon: Icons.repeat_rounded,
                                        color: color,
                                        tooltip: context.ispectL10n
                                            .showAllRepeats(repeats.count),
                                        onPressed: widget.onShowRepeats,
                                      ),
                                      const Gap(4),
                                    ],
                                    ...buildActionWidgets(
                                      context: context,
                                      tx: tx,
                                      color: color,
                                      useDesktopStyle: true,
                                      compactDetailChips: compactDetailChips,
                                      onOpenRequestDetail:
                                          widget.onOpenRequestDetail,
                                      onOpenResponseDetail:
                                          widget.onOpenResponseDetail,
                                    ),
                                  ],
                                ),
                              ],
                              const Gap(4),
                              Icon(
                                _expanded
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 16,
                                color: onSurface.withValues(alpha: 0.3),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: ISpectMotion.short,
              curve: ISpectMotion.standardCurve,
              alignment: Alignment.topCenter,
              child: _expanded && (hasInlineDetails || repeats != null)
                  ? DecoratedBox(
                      decoration: BoxDecoration(
                        color: cardColor.withValues(alpha: 0.5),
                        border: Border(top: BorderSide(color: borderColor)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            if (hasInlineDetails)
                              TransactionDetails(tx: tx, color: color),
                            if (repeats != null)
                              RepeatsFooter(
                                first: repeats.first.request,
                                latest: repeats.latest.request,
                                count: repeats.count,
                                onShowRepeats: widget.onShowRepeats,
                              ),
                          ],
                        ),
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
