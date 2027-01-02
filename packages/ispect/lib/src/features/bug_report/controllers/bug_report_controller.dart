import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/bug_report/controllers/last_launch.dart';
import 'package:ispect/src/features/bug_report/controllers/marked_moments.dart';
import 'package:ispect/src/features/bug_report/controllers/report_fields.dart';
import 'package:ispect/src/features/bug_report/controllers/report_metadata.dart';
import 'package:ispect/src/features/bug_report/controllers/report_screenshot.dart';
import 'package:ispect/src/features/bug_report/controllers/unsent_reports.dart';
import 'package:ispect/src/features/bug_report/services/bug_report_contents.dart';
import 'package:ispect/src/features/bug_report/services/bug_report_document.dart';
import 'package:ispect/src/features/bug_report/services/report_error_code.dart';
import 'package:ispect/src/features/replay/screen_recorder.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';

export 'package:ispect/src/features/bug_report/controllers/last_launch.dart'
    show BugReportLaunchLogs;
export 'package:ispect/src/features/bug_report/controllers/report_metadata.dart'
    show BugReportMetadataState;
export 'package:ispect/src/features/bug_report/controllers/report_screenshot.dart'
    show ScreenshotState;
export 'package:ispect/src/features/bug_report/services/bug_report_contents.dart';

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

typedef BugReportShare =
    Future<void> Function(
      String content, {
      required String fileName,
      required List<Uint8List> pictures,
      required ISpectShareCallback onShare,
    });

typedef BugReportSave =
    Future<String> Function(String content, {required String fileName});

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
       _launchLogs = launchLogs,
       _share = share ?? _shareFile,
       _save = save ?? _saveFile,
       _clock = clock ?? DateTime.now,
       _isWeb = isWeb,
       _sendTimeout = sendTimeout {
    marks.addListener(_onMarksChanged);
    unsent.addListener(_notify);
  }

  final BugReportShare _share;
  final BugReportSave _save;
  final DateTime Function() _clock;
  final bool _isWeb;
  final Duration _sendTimeout;
  final ScreenCapture? _capture;
  final ScreenRecorder? _recorder;
  final BugReportLaunchLogs? _launchLogs;

  /// The moments marked for the next report.
  late final marks = MarkedMoments(capture: _capture);

  /// The reports that are kept to be sent again, and the stored draft.
  late final unsent = UnsentReports(
    clock: _clock,
    sendTimeout: _sendTimeout,
    isWeb: _isWeb,
  );

  late final _screenshot = ReportScreenshot(
    capture: _capture,
    onChanged: _notify,
  );
  late final _lastLaunch = LastLaunch(
    onChanged: _notify,
    launchLogs: _launchLogs,
  );
  late final _metadata = ReportMetadata(onChanged: _notify);
  final _fields = ReportFields();

  List<ISpectReplayFrame> _frames = const [];
  List<String> _activeChanges = const [];
  SessionStep? _about;
  ISpectLogData? _aboutLog;
  String? _errorCode;
  bool _includesReplay = true;
  bool _isOpen = false;

  String _expected = '';
  String _whatHappened = '';
  BugReportWindow _window = BugReportWindow.fiveMinutes;
  List<ISpectLogData> _logs = const [];
  late DateTime _openedAt = _clock();
  BugReportContents _contents = const BugReportContents();
  bool _isSending = false;
  bool _hasFailed = false;
  bool _isNotSent = false;
  String _sentLink = '';
  bool _isTextMissing = false;
  bool _isDisposed = false;
  String _savedPath = '';
  int _sentCount = 0;
  String _requestId = '';
  List<Object?> _identified = const [];
  List<Object?> _shared = const [];
  Timer? _sharedDraftTimer;

  /// Grows each time a report leaves the form and the draft is cleared.
  int get sentCount => _sentCount;

  bool get isOpen => _isOpen;

  /// Whether the draft is the same as when it was last shared.
  bool get hasSharedDraft => listEquals(_shared, _choices);

  /// Clears the draft that was shared and not changed since.
  void clearSharedDraft() {
    if (!_isSending && hasSharedDraft) _clearDraft();
  }

  /// Clears the shared draft after [delay], unless the form opens before.
  void clearSharedDraftAfter(Duration delay) {
    _sharedDraftTimer?.cancel();
    _sharedDraftTimer = Timer(delay, clearSharedDraft);
  }

  /// Keeps the shared draft for the next opening of the form.
  void keepSharedDraft() {
    _sharedDraftTimer?.cancel();
    _shared = const [];
  }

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
  Map<String, Object?> get metadataFields => _metadata.fields;

  /// The failed step the draft is about.
  SessionStep? get about => _launch == null ? _about : _launch?.about;

  /// The code of the failure in [about].
  String? get errorCode => _launch == null ? _errorCode : _launch?.errorCode;

  /// How the launch before this one crashed or hung, until it is reported.
  LaunchEnd? get crashedLaunch => _lastLaunch.crash;

  /// Whether the form was not opened yet since [crashedLaunch] is known.
  bool get hasNewCrash => _lastLaunch.hasNewCrash;

  /// Whether the report is about [crashedLaunch] and not about this launch.
  bool get isAboutLastLaunch => _launch != null;
  bool get isLoadingLaunch => _lastLaunch.isLoading;

  /// Whether the logs of [crashedLaunch] were still stored.
  bool get hasLaunchLogs => _launch?.lastLogAt != null;

  LaunchSource? get _launch => _lastLaunch.source;

  /// Keeps the draft and unsent reports in [store] from now on, and takes the
  /// stored draft over when this one is empty.
  Future<void> useStore(ISpectReportStore? store) async {
    final draft = await unsent.useStore(store);
    if (draft == null || _isDisposed || _isOpen || !_isDraftEmpty) return;
    _whatHappened = draft.whatHappened;
    _expected = draft.expected;
    _fields.restore(draft.fields);
    _notify();
  }

  bool get _isDraftEmpty =>
      _whatHappened.isEmpty && _expected.isEmpty && _fields.isEmpty;

  void _storeDraft() => unsent.storeDraft(
    () => _isDraftEmpty
        ? null
        : ISpectBugReport(
            whatHappened: _whatHappened,
            expected: _expected,
            createdAt: _clock(),
            fields: _fields.stored,
          ),
  );

  /// Asks [source] once whether the launch before this one crashed or hung.
  Future<void> checkLastLaunch(LaunchEndSource? source) async {
    if (kISpectEnabled) await _lastLaunch.check(source);
  }

  /// Makes the draft about [crashedLaunch], with the logs of that launch.
  Future<void> reportLastLaunch() async {
    if (!kISpectEnabled || _isSending) return;
    final launch = await _lastLaunch.load();
    if (launch == null) return;
    if (launch.lastLogAt case final last?) {
      _window = _window.widenedTo(last, until: launch.until);
    }
    _contents = _collect();
    _notify();
  }

  /// Takes the draft back to this launch.
  void reportThisLaunch() {
    if (_isSending || _launch == null) return;
    _lastLaunch.leave();
    if (_aboutLog case final log?) _setAbout(log);
    _contents = _collect();
    _notify();
  }

  /// The fields of the app, each id once.
  List<ISpectReportField> get customFields => _fields.all;

  List<ISpectReportField> get requiredFields => [
    for (final field in customFields)
      if (field.isRequired) field,
  ];

  List<ISpectReportField> get optionalFields => [
    for (final field in customFields)
      if (!field.isRequired) field,
  ];

  String fieldValue(ISpectReportField field) => _fields.valueOf(field);

  /// Whether sending was stopped because [field] has no value.
  bool isMissing(ISpectReportField field) => _fields.isMissing(field);

  void setFieldValue(ISpectReportField field, String value) {
    if (!kISpectEnabled || _isSending) return;
    final isShownAnew = _fields.setValue(field, value);
    _storeDraft();
    if (isShownAnew) _notify();
  }

  BugReportMetadataState get metadataState => _metadata.state;
  bool get isSending => _isSending;

  /// Whether the report cannot leave the form yet.
  bool get isBusy => _isSending || isLoadingLaunch;
  bool get hasFailed => _hasFailed;

  /// Whether the failure of [hasFailed] was in sending, not in the export.
  bool get isNotSent => _isNotSent;

  /// Whether the report that was not sent can be kept to send it later.
  bool get canKeep => _isNotSent && unsent.isAvailable;

  /// What the last successful sending returned, or empty.
  String get sentLink => _sentLink;

  /// Whether sending was stopped because nothing tells what the problem is.
  bool get isTextMissing => _isTextMissing && !_showsProblem;

  /// Whether a picture can be added to the draft.
  bool get canAddPicture =>
      replayFrames.isNotEmpty || screenshotState != ScreenshotState.unavailable;

  bool get _showsProblem =>
      isAboutLastLaunch ||
      about != null ||
      screenshot != null ||
      markedMoments.isNotEmpty;

  String get savedPath => _savedPath;
  ScreenshotState get screenshotState => _screenshot.state;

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
  ISpectReportImage? get candidate => _screenshot.candidate;

  /// The picture added to the draft.
  ISpectReportImage? get screenshot => _screenshot.added;

  /// Identifies the latest opening of the form, for [close].
  int get opening => _screenshot.opening;

  /// Whether the draft holds a picture of another screen than the one that was
  /// open this time.
  bool get canUseCurrentScreen => _screenshot.canUseCurrentScreen;

  /// The most bytes a screenshot of the draft may take.
  int get screenshotMaxBytes => _screenshot.maxBytes;

  void attachScreenshot() {
    if (_canEdit) _screenshot.addCandidate();
  }

  /// Makes the picture of a replay frame the screenshot of the draft.
  void useReplayFrame(ISpectReportImage image) {
    if (_canEdit) _screenshot.addOther(image);
  }

  void replaceScreenshot(ISpectReportImage image) {
    if (_canEdit) _screenshot.replace(image);
  }

  void removeScreenshot() {
    if (_canEdit) _screenshot.remove();
  }

  bool get _canEdit => kISpectEnabled && !_isSending;

  /// Drops what only the open form holds. Does nothing for an [opening] that a
  /// later one replaced.
  void close(int opening) {
    if (opening != this.opening) return;
    _isOpen = false;
    _lastLaunch.cancelLoad();
    _screenshot.close();
    unawaited(unsent.flushDraft());
    if (_frames.isEmpty) return;
    _frames = const [];
    _contents = _collect();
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
    if (!_canEdit || !_setAbout(log)) return;
    _lastLaunch
      ..cancelLoad()
      ..leave();
    _contents = _collect();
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
    if (!_logs.any((other) => other.id == log.id)) {
      _logs = insertLogByTime(_logs, log);
    }
    _window = _window.widenedTo(step.time, until: _openedAt);
    return true;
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
    if (_isOpen && !_isSending) _contents = _collect();
    _notify();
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
    _sharedDraftTimer?.cancel();
    _isOpen = true;
    unawaited(_screenshot.take(pixelRatio));
    if (_isSending) return;
    _lastLaunch.cancelLoad();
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
    _fields.show(customFields);
    final kept = _aboutLog;
    if (about != null && _setAbout(about)) {
      _lastLaunch.leave();
    } else if (kept != null) {
      _setAbout(kept);
    }
    if (_openMoments.firstOrNull case final oldest? when _launch == null) {
      _window = _window.widenedTo(oldest.time, until: _openedAt);
    }
    _lastLaunch.markSeen();
    _contents = _collect();
    _metadata.load(metadataProvider);
    _notify();
  }

  void selectWindow(BugReportWindow window) {
    if (_isSending || window == _window) return;
    _window = window;
    _contents = _collect();
    _notify();
  }

  /// Sends the report through [onSendReport]. Without it, shares the report
  /// through [onShare], or saves it to a file without one and on the web.
  ///
  /// A shared draft stays until [clearSharedDraft], because nothing tells
  /// whether the tester picked a recipient.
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
        keepSharedDraft();
        request = await _request(l10n);
        outcome = BugReportOutcome.sent;
      } else if (onShare == null || _isWeb) {
        final content = await (await _document()).export();
        _savedPath = await _save(content, fileName: _fileName);
        outcome = BugReportOutcome.saved;
      } else {
        final shared = _choices;
        final document = await _document();
        final content = await document.export();
        final ticket = await document.ticket(l10n);
        await _share(
          content,
          fileName: _fileName,
          pictures: _pictures(document.report),
          onShare: (request) => onShare(
            request.copyWith(
              subject: ticket.title,
              text: ticket.markdown ?? request.text,
            ),
          ),
        );
        _shared = shared;
        _isSending = false;
        _notify();
        return BugReportOutcome.shared;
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
      isKept = await unsent.keep(await _request(l10n));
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
      final ticket = await (await _document()).ticket(l10n);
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

  String get _fileName =>
      'ispect-report-${_openedAt.toIso8601String().substring(0, 10)}';

  Future<ISpectReportRequest> _request(
    ISpectGeneratedLocalization? l10n,
  ) async {
    final id = _identify();
    final document = await _document();
    return document.request(id: id, fileName: '$_fileName.json', l10n: l10n);
  }

  /// The pictures that a chat can show next to the session file.
  List<Uint8List> _pictures(ISpectBugReport report) => [
    ?report.screenshot?.png,
    if (_includesReplay)
      for (final moment in markedMoments) ?moment.frame?.image.png,
  ];

  /// What the tester chose for the draft.
  List<Object?> get _choices => [
    _whatHappened,
    _expected,
    for (final field in _fields.filledIn) ...[field.id, field.value],
    _launch?.until ?? _aboutLog?.id,
    screenshot,
    _window,
    _includesReplay,
    for (final moment in markedMoments) moment.logId,
  ];

  /// The id of the draft, which changes only with [_choices].
  String _identify() {
    final choices = _choices;
    if (!listEquals(choices, _identified)) {
      _identified = choices;
      _requestId = generateTraceId();
    }
    return _requestId;
  }

  Future<BugReportDocument> _document() async {
    final contents = _contents;
    final report = _draft(contents);
    return BugReportDocument(
      contents: contents,
      report: report,
      metadata: await _metadata.value,
    );
  }

  ISpectBugReport _draft(BugReportContents contents) => ISpectBugReport(
    whatHappened: _whatHappened,
    expected: expected,
    createdAt: _openedAt,
    from: contents.from,
    until: _launch?.until,
    steps: contents.steps,
    screenshot: _launch == null ? screenshot : null,
    frames: !_includesReplay
        ? const []
        : _recorder?.isStarted ?? false
        ? contents.frames
        : [for (final moment in markedMoments) ?moment.frame],
    activeChanges: activeChanges,
    about: about,
    errorCode: errorCode,
    fields: _fields.filledIn,
  );

  /// Marks what the report cannot be sent without.
  BugReportOutcome? _findMissing() {
    _isTextMissing = _whatHappened.trim().isEmpty && !_showsProblem;
    final isFieldMissing = _fields.findMissing();
    if (!_isTextMissing && !isFieldMissing) return null;
    _notify();
    return _isTextMissing
        ? BugReportOutcome.missingText
        : BugReportOutcome.missingField;
  }

  void _clearDraft() {
    final sentMarks = markedMoments.map((moment) => moment.logId).toList();
    _whatHappened = '';
    _expected = '';
    _window = BugReportWindow.fiveMinutes;
    _screenshot.clear();
    _clearAbout();
    _lastLaunch.finish();
    _fields.clear();
    _includesReplay = true;
    _isSending = false;
    _identified = const [];
    _shared = const [];
    _sentCount++;
    marks.remove(sentMarks);
    unawaited(unsent.dropDraft());
    _notify();
  }

  BugReportContents _collect() {
    final launch = _launch;
    return BugReportContents.collect(
      source: launch?.logs ?? _logs,
      until: launch?.until ?? _openedAt,
      window: _window,
      isLeftOut: (log) => marks.isRemoved(log.id),
      frames: launch == null ? _frames : const [],
      markedFrames: [
        if (launch == null)
          for (final moment in _openMoments) ?moment.frame,
      ],
    );
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _sharedDraftTimer?.cancel();
    _screenshot.dispose();
    marks
      ..removeListener(_onMarksChanged)
      ..dispose();
    unsent
      ..removeListener(_notify)
      ..dispose();
    super.dispose();
  }

  static Future<void> _shareFile(
    String content, {
    required String fileName,
    required List<Uint8List> pictures,
    required ISpectShareCallback onShare,
  }) => LogsFileFactory.shareFile(
    content,
    fileName: fileName,
    pictures: pictures,
    onShare: onShare,
  );

  static Future<String> _saveFile(String content, {required String fileName}) =>
      LogsFileFactory.saveToDevice(content, fileName: fileName);
}
