import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_reveal.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_row.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_setup_line.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/steps_view.dart';
import 'package:material_ui/material_ui.dart';

const bugReportMetadataSetupLine =
    "ISpectOptions(metadataProvider: () => const ISpectMetadata(appName: 'My App'))";

const bugReportSendSetupLine =
    'ISpectOptions(onSendReport: (request) async { /* send request.markdown and request.sessionJson */ return null; })';

const bugReportShareSetupLine =
    'ISpectOptions(onShare: (request) async { /* send request.filePaths */ })';

/// The code that adds what the report lacks, folded until it is asked for.
class BugReportSetup extends StatelessWidget {
  const BugReportSetup({
    required this.needsMetadata,
    required this.needsTaps,
    required this.needsShare,
    required this.isExpanded,
    required this.onToggle,
    super.key,
  });

  final bool needsMetadata;
  final bool needsTaps;
  final bool needsShare;
  final bool isExpanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    if (!needsMetadata && !needsTaps && !needsShare) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BugReportRow(
          identifier: 'ispect-bug-report-setup',
          icon: Icons.code_rounded,
          title: context.ispectL10n.bugReportSetup,
          isExpanded: isExpanded,
          onPressed: onToggle,
        ),
        ISpectReveal(
          isExpanded: isExpanded,
          builder: (context) => Padding(
            padding: const EdgeInsets.fromLTRB(
              BugReportRow.inset,
              0,
              BugReportRow.inset,
              BugReportRow.inset,
            ),
            child: _SetupLines(setup: this),
          ),
        ),
      ],
    );
  }
}

class _SetupLines extends StatelessWidget {
  const _SetupLines({required this.setup});

  final BugReportSetup setup;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final style = TextStyle(color: context.appTheme.textColor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (setup.needsMetadata) ...[
          Text(l10n.bugReportNoMetadata, style: style),
          const Gap(4),
          const BugReportSetupLine(
            line: bugReportMetadataSetupLine,
            identifier: 'ispect-bug-report-metadata-setup-copy',
          ),
          const Gap(12),
        ],
        if (setup.needsTaps) ...[
          Text('${l10n.stepsTapsOff}. ${l10n.stepsTapsOffHint}', style: style),
          const Gap(4),
          const BugReportSetupLine(
            line: stepsSetupLine,
            identifier: 'ispect-steps-setup-copy',
          ),
          const Gap(12),
        ],
        if (setup.needsShare) ...[
          Text(l10n.bugReportShareSetup, style: style),
          const Gap(4),
          const BugReportSetupLine(
            line: bugReportSendSetupLine,
            identifier: 'ispect-bug-report-send-setup-copy',
          ),
          const Gap(8),
          const BugReportSetupLine(
            line: bugReportShareSetupLine,
            identifier: 'ispect-bug-report-share-setup-copy',
          ),
        ],
      ],
    );
  }
}
