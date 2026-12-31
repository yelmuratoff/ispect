import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/controllers/export_controller.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/models/export_format.dart';
import 'package:ispect/src/common/services/session_steps_service.dart';
import 'package:ispect/src/common/widgets/export_sheet.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/steps_view.dart';
import 'package:material_ui/material_ui.dart';

/// Shares, saves or copies the steps as a numbered Markdown list.
class ISpectShareStepsBottomSheet {
  const ISpectShareStepsBottomSheet({required this.steps, this.onShare});

  final SessionStepList steps;
  final ISpectShareCallback? onShare;

  Future<void> show(BuildContext context) {
    final l10n = context.ispectL10n;
    final controller = ExportController(
      availableFormats: const [ExportFormat.markdown],
      onShare: onShare ?? context.iSpect.options.onShare,
    );

    return ISpectExportSheet.show(
      context,
      controller: controller,
      subtitle: stepsSummaryOf(l10n, steps),
      downloadLabel: l10n.bugReportSave,
      copyLabel: l10n.stepsCopyMarkdown,
      contentBuilder: (_, {required action, redactKeys}) async =>
          SessionSteps.toMarkdown(steps.steps),
    ).whenComplete(controller.dispose);
  }
}
