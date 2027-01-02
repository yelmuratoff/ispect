import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/utils/resource_limits.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';

/// Whether the screen that was open has a picture to add.
enum ScreenshotState { capturing, available, unavailable }

/// Takes the picture of the screen that was open and holds the one that was
/// added to the draft.
final class ReportScreenshot {
  ReportScreenshot({
    required ScreenCapture? capture,
    required VoidCallback onChanged,
  }) : _capture = capture,
       _onChanged = onChanged;

  static const _captureTimeout = Duration(seconds: 10);
  static const _budgetShare = 8;

  final ScreenCapture? _capture;
  final VoidCallback _onChanged;

  Timer? _timer;
  ScreenshotState _state = ScreenshotState.unavailable;
  ISpectReportImage? _candidate;
  ISpectReportImage? _added;
  int _opening = 0;
  int _addedOpening = 0;

  ScreenshotState get state => _state;

  /// The picture of the screen that was open, held while the form is open.
  ISpectReportImage? get candidate => _candidate;

  /// The picture added to the draft.
  ISpectReportImage? get added => _added;

  /// Identifies the latest opening of the form.
  int get opening => _opening;

  /// The most bytes the picture of a draft may take.
  int get maxBytes =>
      ISpectResourceLimits.current.maxExportDocumentBytes ~/ _budgetShare;

  /// Whether the draft holds a picture of another screen than the one that was
  /// open this time.
  bool get canUseCurrentScreen {
    final candidate = _candidate;
    final added = _added;
    return candidate != null &&
        added != null &&
        _addedOpening != _opening &&
        !listEquals(candidate.png, added.png);
  }

  Future<void> take(double pixelRatio) async {
    final opening = ++_opening;
    _timer?.cancel();
    _candidate = null;
    final capture = _capture;
    if (capture == null) {
      _state = ScreenshotState.unavailable;
      return;
    }
    _state = ScreenshotState.capturing;
    _timer = Timer(_captureTimeout, () => _finish(opening, null));
    ISpectReportImage? image;
    try {
      final captured = await capture.take(
        pixelRatio: pixelRatio,
        maxBytes: maxBytes,
      );
      image = captured?.image;
    } on Object {
      image = null;
    }
    _finish(opening, image);
  }

  void _finish(int opening, ISpectReportImage? image) {
    if (opening != _opening || _state != ScreenshotState.capturing) return;
    _timer?.cancel();
    _candidate = image;
    _state = image == null
        ? ScreenshotState.unavailable
        : ScreenshotState.available;
    _onChanged();
  }

  void addCandidate() {
    final candidate = _candidate;
    if (candidate == null) return;
    _added = candidate;
    _addedOpening = _opening;
    _onChanged();
  }

  /// Adds a picture that is not of the screen that was open.
  void addOther(ISpectReportImage image) {
    _added = image;
    _addedOpening = 0;
    _onChanged();
  }

  /// Puts the edited [image] in the place of the added one.
  void replace(ISpectReportImage image) {
    if (identical(_candidate, _added)) _candidate = image;
    _added = image;
    _onChanged();
  }

  void remove() {
    if (_added == null) return;
    _added = null;
    _onChanged();
  }

  /// Drops the picture of a draft that was sent, without a notification.
  void clear() => _added = null;

  /// Drops what only the open form holds.
  void close() {
    _opening++;
    _timer?.cancel();
    _candidate = null;
    _state = ScreenshotState.unavailable;
  }

  void dispose() => _timer?.cancel();
}
