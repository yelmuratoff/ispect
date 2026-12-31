import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_empty_view.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_page_width.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/common/widgets/undo_snack_bar.dart';
import 'package:ispect/src/features/network_rules/controllers/network_rules_controller.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/network_rule_editor_screen.dart';
import 'package:ispect/src/features/network_rules/presentation/widgets/network_rule_switch.dart';
import 'package:ispect/src/features/tools/presentation/widgets/tool_setup_line.dart';
import 'package:material_ui/material_ui.dart';

/// Switches the offline and slow network presets and lists the other rules.
class NetworkRulesScreen extends StatefulWidget {
  const NetworkRulesScreen({this.rules, super.key});

  final ISpectNetworkRules? rules;

  static Route<void> route({
    required ISpectScopeModel model,
    ISpectNetworkRules? rules,
  }) => MaterialPageRoute<void>(
    builder: (_) => ISpectScopeController(
      model: model,
      child: NetworkRulesScreen(rules: rules),
    ),
    settings: const RouteSettings(name: 'ISpect Network Rules'),
  );

  @override
  State<NetworkRulesScreen> createState() => _NetworkRulesScreenState();
}

class _NetworkRulesScreenState extends State<NetworkRulesScreen> {
  late final NetworkRulesController _controller = NetworkRulesController(
    rules: widget.rules,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ISpectThemeScope(
    child: Builder(
      builder: (context) => ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => _buildScaffold(context),
      ),
    ),
  );

  Widget _buildScaffold(BuildContext context) {
    final l10n = context.ispectL10n;
    final customRules = _controller.customRules;
    return Scaffold(
      backgroundColor: context.ispectThemeBackground,
      appBar: ISpectFlatAppBar(
        title: ISpectAppBarTitle(child: Text(l10n.networkRules)),
        leading: const ISpectAppBarBackButton(),
        actions: [
          ISpectAppBarIconButton(
            icon: Icons.add_rounded,
            tooltip: l10n.networkRuleNew,
            onPressed: () =>
                NetworkRuleEditorScreen.open(context, rules: widget.rules),
          ),
          if (_controller.rules.isNotEmpty)
            ISpectAppBarIconButton(
              icon: Icons.restart_alt_rounded,
              tooltip: l10n.resetAll,
              onPressed: _resetAll,
            ),
        ],
      ),
      body: SafeArea(
        child: ISpectPageWidth(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (_controller.hasClients) ...[
                NetworkRuleSwitch(
                  identifier: 'ispect-tools-offline',
                  title: l10n.networkRuleOffline,
                  value: _controller.isOffline,
                  onChanged: (on) => _controller.setOffline(enabled: on),
                  pin: _pinButton(_controller.offlineRule),
                ),
                const Gap(8),
                NetworkRuleSwitch(
                  identifier: 'ispect-tools-slow',
                  title: l10n.networkRuleSlow,
                  value: _controller.isSlow,
                  onChanged: (on) => _controller.setSlow(enabled: on),
                  pin: _pinButton(_controller.slowRule),
                ),
              ] else
                ToolSetupLine(
                  description: l10n.networkRulesSetup,
                  setup: networkRulesSetupLines,
                ),
              const Gap(16),
              if (customRules.isEmpty)
                ISpectEmptyView(
                  icon: Icons.rule_rounded,
                  title: l10n.networkRulesEmpty,
                  hint: l10n.networkRulesEmptyHint,
                )
              else
                for (final rule in customRules) ...[
                  NetworkRuleSwitch(
                    title: rule.name,
                    subtitle: [
                      _summary(rule.action),
                      l10n.networkRuleCalls(_controller.callsOf(rule.id)),
                      if (_controller.canPin &&
                          !ISpectNetworkRules.isPinnable(rule))
                        l10n.networkRulePinUnavailable,
                    ].join('\n'),
                    pin: _pinButton(rule),
                    value: rule.enabled,
                    onChanged: (value) {
                      _controller.setEnabled(rule.id, enabled: value);
                    },
                    onEdit: () => NetworkRuleEditorScreen.open(
                      context,
                      rule: rule,
                      rules: widget.rules,
                    ),
                    onRemove: () => _remove(rule),
                  ),
                  const Gap(8),
                ],
            ],
          ),
        ),
      ),
    );
  }

  void _remove(NetworkRule rule) {
    final l10n = context.ispectL10n;
    final undo = _controller.undoPoint();
    _controller.remove(rule.id);
    _offerUndo(
      ScaffoldMessenger.maybeOf(context),
      l10n,
      message: l10n.networkRuleRemoved,
      undo: undo,
    );
  }

  Future<void> _resetAll() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = context.ispectL10n;
    final undo = _controller.undoPoint();
    final reset = await _controller.resetChanges();
    if (reset) {
      _offerUndo(
        messenger,
        l10n,
        message: l10n.networkRulesWereReset,
        undo: undo,
      );
      return;
    }
    if (messenger == null || !messenger.mounted) return;
    unawaited(
      ISpectToaster.showErrorToast(
        null,
        title: l10n.resetFailed,
        messenger: messenger,
      ),
    );
  }

  static void _offerUndo(
    ScaffoldMessengerState? messenger,
    ISpectGeneratedLocalization l10n, {
    required String message,
    required Future<bool> Function() undo,
  }) {
    if (messenger == null || !messenger.mounted) return;
    showUndoSnackBar(
      messenger,
      message: message,
      undoLabel: l10n.screenshotEditorUndo,
      undoFailedMessage: l10n.networkRulePinFailed,
      undo: undo,
    );
  }

  Widget? _pinButton(NetworkRule? rule) {
    if (rule == null || !_controller.canPin) return null;
    final l10n = context.ispectL10n;
    final pinnable = ISpectNetworkRules.isPinnable(rule);
    return Semantics(
      identifier: 'ispect-tools-pin-${rule.id}',
      child: IconButton(
        isSelected: _controller.isPinned(rule.id),
        icon: const Icon(Icons.push_pin_outlined),
        selectedIcon: const Icon(Icons.push_pin_rounded),
        tooltip: pinnable
            ? l10n.networkRulePin
            : l10n.networkRulePinUnavailable,
        onPressed: pinnable ? () => _togglePin(rule) : null,
      ),
    );
  }

  Future<void> _togglePin(NetworkRule rule) async {
    final l10n = context.ispectL10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final pinned = !_controller.isPinned(rule.id);
    final saved = await _controller.setPinned(rule.id, pinned: pinned);
    if (messenger == null || !messenger.mounted) return;
    if (!saved) {
      unawaited(
        ISpectToaster.showErrorToast(
          null,
          title: l10n.networkRulePinFailed,
          messenger: messenger,
        ),
      );
    } else if (pinned &&
        rule.action is NetworkRespondAction &&
        _controller.takeResponseNotice()) {
      unawaited(
        ISpectToaster.showInfoToast(
          null,
          title: l10n.networkRulePinSaved,
          messenger: messenger,
        ),
      );
    }
  }

  String _summary(NetworkRuleAction action) {
    final l10n = context.ispectL10n;
    switch (action) {
      case NetworkDelayAction(:final delay):
        return l10n.networkRuleDelaySummary(l10n.durationLabel(delay));
      case NetworkFailAction(kind: NetworkFailureKind.noConnection):
        return l10n.networkRuleNoConnectionSummary;
      case NetworkFailAction(kind: NetworkFailureKind.timeout):
        return l10n.networkRuleTimeoutSummary;
      case NetworkRespondAction(:final statusCode):
        return l10n.networkRuleRespondSummary(statusCode);
      case NetworkPauseAction():
        return l10n.networkRulePauseSummary;
    }
  }
}
