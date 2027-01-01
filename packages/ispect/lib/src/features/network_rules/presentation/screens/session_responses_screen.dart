import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_empty_view.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_page_width.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/common/widgets/repeat_count_badge.dart';
import 'package:ispect/src/common/widgets/undo_snack_bar.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_badges.dart';
import 'package:ispect/src/features/network_rules/controllers/network_rules_controller.dart';
import 'package:ispect/src/features/network_rules/presentation/screens/network_rules_screen.dart';
import 'package:ispect/src/features/network_rules/services/session_responses.dart';
import 'package:material_ui/material_ui.dart';

/// Lists the server responses of a saved session and adds them as rules.
class SessionResponsesScreen extends StatefulWidget {
  const SessionResponsesScreen({required this.logs, this.rules, super.key});

  final List<ISpectLogData> logs;
  final ISpectNetworkRules? rules;

  static Future<void> open(
    BuildContext context, {
    required List<ISpectLogData> logs,
  }) {
    final model = ISpect.read(context);
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ISpectScopeController(
          model: model,
          child: SessionResponsesScreen(logs: logs),
        ),
        settings: const RouteSettings(name: 'ISpect Session Responses'),
      ),
    );
  }

  @override
  State<SessionResponsesScreen> createState() => _SessionResponsesScreenState();
}

class _SessionResponsesScreenState extends State<SessionResponsesScreen> {
  List<SessionResponse>? _responses;
  bool _hasHiddenValues = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final responses = await sessionResponsesOf(widget.logs);
    if (!mounted) return;
    setState(() {
      _responses = responses;
      _hasHiddenValues = responses.any((response) => response.needsValues);
    });
  }

  void _add(List<SessionResponse> responses) {
    final l10n = context.ispectL10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final rules = widget.rules ?? ISpectNetworkRules.shared;
    final restore = networkRulesUndoPoint(rules);
    final hasReplaced = addSessionResponses(responses, rules: rules);
    unawaited(
      Navigator.of(context).pushReplacement(
        NetworkRulesScreen.route(
          model: ISpect.read(context),
          rules: widget.rules,
        ),
      ),
    );
    if (!hasReplaced || messenger == null) return;
    showUndoSnackBar(
      messenger,
      message: l10n.sessionResponsesReplaced,
      undoLabel: l10n.screenshotEditorUndo,
      undoFailedMessage: l10n.networkRulePinFailed,
      undo: () {
        removeSessionResponses(rules);
        return restore();
      },
    );
  }

  @override
  Widget build(BuildContext context) =>
      ISpectThemeScope(child: Builder(builder: _buildScaffold));

  Widget _buildScaffold(BuildContext context) {
    final l10n = context.ispectL10n;
    final responses = _responses;
    return Scaffold(
      backgroundColor: context.ispectThemeBackground,
      appBar: ISpectFlatAppBar(
        title: ISpectAppBarTitle(child: Text(l10n.sessionResponses)),
        leading: const ISpectAppBarBackButton(),
      ),
      body: SafeArea(
        child: ISpectPageWidth(
          child: switch (responses) {
            null => Center(
              child: CircularProgressIndicator(
                semanticsLabel: l10n.sessionLoading,
              ),
            ),
            [] => ISpectEmptyView(
              icon: Icons.inbox_outlined,
              title: l10n.noData,
            ),
            _ => Column(
              children: [
                Expanded(
                  child: _ResponseList(
                    responses: responses,
                    hasHiddenValues: _hasHiddenValues,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Semantics(
                    identifier: 'ispect-session-responses-add',
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: Size.fromHeight(
                          context.ispectMinButtonSize.height,
                        ),
                      ),
                      onPressed: () => _add(responses),
                      icon: const Icon(Icons.add_rounded),
                      label: Text(l10n.sessionResponsesAdd(responses.length)),
                    ),
                  ),
                ),
              ],
            ),
          },
        ),
      ),
    );
  }
}

class _ResponseList extends StatelessWidget {
  const _ResponseList({required this.responses, required this.hasHiddenValues});

  final List<SessionResponse> responses;
  final bool hasHiddenValues;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final style = TextStyle(color: context.appTheme.textColor);
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverList.list(
            children: [
              Text(l10n.sessionResponsesHint, style: style),
              if (hasHiddenValues) ...[
                const Gap(8),
                Text(l10n.sessionResponsesMaskedHint, style: style),
              ],
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          sliver: SliverList.separated(
            itemCount: responses.length,
            itemBuilder: (_, index) => _ResponseRow(responses[index]),
            separatorBuilder: (_, _) => const Gap(8),
          ),
        ),
      ],
    );
  }
}

class _ResponseRow extends StatelessWidget {
  const _ResponseRow(this.response);

  final SessionResponse response;

  @override
  Widget build(BuildContext context) {
    final host = response.rule.match.host;
    final muted = TextStyle(
      color: context.ispectMutedColor,
      fontSize: ISpectFontSize.meta,
    );
    return MergeSemantics(
      child: ISpectBorderedSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              response.rule.name,
              textDirection: TextDirection.ltr,
              style: TextStyle(color: context.appTheme.textColor),
            ),
            if (host != null)
              Text(host, textDirection: TextDirection.ltr, style: muted),
            const Gap(6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusCodeBadge(statusCode: response.statusCode),
                if (response.count > 1) RepeatCountBadge(count: response.count),
                if (response.needsValues)
                  Text(context.ispectL10n.sessionResponsesMasked, style: muted),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
