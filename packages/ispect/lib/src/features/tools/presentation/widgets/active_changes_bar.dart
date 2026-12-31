import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/paused_request_screen.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:ispect/src/features/tools/presentation/screens/tools_screen.dart';
import 'package:material_ui/material_ui.dart';

const double _kSummaryFontSize = 12;

/// Says what ISpect has changed in the app. Empty when nothing is changed.
class ActiveChangesBar extends StatelessWidget {
  const ActiveChangesBar({this.tools, this.opensTools = true, super.key});

  final AppTools? tools;

  /// Whether a tap on the summary opens the Tools screen.
  final bool opensTools;

  @override
  Widget build(BuildContext context) {
    final tools = this.tools ?? ISpect.read(context).tools;
    return ListenableBuilder(
      listenable: tools,
      builder: (context, _) => tools.activeChanges.isEmpty
          ? const SizedBox.shrink()
          : _bar(context, tools),
    );
  }

  Widget _bar(BuildContext context, AppTools tools) {
    final l10n = context.ispectL10n;
    final names = tools.namedChanges
        .map((change) => change.label(l10n))
        .join(', ');
    final rest = tools.unnamedCount;
    final summary = rest > 0
        ? l10n.activeChangesMore(names, rest)
        : l10n.activeChanges(names);
    final background =
        ISpect.read(context).theme.background?.resolve(context) ??
        context.appTheme.scaffoldBackgroundColor;
    final paused = tools.rules.pausedCount;

    final bar = Material(
      color: Color.alphaBlend(
        JsonColors.statusWarning.withValues(alpha: 0.16),
        background,
      ),
      shape: opensTools ? null : ISpectSquircle.border(),
      clipBehavior: opensTools ? Clip.none : Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _summaryRow(context, tools, summary),
          if (paused > 0)
            Semantics(
              identifier: 'ispect-tools-paused',
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: context.ispectMinButtonSize,
                  foregroundColor: context.appTheme.textColor,
                ),
                onPressed: () => Navigator.of(context).push(
                  PausedRequestScreen.route(
                    model: ISpect.read(context),
                    rules: tools.rules.ruleSet,
                  ),
                ),
                icon: const Icon(Icons.pause_circle_outline_rounded, size: 18),
                label: Text(l10n.pausedRequestsCount(paused)),
              ),
            ),
        ],
      ),
    );
    if (opensTools) return bar;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: bar,
    );
  }

  Widget _summaryRow(BuildContext context, AppTools tools, String summary) {
    final l10n = context.ispectL10n;
    final onTap = opensTools
        ? () => unawaited(
            Navigator.of(context).push(
              ToolsScreen.route(model: ISpect.read(context), tools: this.tools),
            ),
          )
        : null;
    final label = Semantics(
      identifier: 'ispect-tools-active-changes',
      container: true,
      liveRegion: true,
      button: onTap != null,
      label: summary,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: context.ispectMinTargetSize),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: context.appTheme.textColor,
                ),
                const Gap(8),
                Expanded(
                  child: Text(
                    summary,
                    style: TextStyle(
                      color: context.appTheme.textColor,
                      fontSize: _kSummaryFontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final reset = Semantics(
      identifier: 'ispect-tools-reset-all',
      child: TextButton(
        style: TextButton.styleFrom(
          minimumSize: context.ispectMinButtonSize,
          foregroundColor: context.appTheme.textColor,
        ),
        onPressed: () => _resetAll(context, tools),
        child: Text(l10n.resetAll, textAlign: TextAlign.center),
      ),
    );
    final hasLargeText =
        MediaQuery.textScalerOf(context).scale(_kSummaryFontSize) >
        _kSummaryFontSize * 1.5;
    if (hasLargeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          label,
          Align(alignment: AlignmentDirectional.centerEnd, child: reset),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: label),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160),
          child: reset,
        ),
        const Gap(4),
      ],
    );
  }

  Future<void> _resetAll(BuildContext context, AppTools tools) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final message = context.ispectL10n.resetFailed;
    final reset = await tools.resetAll();
    if (reset || messenger == null || !messenger.mounted) return;
    unawaited(
      ISpectToaster.showErrorToast(null, title: message, messenger: messenger),
    );
  }
}
