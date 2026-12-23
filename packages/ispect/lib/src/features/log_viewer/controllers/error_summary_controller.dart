import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:ispect/src/common/services/error_summary_service.dart';
import 'package:ispectify/ispectify.dart';

/// Holds the grouped errors of a session for the error summary.
class ErrorSummaryController extends ChangeNotifier implements ISpectObserver {
  /// Summarizes [logs], which don't change.
  ErrorSummaryController.fixed(List<ISpectLogData> logs) : _logger = null {
    _groups = _service.summarize(logs);
  }

  /// Summarizes the history of [logger] and follows its new logs.
  ErrorSummaryController.live(ISpectLogger logger) : _logger = logger {
    _groups = _service.summarize(logger.history);
    _stopObserving = logger.observe(this);
  }

  final ISpectLogger? _logger;
  final _service = ErrorSummaryService();

  ISpectObserverDisposer? _stopObserving;
  bool _isRefreshScheduled = false;
  bool _isDisposed = false;

  late List<ErrorGroup> _groups;

  /// The errors, the most frequent first.
  List<ErrorGroup> get groups => _groups;

  @override
  void onLog(ISpectLogData data) => _scheduleRefresh();

  @override
  void onError(ISpectLogData data) => _scheduleRefresh();

  @override
  void onException(ISpectLogData data) => _scheduleRefresh();

  void _scheduleRefresh() {
    if (_isRefreshScheduled || _isDisposed) return;
    _isRefreshScheduled = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _refresh())
      ..ensureVisualUpdate();
  }

  void _refresh() {
    _isRefreshScheduled = false;
    final logger = _logger;
    if (_isDisposed || logger == null) return;
    _groups = _service.summarize(logger.history);
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _stopObserving?.call();
    super.dispose();
  }
}
