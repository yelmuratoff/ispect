import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/adaptive_sheet.dart';
import 'package:ispect/src/common/widgets/bottom_sheet_header.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_alert_dialog.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_input.dart';
import 'package:ispect/src/common/widgets/ispect_page_width.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/network_rules/controllers/network_rule_editor_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Adds or edits one network rule.
class NetworkRuleEditorScreen extends StatefulWidget {
  const NetworkRuleEditorScreen({this.rule, this.rules, super.key});

  /// The rule to start from, or `null` for an empty one.
  final NetworkRule? rule;
  final ISpectNetworkRules? rules;

  /// A mock of the response that [log] carries, or that [correlated] carries
  /// when [log] is the request. `null` when there is no response to copy.
  static NetworkRuleDraft? draftFromLog(
    ISpectLogData log, [
    ISpectLogData? correlated,
  ]) {
    final isRequest = log.key == ISpectLogType.httpRequest.key;
    final result = isRequest ? correlated : log;
    if (result == null || !result.isHttpLog) return null;
    final isError = result.key == ISpectLogType.httpError.key;
    return NetworkRuleDraft.fromTransaction(
      NetworkTransaction(
        requestId: result.id,
        request: correlated?.key == ISpectLogType.httpRequest.key
            ? correlated!
            : log,
        response: isError ? null : result,
        error: isError ? result : null,
      ),
    );
  }

  static Future<void> open(
    BuildContext context, {
    NetworkRule? rule,
    ISpectNetworkRules? rules,
  }) {
    final model = ISpect.read(context);
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ISpectScopeController(
          model: model,
          child: NetworkRuleEditorScreen(rule: rule, rules: rules),
        ),
        settings: const RouteSettings(name: 'ISpect Network Rule'),
      ),
    );
  }

  @override
  State<NetworkRuleEditorScreen> createState() =>
      _NetworkRuleEditorScreenState();
}

class _NetworkRuleEditorScreenState extends State<NetworkRuleEditorScreen> {
  late final NetworkRuleEditorController _controller =
      NetworkRuleEditorController(rule: widget.rule, rules: widget.rules);
  late final Map<NetworkRuleField, TextEditingController> _inputs = {
    for (final field in NetworkRuleField.values)
      field: TextEditingController(text: _controller.text(field)),
  };
  final Map<NetworkRuleField, GlobalKey> _fieldKeys = {
    for (final field in NetworkRuleField.values) field: GlobalKey(),
  };

  @override
  void dispose() {
    _controller.dispose();
    for (final input in _inputs.values) {
      input.dispose();
    }
    super.dispose();
  }

  void _save() {
    final anyRequest = context.ispectL10n.networkRuleAnyRequest;
    if (_controller.save(anyRequestName: anyRequest)) {
      Navigator.of(context).pop();
      return;
    }
    final field = _controller.errors.first.field;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _fieldKeys[field]!.currentContext;
      if (target != null) unawaited(Scrollable.ensureVisible(target));
    });
  }

  Future<void> _confirmLeave(BuildContext context) async {
    final l10n = context.ispectL10n;
    final discard = await showISpectDialog<bool>(
      context,
      builder: (dialogContext) => ISpectAlertDialog(
        title: Text(l10n.networkRuleDiscardTitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.networkRuleKeepEditing),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.networkRuleDiscard),
          ),
        ],
      ),
    );
    if ((discard ?? false) && context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => ISpectThemeScope(
    child: Builder(
      builder: (context) => ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => PopScope<Object?>(
          canPop: !_controller.isDirty,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) unawaited(_confirmLeave(context));
          },
          child: _buildScaffold(context),
        ),
      ),
    ),
  );

  Widget _buildScaffold(BuildContext context) {
    final l10n = context.ispectL10n;
    final kind = _controller.kind;
    return Scaffold(
      backgroundColor: context.ispectThemeBackground,
      appBar: ISpectFlatAppBar(
        title: ISpectAppBarTitle(
          child: Text(
            _controller.isNew ? l10n.networkRuleNew : l10n.networkRuleEdit,
          ),
        ),
        leading: ISpectAppBarBackButton(
          onPressed: () => unawaited(Navigator.of(context).maybePop()),
        ),
      ),
      body: SafeArea(
        child: ISpectPageWidth(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _field(NetworkRuleField.name, l10n.networkRuleName),
                      ISpectSectionLabel(
                        title: l10n.networkRuleMatchGroup,
                        padding: const EdgeInsets.only(top: 8, bottom: 8),
                      ),
                      if (_controller.matchesEveryRequest)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(l10n.networkRuleMatchesAll),
                        ),
                      _field(
                        NetworkRuleField.method,
                        l10n.method,
                        hint: l10n.networkRuleAnyHint,
                      ),
                      _field(
                        NetworkRuleField.host,
                        l10n.networkRuleHost,
                        hint: l10n.networkRuleAnyHint,
                      ),
                      _field(
                        NetworkRuleField.path,
                        l10n.path,
                        hint: l10n.networkRuleAnyHint,
                      ),
                      _field(
                        NetworkRuleField.operation,
                        l10n.networkRuleOperation,
                        hint: l10n.networkRuleAnyHint,
                      ),
                      _field(
                        NetworkRuleField.callLimit,
                        l10n.networkRuleCallLimit,
                        keyboardType: TextInputType.number,
                      ),
                      ISpectSectionLabel(
                        title: l10n.networkRuleActionGroup,
                        padding: const EdgeInsets.only(top: 8, bottom: 8),
                      ),
                      _choices(
                        values: NetworkRuleActionKind.values,
                        selected: kind,
                        label: (value) => switch (value) {
                          NetworkRuleActionKind.respond =>
                            l10n.networkRuleRespond,
                          NetworkRuleActionKind.delay => l10n.networkRuleDelay,
                          NetworkRuleActionKind.fail => l10n.networkRuleFail,
                          NetworkRuleActionKind.pause => l10n.networkRulePause,
                        },
                        onSelected: _controller.setKind,
                      ),
                      if (kind == NetworkRuleActionKind.fail)
                        _choices(
                          values: NetworkFailureKind.values,
                          selected: _controller.failure,
                          label: (value) => switch (value) {
                            NetworkFailureKind.noConnection =>
                              l10n.networkRuleNoConnectionSummary,
                            NetworkFailureKind.timeout =>
                              l10n.networkRuleTimeoutSummary,
                          },
                          onSelected: _controller.setFailure,
                        ),
                      if (kind == NetworkRuleActionKind.respond)
                        _field(
                          NetworkRuleField.status,
                          l10n.networkRuleStatus,
                          keyboardType: TextInputType.number,
                        ),
                      if (kind == NetworkRuleActionKind.respond ||
                          kind == NetworkRuleActionKind.delay)
                        _field(
                          NetworkRuleField.delay,
                          l10n.networkRuleDelayMs,
                          keyboardType: TextInputType.number,
                        ),
                      if (kind == NetworkRuleActionKind.respond) ...[
                        _field(
                          NetworkRuleField.headers,
                          l10n.composerHeaders,
                          hint: l10n.networkRuleHeadersHint,
                          minLines: 2,
                        ),
                        if (_controller.maskedPaths.isNotEmpty)
                          _buildMaskedValues(context),
                        _field(
                          NetworkRuleField.body,
                          l10n.composerBody,
                          minLines: 6,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: Size.fromHeight(
                      context.ispectMinButtonSize.height,
                    ),
                  ),
                  onPressed: _save,
                  child: Text(l10n.networkRuleSave),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMaskedValues(BuildContext context) {
    final l10n = context.ispectL10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ISpectBorderedSurface(
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.networkRuleMaskedValues),
              const Gap(4),
              SelectableText(
                _controller.maskedPaths.join('\n'),
                maxLines: 6,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: ISpectFontSize.body,
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(l10n.networkRuleKeepMasked),
                value: _controller.keepMasked,
                onChanged: (value) =>
                    _controller.setKeepMasked(value: value ?? false),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    NetworkRuleField field,
    String label, {
    String? hint,
    TextInputType? keyboardType,
    int? minLines,
  }) => Padding(
    key: _fieldKeys[field],
    padding: const EdgeInsets.only(bottom: 12),
    child: ISpectTextField(
      key: ValueKey(field),
      controller: _inputs[field]!,
      labelText: label,
      hintText: hint,
      errorText: _errorText(_controller.errorOf(field)),
      keyboardType: minLines == null ? keyboardType : TextInputType.multiline,
      minLines: minLines,
      maxLines: minLines == null ? 1 : null,
      onChanged: (value) => _controller.setText(field, value),
    ),
  );

  Widget _choices<T>({
    required List<T> values,
    required T selected,
    required String Function(T value) label,
    required ValueChanged<T> onSelected,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final value in values)
          ChoiceChip(
            label: Text(label(value), softWrap: true),
            selected: value == selected,
            materialTapTargetSize: context.ispectTapTargetSize,
            onSelected: (_) => onSelected(value),
          ),
      ],
    ),
  );

  String? _errorText(NetworkRuleError? error) {
    final l10n = context.ispectL10n;
    return switch (error) {
      null => null,
      NetworkRuleError.callLimit => l10n.networkRuleCallLimitError,
      NetworkRuleError.status => l10n.networkRuleStatusError,
      NetworkRuleError.delay => l10n.networkRuleDelayError,
      NetworkRuleError.headers => l10n.networkRuleHeadersError,
      NetworkRuleError.json => l10n.composerErrorInvalidJson,
      NetworkRuleError.masked => l10n.networkRuleMaskedError,
    };
  }
}
