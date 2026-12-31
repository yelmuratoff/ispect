// ignore_for_file: avoid_print

import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/extensions/datetime.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/widgets/adaptive_sheet.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_alert_dialog.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_empty_view.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_nav_row.dart';
import 'package:ispect/src/common/widgets/ispect_page_width.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/features/log_viewer/presentation/launch_ends_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/day_launches_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/session_logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/empty_logs_widget.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/last_launch_tile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

class DailySessionsScreen extends StatefulWidget {
  const DailySessionsScreen({required this.history, super.key});

  final FileLogHistory? history;

  void push(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => this,
        settings: RouteSettings(
          name: 'ISpect Daily Sessions Screen',
          arguments: history != null ? {'file-history-configured': true} : null,
        ),
      ),
    );
  }

  @override
  State<DailySessionsScreen> createState() => _DailySessionsScreenState();
}

class _DailySessionsScreenState extends State<DailySessionsScreen> {
  final List<DateTime> _dates = [];
  bool _isLoading = true;
  bool _loadFailed = false;
  int _loadEpoch = 0;
  DateTime? _openingDate;
  bool _isOpeningLastLaunch = false;
  LaunchEndsController? _launchEnds;

  bool get _isOpening => _openingDate != null || _isOpeningLastLaunch;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final launchEnds = LaunchEndsController(context.iSpect.options.launchEnds)
        ..addListener(_onLaunchEndsChanged);
      _launchEnds = launchEnds;
      unawaited(launchEnds.load());
      unawaited(_loadSessions());
    });
  }

  @override
  void dispose() {
    _launchEnds?.dispose();
    super.dispose();
  }

  void _onLaunchEndsChanged() => setState(() {});

  void _refresh() {
    unawaited(_launchEnds?.load());
    unawaited(_loadSessions(isRefreshing: true));
  }

  Future<void> _openPath() async {
    final history = widget.history;
    if (history == null) {
      return;
    }

    final openFile = context.iSpect.options.onOpenFile;
    if (openFile == null) {
      return;
    }

    await openFile(history.sessionDirectory);
  }

  Future<void> _copyPathToClipboard() async {
    final history = widget.history;
    if (history == null) {
      return;
    }

    copyClipboard(
      context,
      value: history.sessionDirectory,
      title: context.ispectL10n.sessionsPathCopied,
    );
  }

  void _retryLoad() {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    unawaited(_loadSessions());
  }

  Future<void> _loadSessions({bool isRefreshing = false}) async {
    final history = widget.history;
    if (history == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    final epoch = ++_loadEpoch;
    final List<DateTime> availableDates;
    try {
      availableDates = await history.getAvailableLogDates();
    } on Exception catch (error, stackTrace) {
      if (epoch != _loadEpoch) return;
      ISpect.logger.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'Failed to list daily sessions',
      );
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadFailed = true;
        });
      }
      return;
    }
    if (epoch != _loadEpoch) return;
    _dates
      ..clear()
      ..addAll(availableDates.reversed);

    if (mounted) {
      setState(() {
        _isLoading = false;
        _loadFailed = false;
      });

      if (isRefreshing) {
        await ISpectToaster.showInfoToast(
          context,
          title: context.ispectL10n.dailySessionsRefreshed,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) =>
      ISpectThemeScope(child: Builder(builder: _buildScaffold));

  Widget _buildScaffold(BuildContext context) => Scaffold(
    backgroundColor: context.ispectThemeBackground,
    appBar: ISpectFlatAppBar(
      title: ISpectAppBarTitle(child: Text(context.ispectL10n.sessions)),
      leading: const ISpectAppBarBackButton(),
      actions: [
        ISpectAppBarIconButton(
          icon: Icons.refresh_rounded,
          tooltip: context.ispectL10n.refresh,
          onPressed: _refresh,
        ),
        if (widget.history != null)
          PopupMenuButton<Future<void> Function()>(
            style: ispectToolbarButtonStyle(context),
            icon: const Icon(Icons.more_horiz_rounded),
            tooltip: context.ispectL10n.moreOptions,
            onSelected: (action) => unawaited(
              action().catchError((Object error, StackTrace stackTrace) {
                ISpect.logger.handle(
                  exception: error,
                  stackTrace: stackTrace,
                  message: 'Failed to open the sessions folder',
                );
              }),
            ),
            itemBuilder: (context) => [
              if (context.iSpect.options.onOpenFile != null)
                PopupMenuItem(
                  value: _openPath,
                  child: _MenuRow(
                    icon: Icons.open_in_new_rounded,
                    label: context.ispectL10n.openPath,
                  ),
                ),
              PopupMenuItem(
                value: _copyPathToClipboard,
                child: _MenuRow(
                  icon: Icons.copy_rounded,
                  label: context.ispectL10n.copyPath,
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: _showClearAllDialog,
                child: _MenuRow(
                  icon: Icons.delete_outline_rounded,
                  label: context.ispectL10n.clearAllSessions,
                  color: context.appTheme.colorScheme.error,
                ),
              ),
            ],
          ),
      ],
    ),
    body: _isLoading
        ? const Center(child: CircularProgressIndicator.adaptive())
        : ISpectPageWidth(child: _buildSessions(_launchEnds?.lastLaunch)),
  );

  Widget _buildSessions(LaunchEnd? lastLaunch) {
    final tile = lastLaunch == null
        ? null
        : LastLaunchTile(
            end: lastLaunch,
            isOpening: _isOpeningLastLaunch,
            onTap: widget.history == null || lastLaunch.launchId == null
                ? null
                : () => _openLastLaunch(lastLaunch),
          );

    if (_loadFailed || _dates.isEmpty) {
      final state = _loadFailed
          ? _SessionsLoadError(onRetry: _retryLoad)
          : const EmptyLogsWidget(reason: EmptyLogsReason.noSessions);
      if (tile == null) return state;
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(12),
            sliver: SliverToBoxAdapter(child: tile),
          ),
          SliverFillRemaining(hasScrollBody: false, child: state),
        ],
      );
    }

    final header = tile == null ? 0 : 1;
    return SuperListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: _dates.length + header,
      separatorBuilder: (_, _) => const Gap(8),
      itemBuilder: (context, index) {
        if (tile != null && index == 0) return tile;
        final session = _dates[index - header];
        return _SessionListTile(
          key: ObjectKey(session),
          session: session,
          history: widget.history!,
          isOpening: _openingDate == session,
          onTap: () => _openDay(session),
        );
      },
    );
  }

  Future<void> _openLastLaunch(LaunchEnd end) async {
    final history = widget.history;
    if (history == null || _isOpening) return;
    setState(() => _isOpeningLastLaunch = true);

    final List<ISpectLogData> logs;
    try {
      logs = await history.logsOfLaunch(end);
    } on Exception catch (error, stackTrace) {
      ISpect.logger.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'Failed to load the logs of the last launch',
      );
      _showOpenDayErrorToast();
      return;
    } finally {
      if (mounted) setState(() => _isOpeningLastLaunch = false);
    }
    if (!mounted) return;

    if (logs.isEmpty) {
      unawaited(
        ISpectToaster.showInfoToast(
          context,
          title: context.ispectL10n.launchLogsMissing,
        ),
      );
      return;
    }
    final startedAt = end.startedAt ?? end.endedAt;
    await SessionLogsScreen(
      logs: logs,
      sessionDate: startedAt,
      appBarTitle:
          '${startedAt.toFormattedString()} · ${startedAt.toTimeString()}',
      onShare: context.iSpect.options.onShare,
      metadataProvider: context.iSpect.options.metadataProvider,
    ).push(context);
  }

  Future<void> _showClearAllDialog() async {
    if (_isOpening) return;
    await showISpectDialog<void>(
      context,
      builder: (context) => ISpectAlertDialog(
        title: Text(context.ispectL10n.clearAllSessions),
        content: Text(context.ispectL10n.confirmClearAllDailySessions),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.ispectL10n.cancel),
          ),
          TextButton(
            onPressed: () async {
              try {
                await widget.history?.clearAllFileStorage();
              } on Exception catch (error, stackTrace) {
                ISpect.logger.handle(
                  exception: error,
                  stackTrace: stackTrace,
                  message: 'Failed to clear daily sessions',
                );
                if (context.mounted) Navigator.of(context).pop();
                _showClearErrorToast();
                return;
              }
              await _launchEnds?.clear();
              if (context.mounted) {
                Navigator.of(context).pop();
                await _loadSessions(isRefreshing: true);
              }
            },
            style: TextButton.styleFrom(
              foregroundColor: context.appTheme.colorScheme.error,
            ),
            child: Text(context.ispectL10n.clearAllSessions),
          ),
        ],
      ),
    );
  }

  Future<void> _openDay(DateTime date) async {
    final history = widget.history;
    if (history == null || _isOpening) return;
    setState(() => _openingDate = date);

    final List<ISpectLogData> logs;
    try {
      logs = await history.getLogsByDate(date);
    } on Exception catch (error, stackTrace) {
      ISpect.logger.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'Failed to load session logs',
      );
      _showOpenDayErrorToast();
      return;
    } finally {
      if (mounted) setState(() => _openingDate = null);
    }
    if (!mounted) return;

    final launches = LaunchLogs.groupByLaunch(logs);
    final ends = _launchEnds?.byLaunchId ?? const <String, LaunchEnd>{};
    if (launches.length > 1 ||
        launches.any((launch) => ends.containsKey(launch.id))) {
      await DayLaunchesScreen(
        date: date,
        dayLogs: logs,
        launches: launches,
        ends: ends,
      ).push(context);
      return;
    }
    await SessionLogsScreen(
      logs: logs,
      sessionDate: date,
      onShare: context.iSpect.options.onShare,
      metadataProvider: context.iSpect.options.metadataProvider,
    ).push(context);
  }

  void _showOpenDayErrorToast() {
    if (!mounted) return;
    ISpectToaster.showErrorToast(
      context,
      title: context.ispectL10n.error,
      message: context.ispectL10n.sessionLogsLoadFailed,
    );
  }

  void _showClearErrorToast() {
    if (!mounted) return;
    ISpectToaster.showErrorToast(
      context,
      title: context.ispectL10n.error,
      message: context.ispectL10n.dailySessionsClearFailed,
    );
  }
}

class _SessionsLoadError extends StatelessWidget {
  const _SessionsLoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ISpectEmptyView(
    icon: Icons.error_outline_rounded,
    title: context.ispectL10n.dailySessionsLoadFailed,
    isError: true,
    action: OutlinedButton(
      onPressed: onRetry,
      child: Text(context.ispectL10n.retry),
    ),
  );
}

class _SessionListTile extends StatefulWidget {
  const _SessionListTile({
    required this.session,
    required this.history,
    required this.isOpening,
    required this.onTap,
    super.key,
  });

  final DateTime session;
  final FileLogHistory history;
  final bool isOpening;
  final VoidCallback onTap;

  @override
  State<_SessionListTile> createState() => _SessionListTileState();
}

class _SessionListTileState extends State<_SessionListTile> {
  int? _fileSize;
  bool _fileSizeFailed = false;

  @override
  void initState() {
    super.initState();
    _fetchFileSize();
  }

  Future<void> _fetchFileSize() async {
    try {
      final size = await widget.history.getDateFileSize(widget.session);
      if (mounted) {
        setState(() {
          _fileSize = size;
        });
      }
    } on Exception catch (error, stackTrace) {
      ISpect.logger.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'Failed to read a daily session file size',
      );
      if (mounted) setState(() => _fileSizeFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) => ISpectNavRow(
    title: sessionDayTitle(context, widget.session),
    subtitle: switch (_fileSize) {
      final size? => Text(formatBytes(size)),
      null when _fileSizeFailed => null,
      null => Text('${context.ispectL10n.loading}...'),
    },
    isLoading: widget.isOpening,
    onTap: widget.onTap,
  );
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 18, color: color),
      const Gap(12),
      Flexible(
        child: Text(
          label,
          style: color == null ? null : TextStyle(color: color),
        ),
      ),
    ],
  );
}
