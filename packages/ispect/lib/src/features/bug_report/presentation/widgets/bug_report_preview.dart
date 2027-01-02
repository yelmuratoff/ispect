import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/ispect_reveal.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/presentation/report_metadata_lines.dart';
import 'package:ispect/src/features/bug_report/presentation/report_summaries.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_actions.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_row.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_window_selector.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:ispect/src/features/replay/replay_player.dart';
import 'package:ispect_list/ispect_list.dart';
import 'package:material_ui/material_ui.dart';

/// The "What is included" card of the form, as a sliver.
class BugReportPreview extends StatelessWidget {
  const BugReportPreview({
    required this.controller,
    required this.isExpanded,
    required this.onToggle,
    required this.isStepsExpanded,
    required this.onToggleSteps,
    required this.setup,
    super.key,
  });

  final BugReportController controller;
  final bool isExpanded;
  final VoidCallback onToggle;
  final bool isStepsExpanded;
  final VoidCallback onToggleSteps;
  final Widget setup;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final steps = controller.contents.steps;

    return DecoratedSliver(
      decoration: ISpectSquircle.decoration(
        color: context.ispectCardColor,
        side: BorderSide(color: context.ispectSubtleBorderColor),
      ),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: BugReportRow(
              identifier: 'ispect-bug-report-included',
              icon: Icons.inventory_2_outlined,
              title: l10n.bugReportIncluded,
              isHeader: true,
              details: [
                if (!isExpanded) reportContentsSummary(controller, l10n),
              ],
              detailsMaxLines: 2,
              isExpanded: isExpanded,
              onPressed: onToggle,
            ),
          ),
          SliverToBoxAdapter(
            child: ISpectReveal(
              isExpanded: isExpanded,
              builder: (context) => _Contents(
                controller: controller,
                isStepsExpanded: isStepsExpanded,
                onToggleSteps: onToggleSteps,
              ),
            ),
          ),
          if (isExpanded && isStepsExpanded)
            SuperSliverList.builder(
              itemCount: steps.length,
              itemBuilder: (context, index) =>
                  StepTile(number: index + 1, step: steps[index], onTap: null),
            ),
          SliverToBoxAdapter(
            child: ISpectReveal(
              isExpanded: isExpanded,
              builder: (context) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BugReportRow(
                    icon: Icons.lock_outline_rounded,
                    details: [
                      '${l10n.bugReportMasked} ${l10n.bugReportTextAsWritten}',
                    ],
                  ),
                  setup,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Contents extends StatelessWidget {
  const _Contents({
    required this.controller,
    required this.isStepsExpanded,
    required this.onToggleSteps,
  });

  final BugReportController controller;
  final bool isStepsExpanded;
  final VoidCallback onToggleSteps;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final contents = controller.contents;
    final longer = controller.window.longer;
    final hasSteps = contents.steps.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BugReportRow(
          icon: Icons.schedule_rounded,
          title: l10n.bugReportWindow,
          child: BugReportWindowSelector(
            selected: controller.window,
            onSelected: controller.isSending ? null : controller.selectWindow,
          ),
        ),
        BugReportRow(
          icon: Icons.receipt_long_rounded,
          title: l10n.logs,
          details: [
            if (contents.logs.isEmpty)
              l10n.bugReportNoEntries
            else
              reportCounts(contents, l10n),
          ],
          child: contents.logs.isNotEmpty || longer == null
              ? null
              : BugReportActions(
                  actions: [
                    BugReportAction(
                      identifier: 'ispect-bug-report-longer-window',
                      icon: Icons.history_rounded,
                      label: l10n.bugReportLongerWindow,
                      onPressed: controller.isSending
                          ? null
                          : () => controller.selectWindow(longer),
                    ),
                  ],
                ),
        ),
        if (controller.replayFrames.isNotEmpty)
          _ReplayRow(controller: controller),
        _MetadataRow(controller: controller),
        if (controller.activeChanges.isNotEmpty)
          BugReportRow(
            icon: Icons.tune_rounded,
            title: l10n.bugReportChanges,
            details: controller.activeChanges,
            detailsDirection: TextDirection.ltr,
          ),
        BugReportRow(
          identifier: 'ispect-bug-report-steps',
          icon: Icons.format_list_numbered_rounded,
          title: l10n.bugReportStepCount(contents.steps.length),
          isExpanded: hasSteps ? isStepsExpanded : null,
          onPressed: hasSteps ? onToggleSteps : null,
        ),
      ],
    );
  }
}

class _ReplayRow extends StatelessWidget {
  const _ReplayRow({required this.controller});

  final BugReportController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    return BugReportRow(
      icon: Icons.movie_outlined,
      title: l10n.replayTitle,
      details: [?reportReplayLength(controller.contents)],
      trailing: Material(
        type: MaterialType.transparency,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              identifier: 'ispect-bug-report-replay-play',
              child: IconButton(
                style: IconButton.styleFrom(
                  minimumSize: context.ispectMinButtonSize,
                  foregroundColor: context.appTheme.textColor,
                ),
                icon: const Icon(Icons.play_circle_outline_rounded),
                tooltip: l10n.replayPlay,
                onPressed: () => _play(context),
              ),
            ),
            MergeSemantics(
              child: Semantics(
                identifier: 'ispect-bug-report-replay',
                label: l10n.replayTitle,
                child: Switch(
                  value: controller.includesReplay,
                  onChanged: controller.isSending
                      ? null
                      : (value) => controller.includesReplay = value,
                ),
              ),
            ),
          ],
        ),
      ),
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
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({required this.controller});

  final BugReportController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final state = controller.metadataState;
    final isLoading = state == BugReportMetadataState.loading;
    final lines = switch (state) {
      BugReportMetadataState.loading ||
      BugReportMetadataState.notConfigured => const <String>[],
      BugReportMetadataState.failed => [l10n.bugReportMetadataFailed],
      BugReportMetadataState.ready => reportMetadataLines(
        controller.metadataFields,
        l10n,
      ),
    };
    if (lines.isEmpty && !isLoading) return const SizedBox.shrink();
    return BugReportRow(
      icon: Icons.devices_rounded,
      title: l10n.sessionContext,
      details: lines,
      child: isLoading
          ? LinearProgressIndicator(semanticsLabel: l10n.loading)
          : null,
    );
  }
}
