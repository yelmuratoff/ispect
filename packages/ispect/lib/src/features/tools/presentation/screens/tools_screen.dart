import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_nav_row.dart';
import 'package:ispect/src/common/widgets/ispect_page_width.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/features/controls/controls_screen.dart';
import 'package:ispect/src/features/display/display_overrides_screen.dart';
import 'package:ispect/src/features/links/links_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/daily_sessions.dart';
import 'package:ispect/src/features/native_logs/native_logs_section.dart';
import 'package:ispect/src/features/network_rules/controllers/network_rules_controller.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/network_rules_screen.dart';
import 'package:ispect/src/features/network_rules/presentation/widgets/network_rule_switch.dart';
import 'package:ispect/src/features/storage/storage_screen.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:ispect/src/features/tools/presentation/widgets/active_changes_bar.dart';
import 'package:ispect/src/features/tools/presentation/widgets/tool_setup_line.dart';
import 'package:material_ui/material_ui.dart';

/// Everything ISpect can change in the app.
class ToolsScreen extends StatelessWidget {
  const ToolsScreen({this.tools, super.key});

  final AppTools? tools;

  static Route<void> route({
    required ISpectScopeModel model,
    AppTools? tools,
  }) => MaterialPageRoute<void>(
    builder: (_) => ISpectScopeController(
      model: model,
      child: ToolsScreen(tools: tools),
    ),
    settings: const RouteSettings(name: 'ISpect Tools'),
  );

  @override
  Widget build(BuildContext context) {
    final tools = this.tools ?? ISpect.read(context).tools;
    return ISpectThemeScope(
      child: Builder(
        builder: (context) => ListenableBuilder(
          listenable: tools,
          builder: (context, _) => _buildScaffold(context, tools),
        ),
      ),
    );
  }

  Widget _buildScaffold(BuildContext context, AppTools tools) {
    final l10n = context.ispectL10n;
    return Scaffold(
      backgroundColor: context.ispectThemeBackground,
      appBar: ISpectFlatAppBar(
        title: ISpectAppBarTitle(child: Text(l10n.tools)),
        leading: const ISpectAppBarBackButton(),
      ),
      body: SafeArea(
        child: ISpectPageWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ActiveChangesBar(tools: tools, opensTools: false),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(12),
                  children: _entries(context, tools),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _entries(BuildContext context, AppTools tools) {
    final l10n = context.ispectL10n;
    final rules = tools.rules;
    final history = ISpect.loggerIfInitialized?.fileLogHistory;
    return [
      if (rules.hasClients) ...[
        NetworkRuleSwitch(
          identifier: 'ispect-tools-offline',
          title: l10n.networkRuleOffline,
          value: rules.isOffline,
          onChanged: (on) => rules.setOffline(enabled: on),
        ),
        const Gap(8),
        NetworkRuleSwitch(
          identifier: 'ispect-tools-slow',
          title: l10n.networkRuleSlow,
          value: rules.isSlow,
          onChanged: (on) => rules.setSlow(enabled: on),
        ),
      ] else
        ToolSetupLine(
          description: l10n.networkRulesSetup,
          setup: networkRulesSetupLines,
        ),
      if (tools.controls.controls.isNotEmpty) ...[
        const Gap(8),
        ISpectNavRow(
          identifier: 'ispect-tools-controls',
          icon: Icons.toggle_on_outlined,
          title: l10n.controls,
          onTap: () => Navigator.of(context).push(
            ControlsScreen.route(model: ISpect.read(context), tools: tools),
          ),
        ),
      ],
      if (tools.storage.storages.isNotEmpty) ...[
        const Gap(8),
        ISpectNavRow(
          identifier: 'ispect-tools-storage',
          icon: Icons.storage_rounded,
          title: l10n.storage,
          onTap: () => Navigator.of(context).push(
            StorageScreen.route(model: ISpect.read(context), tools: tools),
          ),
        ),
      ],
      if (tools.links.onOpenLink != null) ...[
        const Gap(8),
        ISpectNavRow(
          identifier: 'ispect-tools-links',
          icon: Icons.link_rounded,
          title: l10n.links,
          onTap: () => Navigator.of(
            context,
          ).push(LinksScreen.route(model: ISpect.read(context), tools: tools)),
        ),
      ],
      if (tools.options.displayOverrides) ...[
        const Gap(8),
        ISpectNavRow(
          identifier: 'ispect-tools-display',
          icon: Icons.text_fields_rounded,
          title: l10n.displayOverrides,
          onTap: () => Navigator.of(context).push(
            DisplayOverridesScreen.route(
              model: ISpect.read(context),
              tools: tools,
            ),
          ),
        ),
      ],
      const Gap(8),
      ISpectNavRow(
        identifier: 'ispect-tools-network-rules',
        icon: Icons.rule_rounded,
        title: l10n.networkRules,
        onTap: () => Navigator.of(context).push(
          NetworkRulesScreen.route(
            model: ISpect.read(context),
            rules: rules.ruleSet,
          ),
        ),
      ),
      if (kISpectEnabled)
        if (tools.options.nativeLogs case final source?) ...[
          const Gap(8),
          NativeLogsSection(source: source),
        ],
      if (history != null) ...[
        const Gap(8),
        ISpectNavRow(
          identifier: 'ispect-tools-launches',
          icon: Icons.history_rounded,
          title: l10n.launches,
          onTap: () => DailySessionsScreen(history: history).push(context),
        ),
      ],
    ];
  }
}
