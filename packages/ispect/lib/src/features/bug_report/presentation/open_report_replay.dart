import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/replay/replay_player.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the replay and the steps of the draft, at [startAt] when it is given.
///
/// With [canPickFrame], completes with the picture that the tester took.
Future<ISpectReportImage?> openReportReplay(
  BuildContext context,
  BugReportController controller, {
  DateTime? startAt,
  bool canPickFrame = false,
}) {
  final model = ISpect.read(context);
  final frames = controller.replayFrames;
  final steps = controller.contents.steps;
  return Navigator.of(context).push(
    MaterialPageRoute<ISpectReportImage>(
      builder: (_) => ISpectScopeController(
        model: model,
        child: ReplayScreen(
          frames: frames,
          steps: steps,
          canPickFrame: canPickFrame,
          startAt: startAt,
        ),
      ),
      settings: const RouteSettings(name: 'ISpect Replay'),
    ),
  );
}
