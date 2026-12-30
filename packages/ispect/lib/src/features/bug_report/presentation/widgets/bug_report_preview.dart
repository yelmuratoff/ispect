import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_setup_line.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/steps_view.dart';
import 'package:ispect/src/features/replay/replay_player.dart';
import 'package:material_ui/material_ui.dart';

const bugReportMetadataSetupLine =
    "ISpectOptions(metadataProvider: () => const ISpectMetadata(appName: 'My App'))";

/// The "What is included" part of the form, as a sliver.
class BugReportPreview extends StatelessWidget {
  const BugReportPreview({
    required this.controller,
    required this.recordsTaps,
    required this.recordsScreen,
    required this.isStepsExpanded,
    required this.onToggleSteps,
    super.key,
  });

  final BugReportController controller;
  final bool recordsTaps;
  final bool recordsScreen;
  final bool isStepsExpanded;
  final VoidCallback onToggleSteps;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final color = context.appTheme.textColor;
    final contents = controller.contents;
    final longer = controller.window.longer;
    final style = TextStyle(color: color);

    return SliverMainAxisGroup(
      slivers: [
        SliverList.list(
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.bugReportIncluded,
                style: TextStyle(fontWeight: FontWeight.w700, color: color),
              ),
            ),
            const Gap(8),
            if (contents.logs.isEmpty) ...[
              Text(l10n.bugReportNoEntries, style: style),
              if (longer != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Semantics(
                    identifier: 'ispect-bug-report-longer-window',
                    child: TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size.square(
                          kMinInteractiveDimension,
                        ),
                      ),
                      onPressed: controller.isSending
                          ? null
                          : () => controller.selectWindow(longer),
                      child: Text(l10n.bugReportLongerWindow),
                    ),
                  ),
                ),
            ] else ...[
              Text(l10n.logCount(contents.logs.length), style: style),
              Text(l10n.bugReportRequestCount(contents.requests), style: style),
              Text(l10n.errorCount(contents.errors), style: style),
            ],
            if (recordsScreen) _replay(context),
            if (recordsScreen && controller.replayFrames.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Semantics(
                  identifier: 'ispect-bug-report-replay-play',
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size.square(kMinInteractiveDimension),
                      foregroundColor: color,
                    ),
                    onPressed: () => _play(context),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(l10n.replayPlay),
                  ),
                ),
              ),
            const Gap(8),
            ..._metadata(context),
            const Gap(8),
            Text(l10n.bugReportMasked, style: style),
            const Gap(4),
            Text(l10n.bugReportTextAsWritten, style: style),
            const Gap(8),
            if (!recordsTaps) ...[
              Text(l10n.stepsTapsOff, style: style),
              Text(l10n.stepsTapsOffHint, style: style),
              const Gap(4),
              const StepsSetupLine(),
              const Gap(8),
            ],
            if (controller.activeChanges.isNotEmpty) ...[
              Semantics(
                header: true,
                child: Text(
                  l10n.bugReportChanges,
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
              ),
              const Gap(4),
              for (final change in controller.activeChanges)
                Text(change, textDirection: TextDirection.ltr, style: style),
              const Gap(8),
            ],
            Semantics(
              identifier: 'ispect-bug-report-steps',
              expanded: isStepsExpanded,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: const Size.square(kMinInteractiveDimension),
                  alignment: AlignmentDirectional.centerStart,
                  foregroundColor: color,
                ),
                onPressed: contents.steps.isEmpty ? null : onToggleSteps,
                icon: Icon(
                  isStepsExpanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                ),
                label: Text(l10n.bugReportStepCount(contents.steps.length)),
              ),
            ),
          ],
        ),
        if (isStepsExpanded)
          SliverList.builder(
            itemCount: contents.steps.length,
            itemBuilder: (context, index) => StepTile(
              number: index + 1,
              step: contents.steps[index],
              onTap: null,
            ),
          ),
      ],
    );
  }

  void _play(BuildContext context) {
    final model = ISpect.read(context);
    final frames = controller.replayFrames;
    final steps = controller.contents.steps;
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ISpectScopeController(
            model: model,
            child: ReplayScreen(frames: frames, steps: steps),
          ),
          settings: const RouteSettings(name: 'ISpect Replay'),
        ),
      ),
    );
  }

  Widget _replay(BuildContext context) {
    final count = controller.replayFrames.length;
    final duration = controller.contents.replayDuration;
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return Semantics(
      identifier: 'ispect-bug-report-replay',
      child: Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            context.ispectL10n.bugReportReplay(
              count,
              '${duration.inMinutes}:$seconds',
            ),
            style: TextStyle(color: context.appTheme.textColor),
          ),
          value: controller.includesReplay && count > 0,
          onChanged: controller.isSending || count == 0
              ? null
              : (value) => controller.includesReplay = value,
        ),
      ),
    );
  }

  List<Widget> _metadata(BuildContext context) {
    final l10n = context.ispectL10n;
    final style = TextStyle(color: context.appTheme.textColor);
    return switch (controller.metadataState) {
      BugReportMetadataState.loading => [
        LinearProgressIndicator(semanticsLabel: l10n.loading),
      ],
      BugReportMetadataState.failed => [
        Text(l10n.bugReportMetadataFailed, style: style),
      ],
      BugReportMetadataState.notConfigured => [
        Text(l10n.bugReportNoMetadata, style: style),
        const Gap(4),
        const BugReportSetupLine(
          line: bugReportMetadataSetupLine,
          identifier: 'ispect-bug-report-metadata-setup-copy',
        ),
      ],
      BugReportMetadataState.ready => [
        for (final MapEntry(:key, :value) in controller.metadataFields.entries)
          Text('$key: $value', textDirection: TextDirection.ltr, style: style),
      ],
    };
  }
}
