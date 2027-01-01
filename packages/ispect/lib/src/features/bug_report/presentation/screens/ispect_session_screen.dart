import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/json_input_preflight.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_empty_view.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_page_width.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/session_report_view.dart';
import 'package:ispect/src/features/bug_report/services/session_file_loader.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/session_logs_screen.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/session_responses_screen.dart';
import 'package:ispect/src/features/network_rules/services/session_responses.dart';
import 'package:ispect/src/features/replay/replay_player.dart';
import 'package:material_ui/material_ui.dart';

/// Opens a session file: its bug report first when it has one, otherwise its
/// logs. Place it below an [ISpectScopeController] and a `MaterialApp` that
/// registers [ISpectLocalization.localizationDelegates].
///
/// Shows nothing when ISpect is disabled.
final class ISpectSessionScreen extends StatefulWidget {
  const ISpectSessionScreen({
    required this.content,
    this.options = const ISpectOptions(),
    super.key,
  });

  /// The JSON text of the session file.
  final String content;

  /// Callbacks the log viewer offers, such as sharing.
  final ISpectOptions options;

  @override
  State<ISpectSessionScreen> createState() => _ISpectSessionScreenState();
}

class _ISpectSessionScreenState extends State<ISpectSessionScreen> {
  SessionFile? _file;
  Map<String, ISpectLogData> _logsById = const {};
  FormatException? _error;
  bool _canRepeatResponses = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    if (kISpectEnabled) _load();
  }

  @override
  void didUpdateWidget(ISpectSessionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!kISpectEnabled || oldWidget.content == widget.content) return;
    _file = null;
    _error = null;
    _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    SessionFile? file;
    FormatException? error;
    try {
      file = await loadSessionFile(widget.content);
    } on FormatException catch (caught) {
      error = caught;
    } on Object {
      error = const FormatException('The session could not be read');
    }
    if (!mounted || generation != _generation) return;
    setState(() {
      _file = file;
      _error = error;
      _canRepeatResponses = canRepeatResponses(file?.logs ?? const []);
      _logsById = {
        for (final log in file?.logs ?? const <ISpectLogData>[]) log.id: log,
      };
    });
  }

  Future<void> _openLogs([ISpectLogData? entry]) {
    final model = ISpect.read(context);
    final logs = _file?.logs ?? const <ISpectLogData>[];
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ISpectScopeController(
          model: model,
          child: SessionLogsScreen(
            logs: logs,
            initialLog: entry,
            onShare: widget.options.onShare,
            metadataProvider: widget.options.metadataProvider,
          ),
        ),
        settings: const RouteSettings(name: 'ISpect Session Logs Screen'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!kISpectEnabled) return const SizedBox.shrink();
    return ISpectThemeScope(child: Builder(builder: _buildContent));
  }

  Widget _buildMessage({
    required IconData icon,
    required String title,
    bool isError = false,
  }) => Center(
    child: SingleChildScrollView(
      child: ISpectEmptyView(icon: icon, title: title, isError: isError),
    ),
  );

  Widget _buildContent(BuildContext context) {
    final l10n = context.ispectL10n;
    if (_error case final error?) {
      return _buildScaffold(
        context,
        title: l10n.sessionFile,
        body: _buildMessage(
          icon: Icons.error_outline_rounded,
          isError: true,
          title: error is JsonInputLimitException
              ? l10n.contentExceedsSafeLimitsError
              : l10n.sessionInvalid,
        ),
      );
    }
    final file = _file;
    if (file == null) {
      return _buildScaffold(
        context,
        title: l10n.sessionFile,
        body: Center(
          child: CircularProgressIndicator(semanticsLabel: l10n.sessionLoading),
        ),
      );
    }

    final notes = [
      if (file.skippedEntries > 0)
        l10n.sessionSkippedEntries(file.skippedEntries),
      if (file.isTruncated) l10n.sessionTruncated,
      if (file.skippedImages > 0) l10n.sessionSkippedImages(file.skippedImages),
      if (file.isReportUnreadable) l10n.sessionReportUnreadable,
    ];
    final note = notes.isEmpty ? null : _SessionNote(lines: notes);

    if (file.report case final report?) {
      return _buildScaffold(
        context,
        title: l10n.sessionReport,
        maxWidth: report.frames.isEmpty
            ? ISpectConstants.pageMaxWidth
            : replayContentMaxWidth,
        body: SessionReportView(
          file: file,
          report: report,
          logsById: _logsById,
          onOpenLog: _openLogs,
          note: note,
        ),
        bottom: file.logs.isEmpty
            ? null
            : _SessionActions(
                onOpenLogs: _openLogs,
                onRepeatResponses: _canRepeatResponses
                    ? () =>
                          SessionResponsesScreen.open(context, logs: file.logs)
                    : null,
              ),
      );
    }

    if (file.logs.isEmpty) {
      return _buildScaffold(
        context,
        title: l10n.sessionFile,
        body: Column(
          children: [
            if (note != null)
              Padding(padding: const EdgeInsets.all(12), child: note),
            Expanded(
              child: _buildMessage(
                icon: Icons.inbox_outlined,
                title: l10n.sessionEmpty,
              ),
            ),
          ],
        ),
      );
    }

    final viewer = SessionLogsScreen(
      logs: file.logs,
      onShare: widget.options.onShare,
      metadataProvider: widget.options.metadataProvider,
    );
    if (note == null) return viewer;
    return ColoredBox(
      color:
          context.ispectThemeBackground ??
          context.appTheme.scaffoldBackgroundColor,
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Padding(padding: const EdgeInsets.all(12), child: note),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: viewer,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScaffold(
    BuildContext context, {
    required String title,
    required Widget body,
    Widget? bottom,
    double maxWidth = ISpectConstants.pageMaxWidth,
  }) => Scaffold(
    backgroundColor: context.ispectThemeBackground,
    appBar: ISpectFlatAppBar(
      title: ISpectAppBarTitle(child: Text(title)),
      leading: Navigator.canPop(context)
          ? const ISpectAppBarBackButton()
          : null,
    ),
    body: SafeArea(
      child: ISpectPageWidth(
        maxWidth: maxWidth,
        child: Column(
          children: [
            Expanded(child: body),
            ?bottom,
          ],
        ),
      ),
    ),
  );
}

class _SessionActions extends StatelessWidget {
  const _SessionActions({
    required this.onOpenLogs,
    required this.onRepeatResponses,
  });

  final VoidCallback onOpenLogs;
  final VoidCallback? onRepeatResponses;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          identifier: 'ispect-session-open-logs',
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: Size.fromHeight(context.ispectMinButtonSize.height),
            ),
            onPressed: onOpenLogs,
            icon: const Icon(Icons.list_alt_rounded),
            label: Text(context.ispectL10n.sessionOpenLogs),
          ),
        ),
        if (onRepeatResponses != null) ...[
          const Gap(4),
          Semantics(
            identifier: 'ispect-session-repeat-responses',
            child: TextButton.icon(
              style: TextButton.styleFrom(
                minimumSize: context.ispectMinButtonSize,
              ),
              onPressed: onRepeatResponses,
              icon: const Icon(Icons.replay_rounded),
              label: Text(context.ispectL10n.sessionResponses),
            ),
          ),
        ],
      ],
    ),
  );
}

class _SessionNote extends StatelessWidget {
  const _SessionNote({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final color = context.appTheme.textColor;
    return Semantics(
      identifier: 'ispect-session-note',
      container: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: color),
          const Gap(8),
          Expanded(
            child: Text(
              lines.join('\n'),
              style: TextStyle(fontSize: ISpectFontSize.body, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
