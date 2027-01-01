import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/utils/default_curl_redactor.dart';
import 'package:ispect/src/common/widgets/adaptive_sheet.dart';
import 'package:ispect/src/common/widgets/bottom_sheet_header.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_icon_badge.dart';
import 'package:ispect/src/features/bug_report/services/reportable_log.dart';
import 'package:ispect/src/features/http_composer/presentation/screens/http_composer_screen.dart';
import 'package:ispect/src/features/log_viewer/controllers/logs_screen_controller.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/network_rule_editor_screen.dart';
import 'package:material_ui/material_ui.dart';

enum LogContextAction {
  copyMessage,
  share,
  copyCurl,
  editAndResend,
  mockRequest,
  openDetail,
  showRepeats,
  navigationFlow,
  showOnlyType,
  hideType,
  reportBug,
}

Future<void> showLogContextMenu({
  required BuildContext context,
  required Offset position,
  required ISpectLogData data,
  ISpectLogData? correlatedData,
  VoidCallback? onShareTap,
  VoidCallback? onOpenDetail,
  VoidCallback? onNavigationFlowTap,
  LogTypeFilterCallback? onTypeFilterTap,
  int? repeatCount,
  VoidCallback? onShowRepeats,
}) async {
  final l10n = context.ispectL10n;
  final theme = context.iSpect.theme;

  final hasFilterActions = data.key != null && onTypeFilterTap != null;
  final hasNavigationFlow = onNavigationFlowTap != null;
  final canEditResend = HttpComposerScreen.canOpenFromLog(data);
  final mock = NetworkRuleEditorScreen.draftFromLog(data, correlatedData);
  final reportable = reportableLogOf(data, correlated: correlatedData);
  final logKey = data.key;
  final logTitle = theme.getTypeTitle(context, key: logKey) ?? l10n.actions;
  final logDescription = theme.getTypeDescription(context, key: logKey);
  final logIcon = theme.getTypeIcon(context, key: logKey);
  final logColor = theme.getTypeColor(context, key: logKey);

  // Sheet sizing tracks tile count: 3 unconditional tiles (copy, share,
  // expand) plus the conditional ones below.
  final tileCount =
      3 +
      (data.curlCommand != null ? 1 : 0) +
      (canEditResend ? 1 : 0) +
      (mock != null ? 1 : 0) +
      (reportable != null ? 1 : 0) +
      (repeatCount != null ? 1 : 0) +
      (hasNavigationFlow ? 1 : 0) +
      (hasFilterActions ? 2 : 0);
  final estimatedSize = (0.18 + 0.06 * tileCount).clamp(0.32, 0.7);

  final action = await showISpectSheet<LogContextAction>(
    context,
    initialChildSize: estimatedSize,
    maxChildSize: (estimatedSize + 0.1).clamp(0.45, 0.85),
    topOnlyRadius: true,
    builder: (context, scrollController) => SafeArea(
      child: _LogContextMenuSheet(
        hasCurl: data.curlCommand != null,
        hasEditResend: canEditResend,
        hasMock: mock != null,
        hasReportBug: reportable != null,
        hasNavigationFlow: hasNavigationFlow,
        hasFilterActions: hasFilterActions,
        repeatCount: repeatCount,
        l10n: l10n,
        headerTitle: logTitle,
        headerSubtitle: logDescription,
        headerIcon: logIcon,
        headerIconColor: logColor,
        scrollController: scrollController,
      ),
    ),
  );

  if (action == null || !context.mounted) return;

  switch (action) {
    case LogContextAction.copyMessage:
      copyClipboard(context, value: data.toExportMessageText());
    case LogContextAction.share:
      onShareTap?.call();
    case LogContextAction.copyCurl:
      final curl = data.curlCommandWith(redactor: defaultCurlRedactor);
      if (curl != null) copyClipboard(context, value: curl);
    case LogContextAction.editAndResend:
      await HttpComposerScreen.openFromLog(context, data);
    case LogContextAction.mockRequest:
      await NetworkRuleEditorScreen.open(context, rule: mock?.rule);
    case LogContextAction.openDetail:
      onOpenDetail?.call();
    case LogContextAction.showRepeats:
      onShowRepeats?.call();
    case LogContextAction.navigationFlow:
      onNavigationFlowTap?.call();
    case LogContextAction.reportBug:
      ISpect.openBugReport(about: reportable);
    case LogContextAction.showOnlyType:
      final key = data.key;
      if (key != null) onTypeFilterTap?.call(key, LogTypeFilterAction.showOnly);
    case LogContextAction.hideType:
      final key = data.key;
      if (key != null) onTypeFilterTap?.call(key, LogTypeFilterAction.hide);
  }
}

class _LogContextMenuSheet extends StatelessWidget {
  const _LogContextMenuSheet({
    required this.hasCurl,
    required this.hasEditResend,
    required this.hasMock,
    required this.hasReportBug,
    required this.hasNavigationFlow,
    required this.hasFilterActions,
    required this.l10n,
    required this.headerTitle,
    required this.headerIcon,
    this.repeatCount,
    this.headerSubtitle,
    this.headerIconColor,
    this.scrollController,
  });

  final bool hasCurl;
  final bool hasEditResend;
  final bool hasMock;
  final bool hasReportBug;
  final bool hasNavigationFlow;
  final bool hasFilterActions;
  final int? repeatCount;
  final ISpectGeneratedLocalization l10n;
  final String headerTitle;
  final String? headerSubtitle;
  final IconData headerIcon;
  final Color? headerIconColor;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const ISpectDragHandle(),
      const Gap(8),
      ISpectBottomSheetHeader(
        title: headerTitle,
        subtitle: headerSubtitle,
        icon: headerIcon,
        iconColor: headerIconColor,
      ),
      const Gap(8),
      Flexible(
        child: ListView(
          controller: scrollController,
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          children: [
            _ActionTile(
              identifier: 'ispect-log-action-copy',
              icon: Icons.content_copy_rounded,
              label: l10n.copy,
              onTap: () => Navigator.pop(context, LogContextAction.copyMessage),
            ),
            _ActionTile(
              identifier: 'ispect-log-action-share',
              icon: Icons.share_rounded,
              label: l10n.share,
              onTap: () => Navigator.pop(context, LogContextAction.share),
            ),
            if (hasCurl)
              _ActionTile(
                identifier: 'ispect-log-action-copy-curl',
                icon: Icons.terminal_rounded,
                label: l10n.copyAsCurl,
                onTap: () => Navigator.pop(context, LogContextAction.copyCurl),
              ),
            if (hasEditResend)
              _ActionTile(
                identifier: 'ispect-log-action-edit-resend',
                icon: Icons.api_rounded,
                label: l10n.composerEditAndResend,
                onTap: () =>
                    Navigator.pop(context, LogContextAction.editAndResend),
              ),
            if (hasMock)
              _ActionTile(
                identifier: 'ispect-log-action-mock',
                icon: Icons.theater_comedy_rounded,
                label: l10n.networkRuleMock,
                onTap: () =>
                    Navigator.pop(context, LogContextAction.mockRequest),
              ),
            _ActionTile(
              identifier: 'ispect-log-action-open',
              icon: Icons.open_in_full_rounded,
              label: l10n.open,
              onTap: () => Navigator.pop(context, LogContextAction.openDetail),
            ),
            if (hasReportBug)
              _ActionTile(
                identifier: 'ispect-log-action-report-bug',
                icon: Icons.bug_report_outlined,
                label: l10n.bugReport,
                onTap: () => Navigator.pop(context, LogContextAction.reportBug),
              ),
            if (repeatCount case final count?)
              _ActionTile(
                identifier: 'ispect-log-action-show-repeats',
                icon: Icons.repeat_rounded,
                label: l10n.showAllRepeats(count),
                onTap: () =>
                    Navigator.pop(context, LogContextAction.showRepeats),
              ),
            if (hasNavigationFlow)
              _ActionTile(
                identifier: 'ispect-log-action-navigation-flow',
                icon: Icons.compare_arrows_rounded,
                label: l10n.navigationFlow,
                onTap: () =>
                    Navigator.pop(context, LogContextAction.navigationFlow),
              ),
            if (hasFilterActions) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Divider(
                  height: 1,
                  color: context.appTheme.colorScheme.onSurface.withValues(
                    alpha: 0.08,
                  ),
                ),
              ),
              ISpectSectionLabel(title: l10n.filters),
              _ActionTile(
                identifier: 'ispect-log-action-show-only-type',
                icon: Icons.filter_alt_rounded,
                label: l10n.showOnlyThisType,
                onTap: () =>
                    Navigator.pop(context, LogContextAction.showOnlyType),
              ),
              _ActionTile(
                identifier: 'ispect-log-action-hide-type',
                icon: Icons.filter_alt_off_rounded,
                label: l10n.hideThisType,
                onTap: () => Navigator.pop(context, LogContextAction.hideType),
              ),
            ],
          ],
        ),
      ),
    ],
  );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.identifier,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final String identifier;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: ISpectBorderedSurface(
      onTap: onTap,
      backgroundColor: Colors.transparent,
      semanticsLabel: label,
      semanticsIdentifier: identifier,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          ISpectIconBadge(icon: icon, size: ISpectIconBadgeSize.small),
          const Gap(10),
          Expanded(
            child: Text(
              label,
              style: context.appTheme.textTheme.bodyMedium?.copyWith(
                color: context.appTheme.textColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: context.appTheme.textColor.withValues(alpha: 0.3),
          ),
        ],
      ),
    ),
  );
}
