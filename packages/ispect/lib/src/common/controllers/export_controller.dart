import 'dart:async';
import 'dart:convert';

import 'package:ispect/src/common/models/export_format.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/utils/logs_file/logs_file.dart';
import 'package:ispect/src/common/utils/resource_limits.dart';
import 'package:ispect/src/common/utils/safe_diagnostic_snapshot.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations.dart';
import 'package:ispect/src/core/res/ispect_callbacks.dart';
import 'package:ispect/src/ispect.dart';
import 'package:ispectify/ispectify.dart';
import 'package:material_ui/material_ui.dart';

/// Current state of an export operation.
enum ExportState { idle, exporting, done, error }

/// ViewModel for the unified export sheet.
///
/// Holds selected format, redaction preference, and async operation state.
/// All export logic lives here - the UI is purely declarative.
class ExportController extends ChangeNotifier {
  ExportController({
    required this.availableFormats,
    this.onShare,
    DiagnosticResourceLimits? resourceLimits,
    Duration feedbackDuration = const Duration(seconds: 2),
  }) : _selectedFormat = availableFormats.first,
       _feedbackDuration = feedbackDuration,
       _resourceLimits = resourceLimits ?? ISpectResourceLimits.current {
    _resourceLimits.validate();
  }

  // ── Configuration (immutable after construction) ──────────────────────

  final List<ExportFormat> availableFormats;
  final ISpectShareCallback? onShare;
  final DiagnosticResourceLimits _resourceLimits;
  final Duration _feedbackDuration;
  bool _isDisposed = false;

  bool get canShare => onShare != null;

  // ── Mutable state ─────────────────────────────────────────────────────

  ExportFormat _selectedFormat;
  ExportFormat get selectedFormat => _selectedFormat;

  ExportState _state = ExportState.idle;
  ExportState get state => _state;

  String _resultPath = '';
  String get resultPath => _resultPath;

  // ── State mutations ───────────────────────────────────────────────────

  void selectFormat(ExportFormat format) {
    if (_selectedFormat == format) return;
    _selectedFormat = format;
    notifyListeners();
  }

  // ── Export actions ────────────────────────────────────────────────────

  /// Shares the content via the platform share dialog.
  ///
  /// Requires [onShare] to be configured. Returns [ExportState.error] when
  /// building or sharing failed, so the caller can surface it.
  Future<ExportState> share(ExportContentBuilder contentBuilder) async {
    final shareCallback = onShare;
    if (shareCallback == null) return _state;
    return _run(ExportAction.share, contentBuilder, (content, format) async {
      await LogsFileFactory.shareFile(
        content,
        fileName: _fileName,
        fileType: format.extension,
        onShare: shareCallback,
      );
    });
  }

  /// Downloads the content to device storage.
  ///
  /// On web triggers a browser download; on native saves to the logs
  /// directory and stores the path in [resultPath]. Returns
  /// [ExportState.error] when building or saving failed, so the caller can
  /// surface it.
  Future<ExportState> download(ExportContentBuilder contentBuilder) =>
      _run(ExportAction.download, contentBuilder, (content, format) async {
        _resultPath = await LogsFileFactory.saveToDevice(
          content,
          fileName: _fileName,
          fileType: format.extension,
        );
      });

  /// Copies the content to the system clipboard.
  ///
  /// [messenger] receives the copied or clipboard-failure toast once the
  /// clipboard write settles. Returns [ExportState.error] when building the
  /// content failed, so the caller can surface it.
  Future<ExportState> copy(
    ExportContentBuilder contentBuilder, {
    ScaffoldMessengerState? messenger,
    ISpectGeneratedLocalization? l10n,
  }) => _run(ExportAction.copy, contentBuilder, (content, _) async {
    copyClipboard(
      null,
      value: content,
      showValue: false,
      resourceLimits: _resourceLimits,
      messenger: messenger,
      l10n: l10n,
    );
  });

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  // ── Internals ─────────────────────────────────────────────────────────

  String get _fileName =>
      'ispect_export_${DateTime.now().millisecondsSinceEpoch}';

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  Future<ExportState> _run(
    ExportAction action,
    ExportContentBuilder contentBuilder,
    Future<void> Function(String content, ExportFormat format) execute,
  ) async {
    if (_state == ExportState.exporting) return _state;
    final format = _selectedFormat;
    _state = ExportState.exporting;
    _notify();
    // Yield to let the UI rebuild and show loading indicator.
    await Future<void>.delayed(Duration.zero);
    try {
      final builtContent = await contentBuilder(format, action: action);
      final content = _boundContent(builtContent, format);
      if (content.isEmpty) {
        _state = ExportState.idle;
        _notify();
        return _state;
      }
      await execute(content, format);
      _state = ExportState.done;
    } catch (e, st) {
      final safeError = _safeFailureText(e);
      final safeStack = _safeFailureText(st);
      ISpect.logger.error(
        'Export failed: $safeError',
        stackTrace: StackTrace.fromString(safeStack),
      );
      _state = ExportState.error;
    }
    final outcome = _state;
    _notify();
    unawaited(_resetAfterFeedback());
    return outcome;
  }

  // Reset to idle after a short delay so the UI can show feedback.
  Future<void> _resetAfterFeedback() async {
    await Future<void>.delayed(_feedbackDuration);
    if (_state != ExportState.exporting) {
      _state = ExportState.idle;
      _notify();
    }
  }

  String _safeFailureText(Object value) {
    try {
      final bounded = ISpectSafeDiagnosticSnapshot.boundedValue(
        value,
        redactor: ISpectRedaction.service,
        resourceLimits: _resourceLimits,
      );
      return switch (bounded) {
        null => defaultPlaceholder,
        final String text => text,
        final bool value => value.toString(),
        final num value => value.toString(),
        _ => jsonEncode(bounded),
      };
    } on Object {
      return defaultPlaceholder;
    }
  }

  String _boundContent(String value, ExportFormat format) {
    if (LogExportOutput.utf8Length(
          value,
          limit: _resourceLimits.maxExportDocumentBytes,
        ) <=
        _resourceLimits.maxExportDocumentBytes) {
      return value;
    }
    return switch (format) {
      ExportFormat.json =>
        '{"message":"${LogExportOutput.truncatedMarker}",'
            '"export-error":"${LogExportOutput.truncatedMarker}"}',
      ExportFormat.csv => 'message\n"${LogExportOutput.truncatedMarker}"\n',
      ExportFormat.markdown =>
        '````text\n${LogExportOutput.truncatedMarker}\n````\n',
      ExportFormat.text => LogExportOutput.truncatedMarker,
      ExportFormat.har =>
        '{"log":{"version":"1.2",'
            '"creator":{"name":"ISpect","version":"8"},'
            '"entries":[],'
            '"comment":"${LogExportOutput.truncatedMarker}"}}',
    };
  }
}
