import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/features/network_rules/controllers/network_rules_controller.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/network_rule_editor_screen.dart';
import 'package:material_ui/material_ui.dart';

const double _kContentMaxWidth = 720;

const _dioSetupLine = 'dio.interceptors.add(ISpectDioRulesInterceptor());';
const _httpSetupLine =
    'InterceptedClient.build(client: ISpectHttpRulesClient(http.Client()), '
    'interceptors: [ISpectHttpInterceptor()]);';
const _setupLines = [_dioSetupLine, _httpSetupLine];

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
              onPressed: _controller.reset,
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _kContentMaxWidth),
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (_controller.hasClients) ...[
                  _RuleSwitch(
                    title: l10n.networkRuleOffline,
                    value: _controller.isOffline,
                    onChanged: (on) => _controller.setOffline(enabled: on),
                  ),
                  const Gap(8),
                  _RuleSwitch(
                    title: l10n.networkRuleSlow,
                    value: _controller.isSlow,
                    onChanged: (on) => _controller.setSlow(enabled: on),
                  ),
                ] else ...[
                  Text(l10n.networkRulesSetup),
                  for (final line in _setupLines) ...[
                    const Gap(8),
                    _SetupLine(line: line),
                  ],
                ],
                const Gap(16),
                if (customRules.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      l10n.networkRulesEmpty,
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  for (final rule in customRules) ...[
                    _RuleSwitch(
                      title: rule.name,
                      subtitle: [
                        _summary(rule.action),
                        l10n.networkRuleCalls(_controller.callsOf(rule.id)),
                      ].join('\n'),
                      value: rule.enabled,
                      onChanged: (value) {
                        _controller.setEnabled(rule.id, enabled: value);
                      },
                      onEdit: () => NetworkRuleEditorScreen.open(
                        context,
                        rule: rule,
                        rules: widget.rules,
                      ),
                      onRemove: () => _controller.remove(rule.id),
                    ),
                    const Gap(8),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _summary(NetworkRuleAction action) {
    final l10n = context.ispectL10n;
    switch (action) {
      case NetworkDelayAction(:final delay):
        final duration = '${delay.inMilliseconds} ms';
        return l10n.networkRuleDelaySummary(duration);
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

class _RuleSwitch extends StatelessWidget {
  const _RuleSwitch({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.onEdit,
    this.onRemove,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => ISpectBorderedSurface(
    padding: EdgeInsets.zero,
    child: Material(
      type: MaterialType.transparency,
      child: Row(
        children: [
          Expanded(
            child: SwitchListTile(
              title: Text(title),
              subtitle: subtitle == null ? null : Text(subtitle!),
              value: value,
              onChanged: onChanged,
            ),
          ),
          if (onEdit != null || onRemove != null)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onEdit != null)
                  IconButton(
                    icon: const Icon(Icons.edit_rounded),
                    tooltip: context.ispectL10n.networkRuleEdit,
                    onPressed: onEdit,
                  ),
                if (onRemove != null)
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded),
                    tooltip: context.ispectL10n.networkRuleRemove,
                    onPressed: onRemove,
                  ),
              ],
            ),
        ],
      ),
    ),
  );
}

class _SetupLine extends StatelessWidget {
  const _SetupLine({required this.line});

  final String line;

  @override
  Widget build(BuildContext context) => ISpectBorderedSurface(
    child: Material(
      type: MaterialType.transparency,
      child: Row(
        children: [
          Expanded(
            child: SelectableText(
              line,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy_rounded),
            tooltip: context.ispectL10n.copy,
            onPressed: () => copyClipboard(context, value: line),
          ),
        ],
      ),
    ),
  );
}
