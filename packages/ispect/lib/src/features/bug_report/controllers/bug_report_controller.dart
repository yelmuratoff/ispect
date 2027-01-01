import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/network_transaction_service.dart';
import 'package:ispect/src/common/utils/resource_limits.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/bug_report/controllers/marked_moments.dart';
import 'package:ispect/src/features/bug_report/controllers/unsent_reports.dart';
import 'package:ispect/src/features/bug_report/services/bug_report_markdown.dart';
import 'package:ispect/src/features/bug_report/services/report_error_code.dart';
import 'package:ispect/src/features/bug_report/services/report_failed_requests.dart';
import 'package:ispect/src/features/replay/screen_recorder.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';

/// How far back from its opening a bug report reaches.
enum BugReportWindow {
  oneMinute(Duration(minutes: 1)),
  fiveMinutes(Duration(minutes: 5)),
  fifteenMinutes(Duration(minutes: 15)),
  session(null);

  const BugReportWindow(this.duration);

  final Duration? duration;

  BugReportWindow? get longer =>
      index + 1 < values.length ? values[index + 1] : null;
}

enum BugReportOutcome {
  busy,
  missingText,
  missingField,
  failed,
  shared,
  saved,
  sent,
  notSent,
  kept,
  notKept,
  copied,
}

enum BugReportMetadataState { notConfigured, loading, ready, failed }

/// Whether the screen that was open has a picture to add.
enum ScreenshotState { capturing, available, unavailable }

/// What a report would hold for the chosen window.
@immutable
final class BugReportContents {
  const BugReportContents({
    this.logs = const [],
    this.source = const [],
    this.steps = const [],
    this.requests = 0,
    this.errors = 0,
    this.from,
    this.frames = const [],
    this.replayDuration = Duration.zero,
  });

  final List<ISpectLogData> logs;

  /// The logs of the whole launch that [logs] were taken from.
  final List<ISpectLogData> source;
  final List<SessionStep> steps;
  final int requests;
  final int errors;
  final DateTime? from;
  final List<ISpectReplayFrame> frames;

  /// The time between the earliest and the latest of [frames].
  final Duration replayDuration;
}

typedef BugReportShare =
    Future<void> Function(
      String content, {
      required String fileName,
      required ISpectShareCallback onShare,
    });

typedef BugReportSave =
    Future<String> Function(String content, {required String fileName});

/// The logs that are still stored of a launch.
typedef BugReportLaunchLogs =
    Future<List<ISpectLogData>> Function(LaunchEnd end);

/// What a report about an earlier launch is written from.
typedef _LaunchSource = ({
  List<ISpectLogData> logs,
  DateTime until,
  SessionStep? about,
  String? errorCode,
  bool hasLogs,
});

typedef _Ticket = ({
  String title,
  String? markdown,
  ISpectBugReport? report,
  List<ISpectFailedRequest> failedRequests,
});

/// Keeps the draft of a bug report and turns it into a session file.
class BugReportController extends ChangeNotifier {
  BugReportController({
    BugReportShare? share,
    BugReportSave? save,
    DateTime Function()? clock,
    bool isWeb = kIsWeb,
    ScreenCapture? capture,
    ScreenRecorder? recorder,
    BugReportLaunchLogs? launchLogs,
    Duration sendTimeout = const Duration(minutes: 2),
  }) : _capture = capture,
       _recorder = recorder,
       _launchLogs = launchLogs ?? _storedLogsOf,
       _share = share ?? _shareFile,
       _save = save ?? _saveFile,
       _clock = clock ?? DateTime.now,
       _isWeb = isWeb,
       _sendTimeout = sendTimeout {
    marks.addListener(_onMarksChanged);
    unsent.addListener(_notify);
  }

  static const _maxSteps = 200;
  static const _maxSubjectLength = 80;
  static const _fallbackSubject = 'ISpect bug report';
  static const _metadataTimeout = Duration(seconds: 10);
  static const _captureTimeout = Duration(seconds: 10);
  static const _screenshotBudgetShare = 8;

  final BugReportShare _share;
  final BugReportSave _save;
  final DateTime Function() _clock;
  final bool _isWeb;
  final Duration _sendTimeout;
  final ScreenCapture? _capture;
  final ScreenRecorder? _recorder;
  final BugReportLaunchLogs _launchLogs;

  /// The moments marked for the next report.
  late final marks = MarkedMoments(capture: _capture);

  /// The reports that are kept to be sent again, and the stored draft.
  late final unsent = UnsentReports(
    clock: _clock,
    sendTimeout: _sendTimeout,
    isWeb: _isWeb,
  );

  List<ISpectReplayFrame> _frames = const [];
  List<String> _activeChanges = const [];
  SessionStep? _about;
  ISpectLogData? _aboutLog;
  String? _errorCode;
  LaunchEndSource? _launchEnds;
  LaunchEnd? _crashedLaunch;
  _LaunchSource? _launch;
  bool _isLaunchSeen = false;
  bool _isLoadingLaunch = false;
  int _launchLoad = 0;
  List<ISpectReportField> _customFields = const [];
  final _fieldValues = <String, String>{};
  Set<String> _missingFields = const {};
  bool _includesReplay = true;
  int _opening = 0;
  bool _isOpen = false;
  Timer? _captureTimer;
  ScreenshotState _screenshotState = ScreenshotState.unavailable;
  ISpectReportImage? _candidate;
  ISpectReportImage? _screenshot;
  int _screenshotOpening = 0;

  String _expected = '';
  String _whatHappened = '';
  BugReportWindow _window = BugReportWindow.fiveMinutes;
  List<ISpectLogData> _logs = const [];
  late DateTime _openedAt = _clock();
  BugReportContents _contents = const BugReportContents();
  Map<String, Object?> _metadataFields = const {};
  BugReportMetadataState _metadataState = BugReportMetadataState.notConfigured;
  Future<ISpectMetadata?> _metadata = Future.value();
  int _metadataGeneration = 0;
  bool _isSending = false;
  bool _hasFailed = false;
  bool _isNotSent = false;
  String _sentLink = '';
  bool _isTextMissing = false;
  bool _isDisposed = false;
  String _savedPath = '';
  int _sentCount = 0;

  /// Grows each time a report leaves the form and the draft is cleared.
  int get sentCount => _sentCount;

  /// A browser can only download the file, so [onShare] is not used there.
  bool sharesThrough(ISpectShareCallback? onShare) =>
      !_isWeb && onShare != null;

  bool needsShareSetup(
    ISpectShareCallback? onShare, [
    ISpectSendReportCallback? onSendReport,
  ]) => !_isWeb && onShare == null && onSendReport == null;

  String get whatHappened => _whatHappened;

  /// The optional second text of the draft.
  String get expected => _expected;

  set expected(String value) {
    _expected = value;
    _storeDraft();
  }

  BugReportWindow get window => _window;
  BugReportContents get contents => _contents;

  /// What ISpect had changed in the app when the form was opened.
  List<String> get activeChanges => _launch == null ? _activeChanges : const [];
  Map<String, Object?> get metadataFields => _metadataFields;

  /// The failed step the draft is about.
  SessionStep? get about => _launch == null ? _about : _launch?.about;

  /// The code of the failure in [about].
  String? get errorCode => _launch == null ? _errorCode : _launch?.errorCode;

  /// How the launch before this one crashed or hung, until it is reported.
  LaunchEnd? get crashedLaunch => _crashedLaunch;

  /// Whether the form was not opened yet since [crashedLaunch] is known.
  bool get hasNewCrash => _crashedLaunch != null && !_isLaunchSeen;

  /// Whether the report is about [crashedLaunch] and not about this launch.
  bool get isAboutLastLaunch => _launch != null;
  bool get isLoadingLaunch => _isLoadingLaunch;

  /// Whether the logs of [crashedLaunch] were still stored.
  bool get hasLaunchLogs => _launch?.hasLogs ?? false;

  /// Keeps the draft and unsent reports in [store] from now on, and takes the
  /// stored draft over when this one is empty.
  Future<void> useStore(ISpectReportStore? store) async {
    final draft = await unsent.useStore(store);
    if (draft == null || _isDisposed || _isOpen || !_isDraftEmpty) return;
    _whatHappened = draft.whatHappened;
    _expected = draft.expected;
    _fieldValues.addAll({
      for (final field in draft.fields) field.id: field.value,
    });
    _notify();
  }

  bool get _isDraftEmpty =>
      _whatHappened.isEmpty &&
      _expected.isEmpty &&
      _fieldValues.values.every((value) => value.isEmpty);

  void _storeDraft() => unsent.storeDraft(
    () => _isDraftEmpty
        ? null
        : ISpectBugReport(
            whatHappened: _whatHappened,
            expected: _expected,
            createdAt: _clock(),
            fields: [
              for (final MapEntry(:key, :value) in _fieldValues.entries)
                if (value.isNotEmpty)
                  ISpectReportFieldValue(id: key, label: key, value: value),
            ],
          ),
  );

  /// Asks [source] once whether the launch before this one crashed or hung.
  Future<void> checkLastLaunch(LaunchEndSource? source) async {
    if (!kISpectEnabled || identical(source, _launchEnds)) return;
    _launchEnds = source;
    LaunchEnd? end;
    try {
      end = await source?.lastLaunch();
    } on Object catch (error, stackTrace) {
      ISpect.loggerIfInitialized?.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'Failed to load how the last launch ended',
      );
    }
    if (!identical(source, _launchEnds) || _launch != null) return;
    _crashedLaunch = switch (end?.kind) {
      LaunchEndKind.notResponding ||
      LaunchEndKind.watchdog ||
      LaunchEndKind.crash ||
      LaunchEndKind.nativeCrash => end,
      LaunchEndKind.lowMemory || LaunchEndKind.killed || null => null,
    };
    _notify();
  }

  /// Makes the draft about [crashedLaunch], with the logs of that launch.
  Future<void> reportLastLaunch() async {
    final end = _crashedLaunch;
    if (!kISpectEnabled || _isSending || _isLoadingLaunch || end == null) {
      return;
    }
    _isLoadingLaunch = true;
    final load = ++_launchLoad;
    _notify();
    var logs = const <ISpectLogData>[];
    try {
      logs = await _launchLogs(end);
    } on Object catch (error, stackTrace) {
      ISpect.loggerIfInitialized?.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'Failed to load the logs of the last launch',
      );
    }
    if (load != _launchLoad) return;
    _isLoadingLaunch = false;
    _launch = _sourceOf(end, logs);
    if (logs.lastOrNull case final last?) {
      _widenWindow(last.time, until: _until);
    }
    _contents = _contentsFor(_window);
    _notify();
  }

  void _cancelLaunchLoad() {
    _launchLoad++;
    _isLoadingLaunch = false;
  }

  static _LaunchSource _sourceOf(LaunchEnd end, List<ISpectLogData> logs) {
    final crash = ISpectLogData(
      end.summary,
      key: ISpectLogType.launchEnd.key,
      time: end.endedAt,
      logLevel: ISpectLogType.launchEnd.level,
    );
    final last = logs.lastOrNull?.time;
    return (
      logs: _insertByTime(logs, crash),
      until: last != null && last.isAfter(end.endedAt) ? last : end.endedAt,
      about: SessionSteps.of([crash]).firstOrNull,
      errorCode: reportErrorCode(crash),
      hasLogs: logs.isNotEmpty,
    );
  }

  /// Takes the draft back to this launch.
  void reportThisLaunch() {
    if (_isSending || _launch == null) return;
    _launch = null;
    if (_aboutLog case final log?) _setAbout(log);
    _contents = _contentsFor(_window);
    _notify();
  }

  DateTime get _until => _launch?.until ?? _openedAt;
  List<ISpectLogData> get _source => _launch?.logs ?? _logs;

  /// The fields of the app, each id once.
  List<ISpectReportField> get customFields => _customFields;

  String fieldValue(ISpectReportField field) {
    final value = _fieldValues[field.id] ?? '';
    return field is ISpectReportChoice && !field.options.contains(value)
        ? ''
        : value;
  }

  /// Whether sending was stopped because [field] has no value.
  bool isMissing(ISpectReportField field) => _missingFields.contains(field.id);

  void setFieldValue(ISpectReportField field, String value) {
    if (!kISpectEnabled || _isSending) return;
    _fieldValues[field.id] = value;
    _storeDraft();
    final isFilledIn = value.trim().isNotEmpty && isMissing(field);
    if (isFilledIn) _missingFields = {..._missingFields}..remove(field.id);
    if (isFilledIn || field is ISpectReportChoice) _notify();
  }

  BugReportMetadataState get metadataState => _metadataState;
  bool get isSending => _isSending;

  /// Whether the report cannot leave the form yet.
  bool get isBusy => _isSending || _isLoadingLaunch;
  bool get hasFailed => _hasFailed;

  /// Whether the failure of [hasFailed] was in sending, not in the export.
  bool get isNotSent => _isNotSent;

  /// Whether the report that was not sent can be kept to send it later.
  bool get canKeep => _isNotSent && unsent.isAvailable;

  /// What the last successful sending returned, or empty.
  String get sentLink => _sentLink;
  bool get isTextMissing => _isTextMissing;
  String get savedPath => _savedPath;
  ScreenshotState get screenshotState => _screenshotState;

  /// The replay frames of the chosen window.
  List<ISpectReplayFrame> get replayFrames => _contents.frames;

  /// Whether [replayFrames] go into the report.
  bool get includesReplay => _includesReplay;

  set includesReplay(bool value) {
    if (!kISpectEnabled || _isSending || value == _includesReplay) return;
    _includesReplay = value;
    _notify();
  }

  /// The picture of the screen that was open, held while the form is open.
  ISpectReportImage? get candidate => _candidate;

  /// The picture added to the draft.
  ISpectReportImage? get screenshot => _screenshot;

  /// Identifies the latest opening of the form, for [close].
  int get opening => _opening;

  /// Whether the draft holds a picture of another screen than the one that was
  /// open this time.
  bool get canUseCurrentScreen {
    final candidate = _candidate;
    final screenshot = _screenshot;
    return candidate != null &&
        screenshot != null &&
        _screenshotOpening != _opening &&
        !listEquals(candidate.png, screenshot.png);
  }

  void attachScreenshot() {
    final candidate = _candidate;
    if (!kISpectEnabled || _isSending || candidate == null) return;
    _screenshot = candidate;
    _screenshotOpening = _opening;
    _notify();
  }

  /// Makes the picture of a replay frame the screenshot of the draft.
  void useReplayFrame(ISpectReportImage image) {
    if (!kISpectEnabled || _isSending) return;
    _screenshot = image;
    _screenshotOpening = 0;
    _notify();
  }

  /// The most bytes a screenshot of the draft may take.
  int get screenshotMaxBytes =>
      ISpectResourceLimits.current.maxExportDocumentBytes ~/
      _screenshotBudgetShare;

  void replaceScreenshot(ISpectReportImage image) {
    if (!kISpectEnabled || _isSending) return;
    if (identical(_candidate, _screenshot)) _candidate = image;
    _screenshot = image;
    _notify();
  }

  void removeScreenshot() {
    if (!kISpectEnabled || _isSending || _screenshot == null) return;
    _screenshot = null;
    _notify();
  }

  /// Drops what only the open form holds. Does nothing for an [opening] that a
  /// later one replaced.
  void close(int opening) {
    if (opening != _opening) return;
    _opening++;
    _isOpen = false;
    _cancelLaunchLoad();
    _captureTimer?.cancel();
    _candidate = null;
    _screenshotState = ScreenshotState.unavailable;
    unawaited(unsent.flushDraft());
    if (_frames.isEmpty) return;
    _frames = const [];
    _contents = _contentsFor(_window);
  }

  set whatHappened(String value) {
    _whatHappened = value;
    _storeDraft();
    if (!_isTextMissing || value.trim().isEmpty) return;
    _isTextMissing = false;
    _notify();
  }

  /// Makes the draft about [log] and widens the window to reach it. Does
  /// nothing for a log that is not a failure.
  void attachAbout(ISpectLogData log) {
    if (!kISpectEnabled || _isSending || !_setAbout(log)) return;
    _cancelLaunchLoad();
    _launch = null;
    _contents = _contentsFor(_window);
    _notify();
  }

  void removeAbout() {
    if (_isSending || _about == null) return;
    _clearAbout();
    _notify();
  }

  void _clearAbout() {
    _about = null;
    _aboutLog = null;
    _errorCode = null;
  }

  bool _setAbout(ISpectLogData log) {
    final step = SessionSteps.of([
      log,
    ]).where((step) => step.isFailure).firstOrNull;
    if (step == null) return false;
    _about = step;
    _aboutLog = log;
    _errorCode = reportErrorCode(log);
    _keepInLogs(log);
    _widenWindow(step.time, until: _openedAt);
    return true;
  }

  void _widenWindow(DateTime time, {required DateTime until}) {
    _window = BugReportWindow.values.skip(_window.index).firstWhere((window) {
      final duration = window.duration;
      return duration == null || !time.isBefore(until.subtract(duration));
    });
  }

  /// The marked moments of the chosen window.
  List<MarkedMoment> get markedMoments {
    final from = _contents.from;
    return [
      if (_launch == null)
        for (final moment in _openMoments)
          if (from == null || !moment.time.isBefore(from)) moment,
    ];
  }

  Iterable<MarkedMoment> get _openMoments =>
      marks.moments.where((moment) => !moment.time.isAfter(_openedAt));

  void removeMark(MarkedMoment moment) {
    if (!_isSending) marks.remove([moment.logId]);
  }

  void _onMarksChanged() {
    if (_isOpen && !_isSending) _contents = _contentsFor(_window);
    _notify();
  }

  void _keepInLogs(ISpectLogData log) {
    if (_logs.any((other) => other.id == log.id)) return;
    _logs = _insertByTime(_logs, log);
  }

  static List<ISpectLogData> _insertByTime(
    List<ISpectLogData> logs,
    ISpectLogData log,
  ) {
    final later = logs.indexWhere((other) => other.time.isAfter(log.time));
    return [...logs]..insert(later < 0 ? logs.length : later, log);
  }

  /// Fixes the logs, replay frames and [activeChanges], so that what happens
  /// while the form is filled in does not move the window.
  void open({
    ISpectMetadataProvider? metadataProvider,
    double pixelRatio = 1,
    List<String> activeChanges = const [],
    List<ISpectReportField> customFields = const [],
    ISpectLogData? about,
  }) {
    if (!kISpectEnabled) return;
    _isOpen = true;
    unawaited(_takeScreenshot(pixelRatio));
    if (_isSending) return;
    _cancelLaunchLoad();
    unawaited(unsent.refresh());
    _openedAt = _clock();
    _activeChanges = List.unmodifiable(
      activeChanges.take(ISpectBugReport.maxActiveChanges),
    );
    _logs = List.of(ISpect.loggerIfInitialized?.history ?? const []);
    _frames = _recorder?.framesBetween(null, _openedAt) ?? const [];
    _hasFailed = false;
    _isNotSent = false;
    _isTextMissing = false;
    _missingFields = const {};
    final ids = <String>{};
    _customFields = List.unmodifiable(
      customFields
          .where((field) => ids.add(field.id))
          .take(ISpectBugReport.maxFields),
    );
    final kept = _aboutLog;
    if (about != null && _setAbout(about)) {
      _launch = null;
    } else if (kept != null) {
      _setAbout(kept);
    }
    if (_openMoments.firstOrNull case final oldest? when _launch == null) {
      _widenWindow(oldest.time, until: _openedAt);
    }
    _isLaunchSeen = true;
    _contents = _contentsFor(_window);
    _metadata = _loadMetadata(metadataProvider);
    _notify();
  }

  void selectWindow(BugReportWindow window) {
    if (_isSending || window == _window) return;
    _window = window;
    _contents = _contentsFor(window);
    _notify();
  }

  /// Sends the report through [onSendReport]. Without it, shares the report
  /// through [onShare], or saves it to a file without one and on the web.
  Future<BugReportOutcome> send({
    ISpectShareCallback? onShare,
    ISpectSendReportCallback? onSendReport,
    ISpectGeneratedLocalization? l10n,
  }) async {
    if (!kISpectEnabled || isBusy) return BugReportOutcome.busy;
    final missing = _findMissing();
    if (missing != null) return missing;
    _isSending = true;
    _hasFailed = false;
    _isNotSent = false;
    _sentLink = '';
    _notify();

    final BugReportOutcome outcome;
    ISpectReportRequest? request;
    try {
      if (onSendReport != null) {
        request = await _requestOf(_contents, l10n);
        outcome = BugReportOutcome.sent;
      } else if (onShare == null || _isWeb) {
        final (:content, report: _, metadata: _) = await _export(_contents);
        _savedPath = await _save(content, fileName: _fileName);
        outcome = BugReportOutcome.saved;
      } else {
        final contents = _contents;
        final (:content, :report, :metadata) = await _export(contents);
        final ticket = await _ticketOf(contents, report, metadata, l10n);
        await _share(
          content,
          fileName: _fileName,
          onShare: (request) => onShare(
            request.copyWith(
              subject: ticket.title,
              text: ticket.markdown ?? request.text,
            ),
          ),
        );
        outcome = BugReportOutcome.shared;
      }
    } on Object catch (error) {
      ISpect.loggerIfInitialized?.error(
        'Bug report export failed: ${error.runtimeType}',
      );
      _isSending = false;
      _hasFailed = true;
      _notify();
      return BugReportOutcome.failed;
    }

    if (request != null && onSendReport != null) {
      try {
        _sentLink =
            (await onSendReport(request).timeout(_sendTimeout))?.trim() ?? '';
      } on Object catch (error) {
        ISpect.loggerIfInitialized?.error(
          'Bug report not sent: ${error.runtimeType}',
        );
        _isSending = false;
        _hasFailed = true;
        _isNotSent = true;
        _notify();
        return BugReportOutcome.notSent;
      }
    }

    _clearDraft();
    return outcome;
  }

  /// Keeps the report that was not sent, to send it again from the form.
  Future<BugReportOutcome> keepForLater({
    ISpectGeneratedLocalization? l10n,
  }) async {
    if (!kISpectEnabled || isBusy || !canKeep) return BugReportOutcome.busy;
    final missing = _findMissing();
    if (missing != null) return missing;
    _isSending = true;
    _notify();
    var isKept = false;
    try {
      isKept = await unsent.keep(await _requestOf(_contents, l10n));
    } on Object catch (error) {
      ISpect.loggerIfInitialized?.error(
        'Bug report export failed: ${error.runtimeType}',
      );
    }
    if (isKept) {
      _hasFailed = false;
      _isNotSent = false;
      _clearDraft();
      return BugReportOutcome.kept;
    }
    _isSending = false;
    _notify();
    return BugReportOutcome.notKept;
  }

  String get _fileName =>
      'ispect-report-${_openedAt.toIso8601String().substring(0, 10)}';

  Future<({String content, ISpectBugReport report, ISpectMetadata? metadata})>
  _export(BugReportContents contents) async {
    final report = _draft(contents);
    final metadata = await _metadata;
    final content = await const LogsJsonService().exportToJson(
      contents.logs,
      metadata: metadata,
      report: report,
    );
    return (content: content, report: report, metadata: metadata);
  }

  Future<ISpectReportRequest> _requestOf(
    BugReportContents contents,
    ISpectGeneratedLocalization? l10n,
  ) async {
    final (:content, :report, :metadata) = await _export(contents);
    final ticket = await _ticketOf(contents, report, metadata, l10n);
    final markdown = ticket.markdown;
    final written = ticket.report;
    if (markdown == null || written == null) {
      throw StateError('The export has no room for the report');
    }
    return ISpectReportRequest(
      title: ticket.title,
      markdown: markdown,
      report: const LogsJsonService().getReportFromJson(content) ?? written,
      sessionJson: content,
      fileName: '$_fileName.json',
      failedRequests: ticket.failedRequests,
    );
  }

  void _clearDraft() {
    final sentMarks = markedMoments.map((moment) => moment.logId).toList();
    _whatHappened = '';
    _expected = '';
    _window = BugReportWindow.fiveMinutes;
    _screenshot = null;
    _clearAbout();
    if (_launch != null) _crashedLaunch = null;
    _launch = null;
    _dropFieldValues();
    _includesReplay = true;
    _isSending = false;
    _sentCount++;
    marks.remove(sentMarks);
    unawaited(unsent.dropDraft());
    _notify();
  }

  void _dropFieldValues() {
    final kept = {
      for (final field in _customFields)
        if (field is ISpectReportText && field.keepsValue) field.id,
    };
    _fieldValues.removeWhere((id, _) => !kept.contains(id));
  }

  @override
  void dispose() {
    _isDisposed = true;
    _captureTimer?.cancel();
    marks
      ..removeListener(_onMarksChanged)
      ..dispose();
    unsent
      ..removeListener(_notify)
      ..dispose();
    super.dispose();
  }

  Future<void> _takeScreenshot(double pixelRatio) async {
    final opening = ++_opening;
    _captureTimer?.cancel();
    _candidate = null;
    final capture = _capture;
    if (capture == null) {
      _screenshotState = ScreenshotState.unavailable;
      return;
    }
    _screenshotState = ScreenshotState.capturing;
    _captureTimer = Timer(_captureTimeout, () => _finishCapture(opening, null));
    ISpectReportImage? image;
    try {
      final captured = await capture.take(
        pixelRatio: pixelRatio,
        maxBytes: screenshotMaxBytes,
      );
      image = captured?.image;
    } on Object {
      image = null;
    }
    _finishCapture(opening, image);
  }

  void _finishCapture(int opening, ISpectReportImage? image) {
    if (opening != _opening || _screenshotState != ScreenshotState.capturing) {
      return;
    }
    _captureTimer?.cancel();
    _candidate = image;
    _screenshotState = image == null
        ? ScreenshotState.unavailable
        : ScreenshotState.available;
    _notify();
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  BugReportContents _contentsFor(BugReportWindow window) {
    final duration = window.duration;
    final from = duration == null ? null : _until.subtract(duration);
    final source = _source;
    final logs = [
      for (final log in source)
        if ((from == null || !log.time.isBefore(from)) &&
            !marks.isRemoved(log.id))
          log,
    ];
    final steps = SessionSteps.of(logs);
    final frames = [
      if (_launch == null)
        for (final frame in _framesWithMarks())
          if (from == null || !frame.time.isBefore(from)) frame,
    ];
    return BugReportContents(
      frames: List.unmodifiable(frames),
      replayDuration: _durationOf(frames),
      logs: List.unmodifiable(logs),
      source: source,
      steps: List.unmodifiable(
        steps.length <= _maxSteps
            ? steps
            : steps.sublist(steps.length - _maxSteps),
      ),
      requests: NetworkTransactionService()
          .getGroupedEntries(logs, 0)
          .transactions
          .length,
      errors: logs.where((log) => log.isError).length,
      from: from,
    );
  }

  List<ISpectReplayFrame> _framesWithMarks() {
    final marked = [for (final moment in _openMoments) ?moment.frame];
    if (marked.isEmpty) return _frames;
    final excess = _frames.length + marked.length - ISpectBugReport.maxFrames;
    return [
      ...marked,
      ..._frames.skip(math.max(0, excess)),
    ].sortedBy((frame) => frame.time);
  }

  static Duration _durationOf(List<ISpectReplayFrame> frames) {
    if (frames.isEmpty) return Duration.zero;
    var first = frames.first.time;
    var last = first;
    for (final frame in frames) {
      if (frame.time.isBefore(first)) first = frame.time;
      if (frame.time.isAfter(last)) last = frame.time;
    }
    return last.difference(first);
  }

  Future<ISpectMetadata?> _loadMetadata(
    ISpectMetadataProvider? provider,
  ) async {
    final generation = ++_metadataGeneration;
    _metadataFields = const {};
    if (provider == null) {
      _metadataState = BugReportMetadataState.notConfigured;
      return null;
    }
    _metadataState = BugReportMetadataState.loading;
    ISpectMetadata? metadata;
    var fields = const <String, Object?>{};
    var state = BugReportMetadataState.failed;
    try {
      final provided = provider();
      metadata = provided is Future<ISpectMetadata>
          ? await provided.timeout(_metadataTimeout)
          : provided;
      const service = LogsJsonService();
      final json = await service.exportToJson(const [], metadata: metadata);
      fields = {
        for (final MapEntry(:key, :value)
            in (service.getMetadataFromJson(json) ?? const {}).entries)
          if (!sessionExportFields.contains(key)) key: value as Object?,
      };
      state = BugReportMetadataState.ready;
    } on Object {
      metadata = null;
    }
    if (generation == _metadataGeneration) {
      _metadataFields = fields;
      _metadataState = state;
      _notify();
    }
    return metadata;
  }

  /// The title and the Markdown of [report], written from what the redacting
  /// export gives back. [_Ticket.markdown] is null when the export had no room
  /// for the report.
  Future<_Ticket> _ticketOf(
    BugReportContents contents,
    ISpectBugReport report,
    ISpectMetadata? metadata,
    ISpectGeneratedLocalization? l10n,
  ) async {
    const service = LogsJsonService();
    final json = await service.exportToJson(
      const [],
      metadata: metadata,
      report: ISpectBugReport(
        whatHappened: report.whatHappened,
        expected: report.expected,
        createdAt: report.createdAt,
        from: report.from,
        until: report.until,
        steps: report.steps,
        activeChanges: report.activeChanges,
        about: report.about,
        errorCode: report.errorCode,
        fields: report.fields,
      ),
    );
    final written = service.getReportFromJson(json);
    final text = written?.whatHappened.trim() ?? '';
    final failedRequests = await reportFailedRequests(
      contents.logs,
      source: contents.source,
    );
    return (
      report: written,
      failedRequests: failedRequests,
      title: text.isEmpty
          ? _fallbackSubject
          : _subjectOf(const LineSplitter().convert(text).first.trim()),
      markdown: written == null
          ? null
          : bugReportMarkdown(
              written,
              metadata: service.getMetadataFromJson(json) ?? const {},
              l10n: l10n ?? ISpectGeneratedLocalizationEn(),
              failedRequests: failedRequests,
            ),
    );
  }

  static String _subjectOf(String line) {
    final runes = line.runes;
    if (runes.length <= _maxSubjectLength) return line;
    final start = String.fromCharCodes(runes.take(_maxSubjectLength - 1));
    return '${start.trimRight()}…';
  }

  /// Marks what the report cannot be sent without.
  BugReportOutcome? _findMissing() {
    _isTextMissing = _whatHappened.trim().isEmpty;
    _missingFields = {
      for (final field in _customFields)
        if (field.isRequired && fieldValue(field).trim().isEmpty) field.id,
    };
    if (!_isTextMissing && _missingFields.isEmpty) return null;
    _notify();
    return _isTextMissing
        ? BugReportOutcome.missingText
        : BugReportOutcome.missingField;
  }

  ISpectBugReport _draft(BugReportContents contents) => ISpectBugReport(
    whatHappened: _whatHappened,
    expected: expected,
    createdAt: _openedAt,
    from: contents.from,
    until: _launch?.until,
    steps: contents.steps,
    screenshot: _launch == null ? _screenshot : null,
    frames: !_includesReplay
        ? const []
        : _recorder?.isStarted ?? false
        ? contents.frames
        : [for (final moment in markedMoments) ?moment.frame],
    activeChanges: activeChanges,
    about: about,
    errorCode: errorCode,
    fields: [
      for (final field in _customFields)
        if (fieldValue(field).trim() case final value when value.isNotEmpty)
          ISpectReportFieldValue(
            id: field.id,
            label: field.label,
            value: value,
          ),
    ],
  );

  /// The Markdown of the draft. [send] still has the draft afterwards.
  Future<({BugReportOutcome outcome, String? text})> copyText({
    ISpectGeneratedLocalization? l10n,
  }) async {
    if (!kISpectEnabled || isBusy) {
      return (outcome: BugReportOutcome.busy, text: null);
    }
    final missing = _findMissing();
    if (missing != null) return (outcome: missing, text: null);
    try {
      final contents = _contents;
      final report = _draft(contents);
      final ticket = await _ticketOf(contents, report, await _metadata, l10n);
      if (ticket.markdown case final text?) {
        return (outcome: BugReportOutcome.copied, text: text);
      }
    } on Object catch (error) {
      ISpect.loggerIfInitialized?.error(
        'Bug report text failed: ${error.runtimeType}',
      );
    }
    return (outcome: BugReportOutcome.failed, text: null);
  }

  static Future<List<ISpectLogData>> _storedLogsOf(LaunchEnd end) async =>
      await ISpect.loggerIfInitialized?.fileLogHistory?.logsOfLaunch(end) ??
      const [];

  static Future<void> _shareFile(
    String content, {
    required String fileName,
    required ISpectShareCallback onShare,
  }) =>
      LogsFileFactory.shareFile(content, fileName: fileName, onShare: onShare);

  static Future<String> _saveFile(String content, {required String fileName}) =>
      LogsFileFactory.saveToDevice(content, fileName: fileName);
}
