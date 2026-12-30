import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ispect/src/common/controllers/export_controller.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/models/export_format.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/utils/debug_report.dart';
import 'package:ispect/src/common/widgets/adaptive_sheet.dart';
import 'package:ispect/src/common/widgets/bottom_sheet_header.dart';
import 'package:ispect/src/common/widgets/dialogs/toaster.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// A unified bottom sheet for exporting / sharing / copying log data.
///
/// All export-related UI in the app should go through this sheet so that
/// format selection, redaction, and action buttons are consistent.
///
/// The sheet sizes itself to fit its content automatically via [showISpectSheet].
class ISpectExportSheet extends StatelessWidget {
  const ISpectExportSheet({
    required this.controller,
    required this.contentBuilder,
    this.icon = Icons.share_rounded,
    this.subtitle,
    this.downloadLabel,
    this.copyLabel,
    super.key,
  });

  final ExportController controller;
  final ExportContentBuilder contentBuilder;
  final IconData icon;

  final String? subtitle;

  /// Names the download action when the content is not the log file.
  final String? downloadLabel;

  /// Names the copy action when it copies more than a summary.
  final String? copyLabel;

  /// Shows the export sheet sized to its content.
  static Future<void> show(
    BuildContext context, {
    required ExportController controller,
    required ExportContentBuilder contentBuilder,
    IconData icon = Icons.share_rounded,
    String? subtitle,
    String? downloadLabel,
    String? copyLabel,
  }) => showISpectSheet(
    context,
    topOnlyRadius: true,
    builder: (sheetContext, _) => ISpectExportSheet(
      controller: controller,
      contentBuilder: contentBuilder,
      icon: icon,
      subtitle: subtitle,
      downloadLabel: downloadLabel,
      copyLabel: copyLabel,
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ISpectDragHandle(),
          const Gap(8),
          ISpectBottomSheetHeader(
            title: controller.canShare
                ? context.ispectL10n.share
                : context.ispectL10n.export,
            subtitle: subtitle,
            icon: icon,
          ),
          const Gap(16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (controller.availableFormats.length > 1)
                  _FormatChips(controller: controller),
                const Gap(8),
                _ActionButtons(
                  controller: controller,
                  contentBuilder: contentBuilder,
                  downloadLabel:
                      downloadLabel ?? context.ispectL10n.downloadLogsFile,
                  copyLabel:
                      copyLabel ?? context.ispectL10n.copyToClipboardTruncated,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

// ── Format chips ──────────────────────────────────────────────────────────

class _FormatChips extends StatelessWidget {
  const _FormatChips({required this.controller});
  final ExportController controller;

  @override
  Widget build(BuildContext context) {
    final primaryColor = context.ispectPrimaryColor;
    final outlineColor = context.appTheme.colorScheme.onSurface.withValues(
      alpha: 0.12,
    );

    final isExporting = controller.state == ExportState.exporting;
    final l10n = context.ispectL10n;
    final formatHint = switch (controller.selectedFormat) {
      ExportFormat.json => l10n.exportFormatJsonHint,
      ExportFormat.text => l10n.exportFormatTextHint,
      ExportFormat.markdown => l10n.exportFormatMarkdownHint,
      ExportFormat.csv => l10n.exportFormatCsvHint,
      ExportFormat.har => l10n.exportFormatHarHint,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final format in controller.availableFormats)
                Builder(
                  builder: (context) {
                    final isSelected = controller.selectedFormat == format;
                    return ChoiceChip(
                      label: Text(
                        format.label,
                        style: TextStyle(
                          color: isSelected ? primaryColor : null,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                      avatar: Icon(
                        format.icon,
                        size: 16,
                        color: isSelected ? primaryColor : null,
                      ),
                      selected: isSelected,
                      selectedColor: primaryColor.withValues(alpha: 0.18),
                      side: BorderSide(
                        color: isSelected
                            ? primaryColor.withValues(alpha: 0.7)
                            : outlineColor,
                        width: isSelected ? 1.4 : 1,
                      ),
                      showCheckmark: false,
                      onSelected: isExporting
                          ? null
                          : (_) => controller.selectFormat(format),
                      visualDensity: VisualDensity.compact,
                    );
                  },
                ),
            ],
          ),
          const Gap(6),
          Text(
            formatHint,
            style: context.appTheme.textTheme.bodySmall?.copyWith(
              color: context.appTheme.textColor.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Action buttons ────────────────────────────────────────────────────────

class _ActionButtons extends StatelessWidget {
  const _ActionButtons({
    required this.controller,
    required this.contentBuilder,
    required this.downloadLabel,
    required this.copyLabel,
  });

  final ExportController controller;
  final ExportContentBuilder contentBuilder;
  final String downloadLabel;
  final String copyLabel;

  void _closeSheet(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route is ModalBottomSheetRoute) {
      Navigator.of(context).removeRoute(route);
    }
  }

  void _showExportError(
    ScaffoldMessengerState? messenger,
    ISpectGeneratedLocalization l10n,
  ) => unawaited(
    ISpectToaster.showErrorToast(
      null,
      title: l10n.exportFailed,
      messenger: messenger,
    ),
  );

  Future<void> _download(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final capturedL10n = context.ispectL10n;
    final onOpenFile = context.iSpect.options.onOpenFile;

    _closeSheet(context);

    unawaited(
      ISpectToaster.showLoadingToast(
        null,
        title: downloadLabel,
        messenger: messenger,
      ),
    );

    final outcome = await controller.download(contentBuilder);
    if (outcome == ExportState.error) {
      _showExportError(messenger, capturedL10n);
      return;
    }
    final path = controller.resultPath;
    if (path.isEmpty) return;

    if (kIsWeb) {
      unawaited(
        ISpectToaster.showInfoToast(
          null,
          title: downloadLabel,
          messenger: messenger,
        ),
      );
      return;
    }

    final SnackBarAction action;
    if (onOpenFile != null) {
      action = SnackBarAction(
        label: capturedL10n.openPath,
        onPressed: () {
          onOpenFile(path).catchError(
            (Object error) => debugReportFailure('Failed to open file', error),
          );
        },
      );
    } else {
      action = SnackBarAction(
        label: capturedL10n.copyPath,
        onPressed: () {
          copyClipboard(
            null,
            value: path,
            messenger: messenger,
            l10n: capturedL10n,
          );
        },
      );
    }
    final fileName = path.split(RegExp(r'[/\\]')).last;
    unawaited(
      ISpectToaster.showInfoToast(
        null,
        title: capturedL10n.logsFileSaved(fileName),
        duration: const Duration(seconds: 6),
        messenger: messenger,
        action: action,
      ),
    );
  }

  Future<void> _share(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final capturedL10n = context.ispectL10n;
    final outcome = await controller.share(contentBuilder);
    if (context.mounted) _closeSheet(context);
    if (outcome == ExportState.error) {
      _showExportError(messenger, capturedL10n);
    }
  }

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final capturedL10n = context.ispectL10n;
    _closeSheet(context);
    final outcome = await controller.copy(
      contentBuilder,
      messenger: messenger,
      l10n: capturedL10n,
    );
    if (outcome != ExportState.error) return;
    unawaited(
      ISpectToaster.showErrorToast(
        null,
        title: capturedL10n.copyToClipboardFailed,
        messenger: messenger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isExporting = controller.state == ExportState.exporting;
    final l10n = context.ispectL10n;
    final actions = <_ExportActionSpec>[
      if (controller.canShare)
        (icon: Icons.share_rounded, label: l10n.share, run: _share),
      (icon: Icons.download_rounded, label: downloadLabel, run: _download),
      (icon: Icons.copy_rounded, label: copyLabel, run: _copy),
    ];
    final [primary, ...secondary] = actions;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isExporting)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: LinearProgressIndicator(semanticsLabel: l10n.loading),
          ),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: isExporting ? null : () => primary.run(context),
            icon: Icon(primary.icon, size: 18),
            label: Text(primary.label),
          ),
        ),
        const Gap(8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final action in secondary)
              ISpectSheetActionButton(
                icon: action.icon,
                label: action.label,
                onPressed: isExporting ? null : () => action.run(context),
              ),
          ],
        ),
      ],
    );
  }
}

typedef _ExportActionSpec = ({
  IconData icon,
  String label,
  Future<void> Function(BuildContext context) run,
});
