import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/error_summary_service.dart';
import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/adaptive_sheet.dart';
import 'package:ispect/src/common/widgets/bottom_sheet_header.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_nav_row.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_helpers.dart';
import 'package:ispectify/ispectify.dart';
import 'package:material_ui/material_ui.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

/// Lists every log behind [repeats] and resolves to the one the user picked,
/// or null when the sheet is dismissed.
Future<ISpectLogData?> showRepeatedLogsSheet(
  BuildContext context, {
  required RepeatedLogs repeats,
  required bool isNewestFirst,
}) => showISpectSheet<ISpectLogData>(
  context,
  topOnlyRadius: true,
  builder: (context, _) => _RepeatsSheet(
    title: context.ispectL10n.identicalLogCount(repeats.count),
    subtitle: repeats.latest.key,
    message: repeats.latest.textMessage,
    entries: repeats.entries,
    isNewestFirst: isNewestFirst,
    timeOf: (entry) => entry.timeWithin(repeats.first, repeats.latest),
  ),
);

/// Lists every request behind [repeats] and resolves to the one the user
/// picked, or null when the sheet is dismissed.
Future<NetworkTransaction?> showRepeatedRequestsSheet(
  BuildContext context, {
  required RepeatedRequests repeats,
  required bool isNewestFirst,
}) => showISpectSheet<NetworkTransaction>(
  context,
  topOnlyRadius: true,
  builder: (context, _) => _RepeatsSheet(
    title: context.ispectL10n.identicalRequestCount(repeats.count),
    subtitle: [
      ?repeats.latest.method,
      ?transactionStatusText(repeats.latest),
    ].join(' · '),
    message: repeats.latest.url ?? '',
    entries: repeats.transactions,
    isNewestFirst: isNewestFirst,
    timeOf: (transaction) => transaction.request.timeWithin(
      repeats.first.request,
      repeats.latest.request,
    ),
    detailOf: (transaction) => transactionDurationText(transaction, null),
  ),
);

/// Lists every occurrence behind [group], newest first, and resolves to the
/// one the user picked, or null when the sheet is dismissed.
Future<ErrorOccurrence?> showErrorOccurrencesSheet(
  BuildContext context, {
  required ErrorGroup group,
  required String Function(ErrorOccurrence occurrence) timeOf,
}) => showISpectSheet<ErrorOccurrence>(
  context,
  topOnlyRadius: true,
  builder: (context, _) => _RepeatsSheet(
    title: context.ispectL10n.errorCount(group.count),
    subtitle: group.location,
    message: group.title,
    entries: group.occurrences,
    isNewestFirst: true,
    timeOf: timeOf,
  ),
);

class _RepeatsSheet<T extends Object> extends StatelessWidget {
  const _RepeatsSheet({
    required this.title,
    required this.subtitle,
    required this.message,
    required this.entries,
    required this.isNewestFirst,
    required this.timeOf,
    this.detailOf,
  });

  final String title;
  final String? subtitle;
  final String message;

  /// The repeats, oldest first.
  final List<T> entries;
  final bool isNewestFirst;
  final String Function(T entry) timeOf;
  final String? Function(T entry)? detailOf;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const ISpectDragHandle(),
      const Gap(8),
      ISpectBottomSheetHeader(
        title: title,
        subtitle: subtitle,
        icon: Icons.repeat_rounded,
      ),
      if (message.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
          child: Text(
            message,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: context.appTheme.textTheme.bodySmall?.copyWith(
              color: context.appTheme.textColor.withValues(alpha: 0.7),
            ),
          ),
        ),
      Flexible(
        child: SuperListView.builder(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final position = isNewestFirst ? entries.length - 1 - index : index;
            final entry = entries[position];
            return _RepeatTile(
              number: position + 1,
              time: timeOf(entry),
              detail: detailOf?.call(entry),
              onTap: () => Navigator.pop(context, entry),
            );
          },
        ),
      ),
    ],
  );
}

class _RepeatTile extends StatelessWidget {
  const _RepeatTile({
    required this.number,
    required this.time,
    required this.detail,
    required this.onTap,
  });

  final int number;
  final String time;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textColor = context.appTheme.textColor;
    const figures = [FontFeature.tabularFigures()];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: ISpectBorderedSurface(
        onTap: onTap,
        backgroundColor: Colors.transparent,
        semanticsLabel: ['#$number', time, ?detail].join(', '),
        semanticsIdentifier: 'ispect-repeat-$number',
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: context.ispectMinTargetSize - 8,
          ),
          child: Row(
            children: [
              Text(
                '#$number',
                style: context.appTheme.textTheme.bodySmall?.copyWith(
                  color: textColor.withValues(alpha: 0.7),
                  fontFeatures: figures,
                ),
              ),
              const Gap(12),
              Expanded(
                child: Text(
                  time,
                  style: context.appTheme.textTheme.bodyMedium?.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w500,
                    fontFeatures: figures,
                  ),
                ),
              ),
              if (detail case final detail?) ...[
                const Gap(8),
                Text(
                  detail,
                  style: context.appTheme.textTheme.bodySmall?.copyWith(
                    color: textColor.withValues(alpha: 0.7),
                    fontFeatures: figures,
                  ),
                ),
                const Gap(4),
              ],
              const ISpectChevron(),
            ],
          ),
        ),
      ),
    );
  }
}
