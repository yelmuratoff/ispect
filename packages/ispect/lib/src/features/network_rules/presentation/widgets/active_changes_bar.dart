import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/network_rules/controllers/network_rules_controller.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/network_rules_screen.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/paused_request_screen.dart';
import 'package:material_ui/material_ui.dart';

/// The name of [rule] as shown to the user; presets are localized.
String networkRuleDisplayName(
  NetworkRule rule,
  ISpectGeneratedLocalization l10n,
) {
  if (rule.id == NetworkRulesController.offlineId) {
    return l10n.networkRuleOffline;
  }
  if (rule.id == NetworkRulesController.slowId) return l10n.networkRuleSlow;
  return rule.name;
}

/// Says that network rules are changing requests. Empty when none is enabled.
class ActiveChangesBar extends StatefulWidget {
  const ActiveChangesBar({this.rules, super.key});

  final ISpectNetworkRules? rules;

  @override
  State<ActiveChangesBar> createState() => _ActiveChangesBarState();
}

class _ActiveChangesBarState extends State<ActiveChangesBar> {
  late final NetworkRulesController _controller = NetworkRulesController(
    rules: widget.rules,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openRules() => Navigator.of(context).push(
    NetworkRulesScreen.route(model: ISpect.read(context), rules: widget.rules),
  );

  void _openPaused() => Navigator.of(context).push(
    PausedRequestScreen.route(model: ISpect.read(context), rules: widget.rules),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) =>
        _controller.activeCount == 0 ? const SizedBox.shrink() : _bar(context),
  );

  Widget _bar(BuildContext context) {
    final l10n = context.ispectL10n;
    final names = _controller.namedActiveRules
        .map((rule) => networkRuleDisplayName(rule, l10n))
        .join(', ');
    final rest = _controller.unnamedActiveCount;
    final summary = rest > 0
        ? l10n.activeNetworkRulesMore(names, rest)
        : l10n.activeNetworkRules(names);
    final background =
        ISpect.read(context).theme.background?.resolve(context) ??
        context.appTheme.scaffoldBackgroundColor;

    return Material(
      color: Color.alphaBlend(
        JsonColors.statusWarning.withValues(alpha: 0.16),
        background,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _rulesRow(context, summary),
          if (_controller.pausedCount > 0)
            TextButton.icon(
              style: TextButton.styleFrom(
                minimumSize: const Size.square(kMinInteractiveDimension),
                foregroundColor: context.appTheme.textColor,
              ),
              onPressed: _openPaused,
              icon: const Icon(Icons.pause_circle_outline_rounded, size: 18),
              label: Text(l10n.pausedRequestsCount(_controller.pausedCount)),
            ),
        ],
      ),
    );
  }

  Widget _rulesRow(BuildContext context, String summary) {
    final l10n = context.ispectL10n;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            liveRegion: true,
            button: true,
            label: summary,
            onTap: _openRules,
            excludeSemantics: true,
            child: InkWell(
              onTap: _openRules,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: kMinInteractiveDimension,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.rule_rounded,
                        size: 18,
                        color: context.appTheme.textColor,
                      ),
                      const Gap(8),
                      Expanded(
                        child: Text(
                          summary,
                          style: TextStyle(
                            color: context.appTheme.textColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160),
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size.square(kMinInteractiveDimension),
              foregroundColor: context.appTheme.textColor,
            ),
            onPressed: _controller.reset,
            child: Text(l10n.resetAll, textAlign: TextAlign.center),
          ),
        ),
        const Gap(4),
      ],
    );
  }
}
