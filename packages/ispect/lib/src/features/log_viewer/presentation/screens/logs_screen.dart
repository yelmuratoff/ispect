import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/controllers/logger_notifier.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/screen_size.dart';
import 'package:ispect/src/common/widgets/adaptive_sheet.dart';
import 'package:ispect/src/common/widgets/ispect_alert_dialog.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/domain/models/file_processing_result.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/daily_sessions.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/error_summary_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/navigation_flow.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_viewer_dialogs.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/logs_builder.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/logs_viewer_body.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/onboarding_dialog.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/settings/settings_bottom_sheet.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/share_all_logs_sheet.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/share_steps_sheet.dart';
import 'package:ispect/src/features/log_viewer/services/file_processing_service.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/session_responses_screen.dart';
import 'package:ispect/src/features/network_rules/services/session_responses.dart';
import 'package:ispect/src/features/tools/presentation/screens/tools_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Screen for browsing, searching, and filtering application logs.
class LogsScreen extends StatefulWidget {
  const LogsScreen({
    required this.options,
    super.key,
    this.appBarTitle,
    this.controller,
    this.logs,
    this.onClearHistory,
    this.initialLog,
  });

  /// The entry to show when the screen opens.
  final ISpectLogData? initialLog;
  final String? appBarTitle;
  final ISpectOptions options;
  final ISpectViewController? controller;
  final List<ISpectLogData>? logs;
  final VoidCallback? onClearHistory;

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  final _searchFocusNode = FocusNode();
  final _logsScrollController = ScrollController();
  late final ISpectViewController _logsViewController;
  static const _fileService = FileProcessingService();

  // Bridges controller settings to the global scope so feature-toggle flips
  // reach the inspector panel without waiting for a logs-screen rebuild.
  ISpectScopeModel? _scope;
  bool _scopeBootstrapped = false;
  bool _ownController = false;

  @override
  void initState() {
    super.initState();
    _ownController = widget.controller == null;
    _logsViewController =
        widget.controller ??
        ISpectViewController(
          initialSettings: widget.options.initialSettings,
          onSettingsChanged: _handleSettingsChanged,
        );
    _logsViewController.addListener(_mirrorSettingsToScope);
    if (widget.initialLog case final log?) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showLog(log));
    }
  }

  void _showLog(ISpectLogData log) {
    if (!mounted) return;
    final screenSize = context.screenSize;
    if (screenSize.isDesktop) {
      _logsViewController.selectAndFollowDetail(log);
    } else if (!screenSize.isPhone) {
      _logsViewController.activeData = log;
    } else {
      LogDetailView(
        activeData: log,
        onShowRelated: _logsViewController.searchByCorrelationId,
      ).push(context);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = ISpect.read(context);
    if (identical(_scope, scope)) return;
    _scope = scope;
    if (!_scopeBootstrapped && _ownController) {
      _scopeBootstrapped = true;
      _logsViewController.updateSettings(scope.settings);
    }
    _mirrorSettingsToScope();
  }

  void _handleSettingsChanged(ISpectSettingsState settings) {
    _scope?.settings = settings;
    widget.options.onSettingsChanged?.call(settings);
  }

  void _mirrorSettingsToScope() {
    final next = _logsViewController.settings;
    final scope = _scope;
    if (scope == null) return;
    if (scope.settings != next) {
      scope.settings = next;
    }
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    _logsViewController.removeListener(_mirrorSettingsToScope);
    if (_ownController) {
      _logsViewController.dispose();
    }
    _logsScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ISpectThemeScope(child: Builder(builder: _buildScaffold));

  Widget _buildScaffold(BuildContext context) {
    final iSpect = ISpect.read(context);
    Widget buildViewer(List<ISpectLogData> data) => LogsViewerBody(
      logsData: data,
      controller: _logsViewController,
      iSpectTheme: iSpect,
      searchFocusNode: _searchFocusNode,
      logsScrollController: _logsScrollController,
      appBarTitle: widget.appBarTitle,
      onShareTap: () => _shareAllLogs(context),
      shareTooltip: _canShare(context)
          ? context.ispectL10n.shareLogsFile
          : context.ispectL10n.exportLogs,
      onShareStepsTap: (steps) => ISpectShareStepsBottomSheet(
        steps: steps,
        onShare: widget.options.onShare,
      ).show(context),
      shareStepsTooltip: _canShare(context)
          ? context.ispectL10n.share
          : context.ispectL10n.export,
      onMoreTap: () => _openLogsSettings(context),
    );

    return Scaffold(
      backgroundColor: context.ispectThemeBackground,
      body: switch (widget.logs) {
        final logs? => buildViewer(logs),
        null => ISpectLogsBuilder(
          logger: ISpect.logger,
          controller: _logsViewController,
          builder: (_, data) => buildViewer(data),
        ),
      },
    );
  }

  Future<void> _openLogsSettings(BuildContext context) async {
    final logger = ISpectLoggerNotifier(ISpect.logger);
    try {
      await ISpectSettingsBottomSheet(
        logger: logger,
        controller: _logsViewController,
        actions: _buildSettingsActions(context),
      ).show(context);
    } finally {
      logger.dispose();
    }
  }

  List<ISpectActionItem> _buildSettingsActions(BuildContext context) => [
    _buildErrorSummaryAction(context),
    _buildToolsAction(),
    if (widget.logs case final logs? when canRepeatResponses(logs))
      _buildSessionResponsesAction(logs),
    _buildShareLogsAction(context),
    if (widget.options.observer case final ISpectNavigatorObserver observer)
      _buildNavigationFlowAction(observer),
    if (ISpect.logger.fileLogHistory != null) _buildDailySessionsAction(),
    _buildImportLogsAction(context),
    _buildClearHistoryAction(context),
    ...widget.options.actionItems,
    _buildTipsAction(context),
  ];

  Future<void> _confirmClearHistory(BuildContext context) async {
    final l10n = context.ispectL10n;
    final confirmed = await showISpectDialog<bool>(
      context,
      builder: (dialogContext) => ISpectAlertDialog(
        title: Text(l10n.clearHistoryConfirmTitle),
        content: Text(l10n.clearHistoryConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: dialogContext.appTheme.colorScheme.error,
            ),
            child: Text(l10n.clearHistory),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _logsViewController.clearLogsHistory(
      widget.onClearHistory ?? ISpect.logger.clearHistory,
    );
  }

  Future<void> _shareAllLogs(BuildContext context) =>
      ISpectShareAllLogsBottomSheet(
        logs: widget.logs,
        onShare: widget.options.onShare,
        metadataProvider: widget.options.metadataProvider,
      ).show(context);

  ISpectActionItem _buildClearHistoryAction(BuildContext context) =>
      ISpectActionItem(
        onTap: (_) => _confirmClearHistory(context),
        title: context.ispectL10n.clearHistory,
        icon: Icons.delete_outline,
        description: context.ispectL10n.clearHistoryDesc,
      );

  bool _canShare(BuildContext context) =>
      (widget.options.onShare ?? ISpect.read(context).options.onShare) != null;

  ISpectActionItem _buildShareLogsAction(BuildContext context) {
    final l10n = context.ispectL10n;
    final canShare = _canShare(context);
    return ISpectActionItem(
      onTap: (_) => _shareAllLogs(context),
      title: canShare ? l10n.shareLogsFile : l10n.exportLogs,
      icon: Icons.share_rounded,
      description: canShare ? l10n.shareLogsFileDesc : l10n.exportLogsDesc,
    );
  }

  ISpectActionItem _buildNavigationFlowAction(
    ISpectNavigatorObserver observer,
  ) => ISpectActionItem(
    title: context.ispectL10n.navigationFlow,
    icon: Icons.route_rounded,
    description: context.ispectL10n.navigationFlowDesc,
    onTap: (context) =>
        ISpectNavigationFlowScreen(observer: observer).push(context),
  );

  ISpectActionItem _buildErrorSummaryAction(BuildContext context) =>
      ISpectActionItem(
        title: context.ispectL10n.errorSummary,
        icon: Icons.error_outline_rounded,
        description: context.ispectL10n.errorSummaryDesc,
        onTap: (context) => ErrorSummaryScreen(logs: widget.logs).push(context),
      );

  ISpectActionItem _buildToolsAction() => ISpectActionItem(
    title: context.ispectL10n.tools,
    icon: Icons.tune_rounded,
    description: context.ispectL10n.toolsDesc,
    onTap: (context) => Navigator.of(
      context,
    ).push(ToolsScreen.route(model: ISpect.read(this.context))),
  );

  ISpectActionItem _buildSessionResponsesAction(List<ISpectLogData> logs) =>
      ISpectActionItem(
        title: context.ispectL10n.sessionResponses,
        icon: Icons.replay_rounded,
        description: context.ispectL10n.sessionResponsesHint,
        onTap: (_) => SessionResponsesScreen.open(context, logs: logs),
      );

  ISpectActionItem _buildDailySessionsAction() => ISpectActionItem(
    title: context.ispectL10n.dailySessions,
    icon: Icons.history_rounded,
    description: context.ispectL10n.dailySessionsDesc,
    onTap: (context) => DailySessionsScreen(
      history: ISpect.logger.fileLogHistory,
    ).push(context),
  );

  ISpectActionItem _buildImportLogsAction(BuildContext context) =>
      ISpectActionItem(
        title: context.ispectL10n.importLogs,
        icon: Icons.file_open_outlined,
        description: context.ispectL10n.importLogsDesc,
        onTap: (_) => _handleImportLogsTap(context),
      );

  ISpectActionItem _buildTipsAction(BuildContext context) => ISpectActionItem(
    title: context.ispectL10n.tips,
    icon: Icons.tips_and_updates_outlined,
    onTap: (_) => ISpectOnboardingDialog.show(
      context,
      hasNavigationFlow: widget.options.observer is ISpectNavigatorObserver,
    ),
  );

  Future<void> _handleImportLogsTap(BuildContext context) async {
    if (!context.mounted) return;
    final loader = widget.options.onLoadLogContent;
    if (loader == null) {
      _showPasteDialog(context);
      return;
    }

    final choice = await showISpectDialog<LogSourceChoice>(
      context,
      builder: (_) => const LogSourceDialog(),
    );

    if (!context.mounted || choice == null) return;

    switch (choice) {
      case LogSourceChoice.external:
        await _loadContentFromCallback();
      case LogSourceChoice.paste:
        _showPasteDialog(context);
    }
  }

  void _showPasteDialog(BuildContext context) {
    if (!context.mounted) return;
    showISpectDialog<void>(
      context,
      builder: (_) =>
          PasteContentDialog(onContentProcessed: _processPastedContent),
    );
  }

  Future<void> _processPastedContent(String content) async {
    await _handleRawContent(content);
  }

  Future<void> _loadContentFromCallback() async {
    final loader = widget.options.onLoadLogContent;
    if (loader == null) {
      return;
    }

    String? content;
    try {
      content = await loader(context);
    } catch (error, stackTrace) {
      ISpect.logger.handle(exception: error, stackTrace: stackTrace);
      if (!mounted) {
        return;
      }
      _showContentProcessingError(context.ispectL10n.failedToLoadLogContent);
      return;
    }

    if (!mounted || content == null) {
      return;
    }

    await _handleRawContent(content);
  }

  Future<void> _handleRawContent(String content) async {
    final result = await _fileService.processPastedContentAsync(content);

    if (!mounted) {
      return;
    }

    switch (result) {
      case final FileProcessingSuccess success when success.isSession:
        _openSession(success.content);
      case final FileProcessingSuccess success:
        JsonScreen(
          data: success.viewerData,
          resourceLimits: success.resourceLimits,
          processingPolicy: success.processingPolicy,
        ).push(context);
      case FileProcessingFailure(:final error):
        _showContentProcessingError(_localizedProcessingError(error));
    }
  }

  void _openSession(String content) {
    final model = ISpect.read(context);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ISpectScopeController(
          model: model,
          child: ISpectSessionScreen(content: content, options: widget.options),
        ),
        settings: const RouteSettings(name: 'ISpect Session Screen'),
      ),
    );
  }

  String _localizedProcessingError(FileProcessingError error) =>
      switch (error) {
        FileProcessingError.emptyContent =>
          context.ispectL10n.contentEmptyError,
        FileProcessingError.exceedsSafeLimits =>
          context.ispectL10n.contentExceedsSafeLimitsError,
      };

  void _showContentProcessingError(String? error) {
    if (!mounted) return;
    ISpectToaster.showErrorToast(
      context,
      title: context.ispectL10n.contentProcessingError,
      message: error ?? context.ispectL10n.unknownContentProcessingError,
    );
  }
}
