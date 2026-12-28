import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/extensions/datetime.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:material_ui/material_ui.dart';

String sessionDayTitle(BuildContext context, DateTime date) => date.isToday
    ? '📅 ${context.ispectL10n.current}: ${date.toFormattedString()}'
    : date.toFormattedString();

/// Browses an independent, immutable set of logs (a file-history session or a
/// caller-supplied list) using the same viewer as the live logs screen.
///
/// Unlike [LogsScreen], this screen does not observe [ISpect.logger]; it
/// renders whatever [logs] / session it resolves once.
class SessionLogsScreen extends StatefulWidget {
  const SessionLogsScreen({
    this.logs,
    super.key,
    this.appBarTitle,
    this.sessionPath,
    this.sessionDate,
    this.onShare,
    this.metadataProvider,
    this.initialLog,
  });

  /// The entry of [logs] to show when the screen opens.
  final ISpectLogData? initialLog;
  final String? appBarTitle;
  final List<ISpectLogData>? logs;
  final String? sessionPath;
  final DateTime? sessionDate;
  final ISpectShareCallback? onShare;
  final ISpectMetadataProvider? metadataProvider;

  Future<void> push(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => this,
      settings: RouteSettings(
        name: 'ISpect Session Logs Screen',
        arguments: sessionDate != null
            ? {'date': sessionDate!.toIso8601String()}
            : null,
      ),
    ),
  );

  @override
  State<SessionLogsScreen> createState() => _SessionLogsScreenState();
}

class _SessionLogsScreenState extends State<SessionLogsScreen> {
  List<ISpectLogData> _logs = const [];

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  @override
  Widget build(BuildContext context) {
    final scope = ISpect.read(context);
    return LogsScreen(
      options: scope.options.copyWith(
        onShare: widget.onShare,
        metadataProvider: widget.metadataProvider,
      ),
      appBarTitle: _resolveTitle(context, scope),
      logs: _logs,
      initialLog: widget.initialLog,
      onClearHistory: _clearLogs,
    );
  }

  String? _resolveTitle(BuildContext context, ISpectScopeModel scope) {
    if (widget.appBarTitle != null) return widget.appBarTitle;
    final date = widget.sessionDate;
    if (date != null) return sessionDayTitle(context, date);
    return scope.theme.pageTitle;
  }

  void _clearLogs() => setState(() => _logs = const []);

  Future<void> _loadLogs() async {
    List<ISpectLogData>? logs;
    try {
      if (widget.logs != null) {
        logs = widget.logs;
      } else if (widget.sessionPath != null) {
        final fileLogHistory = ISpect.logger.fileLogHistory;
        logs = await fileLogHistory?.getLogsBySession(widget.sessionPath!);
      } else if (widget.sessionDate != null) {
        final fileLogHistory = ISpect.logger.fileLogHistory;
        logs = await fileLogHistory?.getLogsByDate(widget.sessionDate!);
      }
    } on Exception catch (error, stackTrace) {
      ISpect.logger.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'Failed to load session logs',
      );
      if (!mounted) return;
      await ISpectToaster.showErrorToast(
        context,
        title: context.ispectL10n.error,
        message: context.ispectL10n.sessionLogsLoadFailed,
      );
      return;
    }
    if (!mounted) return;
    setState(() => _logs = List<ISpectLogData>.unmodifiable(logs ?? const []));
  }
}
