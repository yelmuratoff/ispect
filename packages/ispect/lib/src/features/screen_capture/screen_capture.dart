import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:ispect/src/common/models/ispect_report_image.dart';
import 'package:ispect/src/features/screen_capture/masking/masking_painting_context.dart';
import 'package:ispect/src/ispect.dart';
import 'package:ispectify/ispectify.dart' show kISpectEnabled;

/// A masked picture of the screen and the time it took to record it.
typedef CapturedScreen = ({ISpectReportImage image, Duration recordTime});

typedef _Recording = ({
  ui.Picture picture,
  int width,
  int height,
  Duration recordTime,
});

/// Takes masked pictures of the box returned by the root callback.
class ScreenCapture {
  ScreenCapture({required RenderBox? Function() root}) : _root = root;

  static const _frameTimeout = Duration(seconds: 2);
  static const _maxHalvings = 3;
  static const _roundingSlack = 1e-6;

  static bool _hasReportedFailure = false;

  final RenderBox? Function() _root;

  /// Records the screen after the next frame and encodes it as a PNG of at most
  /// [maxBytes]. Returns null when there is no picture to give.
  ///
  /// Without [requestFrame] it waits, with no time limit, for a frame that the
  /// app draws by itself.
  Future<CapturedScreen?> take({
    required double pixelRatio,
    required int maxBytes,
    bool requestFrame = true,
  }) async {
    if (!kISpectEnabled) return null;
    final recording = await _recordAfterFrame(pixelRatio, requestFrame);
    if (recording == null) return null;
    try {
      final image = await encode(
        (scale) => _rasterize(recording, scale),
        maxBytes: maxBytes,
      );
      if (image == null) return null;
      return (image: image, recordTime: recording.recordTime);
    } finally {
      recording.picture.dispose();
    }
  }

  /// Encodes the image made by [draw], halving its scale while the PNG is larger
  /// than [maxBytes]. Disposes every image that [draw] returns.
  static Future<ISpectReportImage?> encode(
    ui.Image Function(double scale) draw, {
    required int maxBytes,
  }) async {
    if (!kISpectEnabled) return null;
    try {
      for (var halvings = 0; halvings <= _maxHalvings; halvings++) {
        final image = draw(1 / (1 << halvings));
        final ByteData? data;
        try {
          data = await image.toByteData(format: ui.ImageByteFormat.png);
        } finally {
          image.dispose();
        }
        if (data == null) return null;
        if (data.lengthInBytes <= maxBytes) {
          return ISpectReportImage.tryParse(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          );
        }
      }
    } on Object catch (error) {
      _reportFailure(error);
    }
    return null;
  }

  Future<_Recording?> _recordAfterFrame(double pixelRatio, bool requestFrame) {
    final result = Completer<_Recording?>();
    final timeout = requestFrame
        ? Timer(_frameTimeout, () => result.complete(null))
        : null;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (result.isCompleted) return;
      timeout?.cancel();
      result.complete(_record(pixelRatio));
    });
    if (requestFrame) SchedulerBinding.instance.scheduleFrame();
    return result.future;
  }

  _Recording? _record(double pixelRatio) {
    try {
      final root = _root();
      if (root == null || !root.attached || !root.hasSize) return null;
      final size = root.size;
      if (size.isEmpty || !size.isFinite) return null;
      final ratio = [
        pixelRatio,
        ISpectReportImage.maxDimension / size.width,
        ISpectReportImage.maxDimension / size.height,
        math.sqrt(ISpectReportImage.maxPixels / (size.width * size.height)),
      ].reduce(math.min);
      if (!(ratio > 0)) return null;
      final stopwatch = Stopwatch()..start();
      final picture = recordMasked(root, pixelRatio: ratio);
      stopwatch.stop();
      return (
        picture: picture,
        width: _wholePixels(size.width * ratio),
        height: _wholePixels(size.height * ratio),
        recordTime: stopwatch.elapsed,
      );
    } on Object catch (error) {
      _reportFailure(error);
      return null;
    }
  }

  static ui.Image _rasterize(_Recording recording, double scale) {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..scale(scale)
      ..drawPicture(recording.picture);
    final scaled = recorder.endRecording();
    try {
      return scaled.toImageSync(
        _wholePixels(recording.width * scale),
        _wholePixels(recording.height * scale),
      );
    } finally {
      scaled.dispose();
    }
  }

  static int _wholePixels(double length) =>
      math.max(1, (length + _roundingSlack).floor());

  static void _reportFailure(Object error) {
    if (_hasReportedFailure) return;
    _hasReportedFailure = true;
    ISpect.loggerIfInitialized?.warning(
      'Screen capture failed: ${error.runtimeType}',
    );
  }
}
