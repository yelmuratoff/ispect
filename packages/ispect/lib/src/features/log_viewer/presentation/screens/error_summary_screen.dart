import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/extensions/datetime.dart';
import 'package:ispect/src/common/services/error_summary_service.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_nav_row.dart';
import 'package:ispect/src/common/widgets/ispect_page_width.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/common/widgets/repeat_count_badge.dart';
import 'package:ispect/src/features/log_viewer/controllers/error_summary_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/empty_logs_widget.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/repeated_logs_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

/// Lists the errors among [logs] grouped by cause, or those of the live
/// [ISpect.logger] history when [logs] is null.
class ErrorSummaryScreen extends StatefulWidget {
  const ErrorSummaryScreen({this.logs, super.key});

  final List<ISpectLogData>? logs;

  Future<void> push(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => this,
      settings: const RouteSettings(name: 'ISpect Error Summary Screen'),
    ),
  );

  @override
  State<ErrorSummaryScreen> createState() => _ErrorSummaryScreenState();
}

class _ErrorSummaryScreenState extends State<ErrorSummaryScreen> {
  late final ErrorSummaryController _controller;

  @override
  void initState() {
    super.initState();
    _controller = switch (widget.logs) {
      final logs? => ErrorSummaryController.fixed(logs),
      null => ErrorSummaryController.live(ISpect.logger),
    };
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open(BuildContext context, ErrorGroup group) async {
    final occurrence = group.count == 1
        ? group.latest
        : await showErrorOccurrencesSheet(
            context,
            group: group,
            timeOf: (occurrence) => _timeOf(group, occurrence),
          );
    if (occurrence == null || !context.mounted) return;
    LogDetailView(
      activeData: occurrence.log,
      correlatedLog: occurrence.request,
    ).push(context);
  }

  @override
  Widget build(BuildContext context) => ISpectThemeScope(
    child: Builder(
      builder: (context) => Scaffold(
        backgroundColor: context.ispectThemeBackground,
        appBar: ISpectFlatAppBar(
          title: ISpectAppBarTitle(
            child: Text(context.ispectL10n.errorSummary),
          ),
          leading: const ISpectAppBarBackButton(),
        ),
        body: ISpectPageWidth(
          child: ListenableBuilder(
            listenable: _controller,
            builder: (_, _) => _ErrorGroupList(
              groups: _controller.groups,
              onOpen: (group) => _open(context, group),
            ),
          ),
        ),
      ),
    ),
  );
}

String _timeOf(ErrorGroup group, ErrorOccurrence occurrence) => [
  if (!group.isWithinOneDay) occurrence.time.toFormattedString(),
  occurrence.time.toTimeString(),
].join(' ');

class _ErrorGroupList extends StatelessWidget {
  const _ErrorGroupList({required this.groups, required this.onOpen});

  final List<ErrorGroup> groups;
  final ValueChanged<ErrorGroup> onOpen;

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty) {
      return const Center(
        child: SingleChildScrollView(
          child: EmptyLogsWidget(reason: EmptyLogsReason.noErrors),
        ),
      );
    }
    return SafeArea(
      top: false,
      child: SuperListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: groups.length,
        separatorBuilder: (_, _) => const Gap(8),
        itemBuilder: (context, index) => _ErrorGroupTile(
          key: ValueKey('ispect-error-group-${groups[index].id}'),
          group: groups[index],
          identifier: 'ispect-error-group-$index',
          onTap: () => onOpen(groups[index]),
        ),
      ),
    );
  }
}

class _ErrorGroupTile extends StatelessWidget {
  const _ErrorGroupTile({
    required this.group,
    required this.identifier,
    required this.onTap,
    super.key,
  });

  final ErrorGroup group;
  final String identifier;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final textTheme = context.appTheme.textTheme;
    final textColor = context.appTheme.textColor;
    final subtle = textTheme.bodySmall?.copyWith(
      color: textColor.withValues(alpha: 0.7),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final latestTime = _timeOf(group, group.latest);
    final times = group.count == 1
        ? [latestTime]
        : [
            l10n.errorFirstSeen(_timeOf(group, group.first)),
            l10n.errorLastSeen(latestTime),
          ];
    return ISpectBorderedSurface(
      semanticsIdentifier: identifier,
      onTap: onTap,
      semanticsLabel: [
        group.title,
        ?group.location,
        l10n.errorCount(group.count),
        ...times,
      ].join(', '),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  context.iSpect.theme.getTypeIcon(
                    context,
                    key: group.latest.log.key,
                  ),
                  size: 18,
                  color: context.appTheme.colorScheme.error,
                ),
              ),
              const Gap(8),
              Expanded(
                child: Text(
                  group.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (group.count > 1) ...[
                const Gap(8),
                RepeatCountBadge(count: group.count),
              ],
              const Gap(4),
              const ISpectChevron(),
            ],
          ),
          if (group.location case final location?) ...[
            const Gap(4),
            Text(
              location,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: subtle,
            ),
          ],
          const Gap(8),
          Wrap(
            spacing: 16,
            runSpacing: 2,
            children: [for (final time in times) Text(time, style: subtle)],
          ),
        ],
      ),
    );
  }
}
