import 'package:ispect/src/common/models/ispect_report_image.dart';
import 'package:meta/meta.dart';

/// One picture of the replay in a bug report.
@immutable
final class ISpectReplayFrame {
  const ISpectReplayFrame({required this.time, required this.image});

  /// When the picture was taken.
  final DateTime time;

  /// The picture of the screen.
  final ISpectReportImage image;
}
