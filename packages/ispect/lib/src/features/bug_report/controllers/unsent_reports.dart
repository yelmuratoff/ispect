import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/bug_report/services/session_file_loader.dart';

/// A report that waits in the store to be sent again.
@immutable
final class UnsentReport {
  const UnsentReport({
    required this.id,
    required this.requestId,
    required this.createdAt,
    required this.title,
    required this.markdown,
    required this.fileName,
    required this.report,
    required this.failedRequests,
  });

  /// The key of the session file in the store.
  final String id;

  /// The [ISpectReportRequest.id] that the report was first sent with.
  final String requestId;
  final DateTime createdAt;
  final String title;
  final String markdown;
  final String fileName;

  /// The report without its pictures, which only the session file holds.
  final ISpectBugReport report;
  final List<ISpectFailedRequest> failedRequests;

  Map<String, Object?> toJson() => {
    'id': id,
    'requestId': requestId,
    'createdAt': createdAt.toIso8601String(),
    'title': title,
    'markdown': markdown,
    'fileName': fileName,
    'report': report.toTextJson(),
    'failedRequests': [for (final request in failedRequests) request.toJson()],
  };

  static UnsentReport? tryParse(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final report = ISpectBugReport.tryParse(json['report']);
    final createdAt = switch (json['createdAt']) {
      final String time => DateTime.tryParse(time),
      _ => null,
    };
    if (report == null || createdAt == null) return null;
    if (json case {
      'id': final String id,
      'requestId': final String requestId,
      'title': final String title,
      'markdown': final String markdown,
      'fileName': final String fileName,
    }) {
      return UnsentReport(
        id: id,
        requestId: requestId,
        createdAt: createdAt,
        title: title,
        markdown: markdown,
        fileName: fileName,
        report: report,
        failedRequests: [
          if (json['failedRequests'] case final List<Object?> requests)
            for (final request in requests)
              ?ISpectFailedRequest.tryParse(request),
        ],
      );
    }
    return null;
  }
}

typedef UnsentReportDeletion = ({bool isDone, Future<bool> Function()? undo});

/// Keeps reports that could not be sent, and the draft, in an
/// [ISpectReportStore]. Accesses to the store run one after another.
final class UnsentReports extends ChangeNotifier {
  UnsentReports({
    required DateTime Function() clock,
    required Duration sendTimeout,
    bool isWeb = kIsWeb,
    Duration draftDelay = const Duration(seconds: 1),
  }) : _clock = clock,
       _sendTimeout = sendTimeout,
       _isWeb = isWeb,
       _draftDelay = draftDelay;

  static const maxReports = 5;
  static const keptFor = Duration(days: 7);

  static const _indexKey = 'unsent-reports';
  static const _draftKey = 'report-draft';
  static const _reportPrefix = 'unsent-report-';
  static const _notLoaded = 'Unsent bug reports not loaded';
  static const _notDeleted = 'Unsent bug report not deleted';

  final DateTime Function() _clock;
  final Duration _sendTimeout;
  final bool _isWeb;
  final Duration _draftDelay;

  ISpectReportStore? _store;
  bool _isLoaded = false;
  Future<void> _lastAccess = Future.value();
  List<UnsentReport> _reports = const [];
  String? _sendingId;
  String? _failedId;
  Timer? _draftTimer;
  ISpectBugReport? Function()? _draft;
  ISpectBugReport? Function()? _pendingDraft;
  bool _isDisposed = false;

  /// The kept reports, newest first.
  List<UnsentReport> get reports => _reports;
  bool get isAvailable => _store != null;
  bool get isSending => _sendingId != null;

  bool isSendingReport(UnsentReport report) => report.id == _sendingId;

  /// Whether the last attempt to send [report] again failed.
  bool hasFailed(UnsentReport report) => report.id == _failedId;

  /// Deletes what expired in [store] and returns the draft that it holds. An
  /// unfinished draft moves to [store].
  Future<ISpectBugReport?> useStore(ISpectReportStore? store) async {
    final usable = _isWeb && store is ISpectFileReportStore ? null : store;
    if (!kISpectEnabled || usable == _store) return null;
    usable == null ? _dropPendingDraft() : unawaited(flushDraft());
    _store = usable;
    _isLoaded = false;
    _reports = const [];
    _failedId = null;
    _notify();
    if (usable == null) return null;
    if (_draft case final draft? when draft() != null) storeDraft(draft);
    return _access<ISpectBugReport?>(_notLoaded, () async {
      await _load(usable);
      return _readDraft(usable);
    });
  }

  /// Loads the reports when the store could not be read before, and deletes
  /// those that expired since.
  Future<void> refresh() async {
    final store = _store;
    if (!kISpectEnabled || store == null) return;
    if (!_isLoaded) {
      await _access(_notLoaded, () async {
        if (!_isLoaded) await _load(store);
      });
    }
    for (final report in _reports) {
      if (_isExpired(report.createdAt) && !isSendingReport(report)) {
        await _access(_notDeleted, () => _remove(store, report));
      }
    }
  }

  /// Returns false when the store did not take [request].
  Future<bool> keep(ISpectReportRequest request) async {
    final store = _store;
    if (!kISpectEnabled || store == null) return false;
    final now = _clock();
    final isKept = await _access(
      'Bug report not kept',
      () => _insert(
        store,
        UnsentReport(
          id: '$_reportPrefix${now.microsecondsSinceEpoch}',
          requestId: request.id,
          createdAt: now,
          title: request.title,
          markdown: request.markdown,
          fileName: request.fileName,
          report: request.report,
          failedRequests: request.failedRequests,
        ),
        request.sessionJson,
      ),
    );
    return isKept ?? false;
  }

  /// Sends [report] through [onSendReport] and deletes it. Returns what
  /// [onSendReport] returned, or null when the report was not sent.
  Future<String?> sendAgain(
    UnsentReport report,
    ISpectSendReportCallback onSendReport,
  ) async {
    final store = _store;
    if (!kISpectEnabled || store == null || isSending) return null;
    _sendingId = report.id;
    _failedId = null;
    _notify();
    String? link;
    try {
      final sessionJson = await _enqueue(() => store.read(report.id));
      if (sessionJson == null) throw StateError('The session file is gone');
      final sent = await onSendReport(
        ISpectReportRequest(
          id: report.requestId,
          title: report.title,
          markdown: report.markdown,
          report: await loadSessionReport(sessionJson) ?? report.report,
          sessionJson: sessionJson,
          fileName: report.fileName,
          failedRequests: report.failedRequests,
        ),
      ).timeout(_sendTimeout);
      link = sent?.trim() ?? '';
    } on Object catch (error) {
      _logFailure('Bug report not sent again', error);
      _failedId = report.id;
    }
    if (link != null) {
      await _access(_notDeleted, () => _remove(store, report));
      _forget(report);
    }
    _sendingId = null;
    _notify();
    return link;
  }

  /// Deletes [report]. The undo of the result puts it back.
  Future<UnsentReportDeletion> delete(UnsentReport report) async {
    final store = _store;
    if (!kISpectEnabled || store == null || isSendingReport(report)) {
      return (isDone: false, undo: null);
    }
    final deletion = await _access<UnsentReportDeletion>(_notDeleted, () async {
      String? sessionJson;
      try {
        sessionJson = await store.read(report.id);
      } on Object catch (error) {
        _logFailure('Unsent bug report not readable', error);
      }
      await _writeIndex(store, _without(await _listedIn(store), report));
      _forget(report);
      try {
        await store.delete(report.id);
      } on Object catch (error) {
        _logFailure(_notDeleted, error);
      }
      final content = sessionJson;
      return (
        isDone: true,
        undo: content == null ? null : () => _putBack(report, content),
      );
    });
    return deletion ?? (isDone: false, undo: null);
  }

  Future<bool> _putBack(UnsentReport report, String sessionJson) async {
    final store = _store;
    if (store == null) return false;
    final isBack = await _access(
      'Bug report not kept',
      () => _insert(store, report, sessionJson),
    );
    return isBack ?? false;
  }

  /// Stores what [build] returns after a pause, and deletes the stored draft
  /// when that is null.
  void storeDraft(ISpectBugReport? Function() build) {
    _draft = build;
    if (!kISpectEnabled || _store == null) return;
    _pendingDraft = build;
    _draftTimer?.cancel();
    _draftTimer = Timer(_draftDelay, () => unawaited(flushDraft()));
  }

  /// Stores the draft that still waits for its pause.
  Future<void> flushDraft() async {
    final store = _store;
    final build = _pendingDraft;
    _dropPendingDraft();
    if (store == null || build == null) return;
    final draft = build();
    await _access('Bug report draft not stored', () async {
      if (draft == null) return store.delete(_draftKey);
      await store.write(
        _draftKey,
        await const LogsJsonService().exportToJson(const [], report: draft),
      );
    });
  }

  Future<void> dropDraft() async {
    final store = _store;
    _draft = null;
    _dropPendingDraft();
    if (store == null) return;
    await _access(
      'Bug report draft not deleted',
      () => store.delete(_draftKey),
    );
  }

  void _dropPendingDraft() {
    _draftTimer?.cancel();
    _pendingDraft = null;
  }

  bool _isExpired(DateTime time) => _clock().difference(time) >= keptFor;

  Future<ISpectBugReport?> _readDraft(ISpectReportStore store) async {
    final json = await store.read(_draftKey);
    if (json == null) return null;
    final draft = const LogsJsonService().getReportFromJson(json);
    if (draft != null && !_isExpired(draft.createdAt)) return draft;
    await store.delete(_draftKey);
    return null;
  }

  Future<List<UnsentReport>> _readIndex(ISpectReportStore store) async {
    final json = await store.read(_indexKey);
    if (json == null) return const [];
    try {
      return [
        if (jsonDecode(json) case final List<Object?> reports)
          for (final report in reports) ?UnsentReport.tryParse(report),
      ];
    } on FormatException {
      return const [];
    }
  }

  Future<void> _writeIndex(
    ISpectReportStore store,
    Iterable<UnsentReport> reports,
  ) => reports.isEmpty
      ? store.delete(_indexKey)
      : store.write(
          _indexKey,
          jsonEncode([for (final report in reports) report.toJson()]),
        );

  /// Lists what [store] holds. Throws when it cannot be read, and then nothing
  /// of it is deleted.
  Future<void> _load(ISpectReportStore store) async {
    final keys = (await store.keys()).toSet();
    final listed = await _readIndex(store);
    if (_store != store) return;
    final kept = [
      for (final report in listed)
        if (keys.contains(report.id) && !_isExpired(report.createdAt)) report,
    ];
    _isLoaded = true;
    _setReports(store, kept);
    final ids = {for (final report in kept) report.id};
    try {
      for (final key in keys) {
        if (key.startsWith(_reportPrefix) && !ids.contains(key)) {
          await store.delete(key);
        }
      }
      if (kept.length != listed.length) await _writeIndex(store, kept);
    } on Object catch (error) {
      _logFailure(_notDeleted, error);
    }
  }

  Future<bool> _insert(
    ISpectReportStore store,
    UnsentReport report,
    String sessionJson,
  ) async {
    if (_store != store) return false;
    if (!_isLoaded) await _load(store);
    final dropped = _reports.skip(maxReports - 1).toList();
    final kept = [report, ..._reports.take(maxReports - 1)]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    try {
      await store.write(report.id, sessionJson);
      await _writeIndex(store, kept);
    } on Object {
      await store.delete(report.id);
      rethrow;
    }
    _setReports(store, kept);
    for (final report in dropped) {
      unawaited(_access(_notDeleted, () => store.delete(report.id)));
    }
    return true;
  }

  Future<void> _remove(ISpectReportStore store, UnsentReport report) async {
    final reports = await _listedIn(store);
    try {
      await store.delete(report.id);
    } finally {
      await _writeIndex(store, _without(reports, report));
    }
    _forget(report);
  }

  Future<List<UnsentReport>> _listedIn(ISpectReportStore store) async =>
      _store == store ? _reports : _readIndex(store);

  void _forget(UnsentReport report) {
    _reports = List.unmodifiable(_without(_reports, report));
    _notify();
  }

  static List<UnsentReport> _without(
    List<UnsentReport> reports,
    UnsentReport report,
  ) => [
    for (final other in reports)
      if (other.id != report.id) other,
  ];

  void _setReports(ISpectReportStore store, List<UnsentReport> reports) {
    if (_store != store) return;
    _reports = List.unmodifiable(reports);
    _notify();
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final result = _lastAccess.then((_) => action());
    _lastAccess = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// Runs [action] after the earlier ones. Returns null when it fails.
  Future<T?> _access<T>(String failure, Future<T> Function() action) async {
    try {
      return await _enqueue(action);
    } on Object catch (error) {
      _logFailure(failure, error);
      return null;
    }
  }

  static void _logFailure(String failure, Object error) =>
      ISpect.loggerIfInitialized?.error('$failure: ${error.runtimeType}');

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    unawaited(flushDraft());
    _isDisposed = true;
    super.dispose();
  }
}
