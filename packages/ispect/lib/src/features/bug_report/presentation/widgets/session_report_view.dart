import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/report_image_view.dart';
import 'package:ispect/src/features/bug_report/services/session_file_loader.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:ispect/src/features/replay/replay_player.dart';
import 'package:material_ui/material_ui.dart';

/// The report of a session: its texts, its context and its steps.
///
/// Every text comes from the file and is shown as plain text.
class SessionReportView extends StatelessWidget {
  const SessionReportView({
    required this.file,
    required this.report,
    required this.logsById,
    required this.onOpenLog,
    this.note,
    super.key,
  });

  final SessionFile file;
  final ISpectBugReport report;
  final Map<String, ISpectLogData> logsById;
  final ValueChanged<ISpectLogData> onOpenLog;
  final Widget? note;

  static String _stamp(DateTime time) =>
      time.toIso8601String().substring(0, 19).replaceFirst('T', ' ');

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final style = TextStyle(color: context.appTheme.textColor);
    final from = report.from;
    final createdAt = _stamp(report.createdAt);
    final texts = SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      sliver: SliverList.list(
        children: [
          if (note case final note?) ...[note, const Gap(12)],
          if (file.logs.isEmpty) ...[
            Text(l10n.sessionEmpty, style: style),
            const Gap(12),
          ],
          _Heading(l10n.bugReportWhatHappened),
          Text(report.whatHappened, style: style),
          const Gap(16),
          if (report.expected.trim().isNotEmpty) ...[
            _Heading(l10n.bugReportExpected),
            Text(report.expected, style: style),
            const Gap(16),
          ],
          if (report.screenshot case final screenshot?) ...[
            _Heading(l10n.reportScreenshot),
            ReportImageView(
              image: screenshot,
              semanticsLabel: l10n.reportScreenshot,
            ),
            const Gap(16),
          ],
          _Heading(l10n.sessionContext),
          Text(
            from == null ? createdAt : '${_stamp(from)} – $createdAt',
            textDirection: TextDirection.ltr,
            style: style,
          ),
          for (final MapEntry(:key, :value) in file.hostMetadata)
            Text(
              '$key: $value',
              textDirection: TextDirection.ltr,
              style: style,
            ),
          const Gap(16),
          if (report.activeChanges.isNotEmpty) ...[
            _Heading(l10n.bugReportChanges),
            for (final change in report.activeChanges)
              Text(change, textDirection: TextDirection.ltr, style: style),
            const Gap(16),
          ],
          _Heading(l10n.bugReportStepCount(report.steps.length)),
          if (report.steps.isEmpty) Text(l10n.stepsEmpty, style: style),
        ],
      ),
    );

    if (report.frames.isNotEmpty) {
      return ReplayLayout(
        frames: report.frames,
        steps: report.steps,
        header: [texts],
        onOpenStep: _openStep,
      );
    }
    return CustomScrollView(
      slivers: [
        texts,
        SliverList.builder(
          itemCount: report.steps.length,
          itemBuilder: (context, index) {
            final step = report.steps[index];
            return StepTile(
              number: index + 1,
              step: step,
              onTap: _openStep(step),
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
      ],
    );
  }

  VoidCallback? _openStep(SessionStep step) {
    final log = logsById[step.logId];
    return log == null ? null : () => onOpenLog(log);
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: context.appTheme.textColor,
        ),
      ),
    ),
  );
}
