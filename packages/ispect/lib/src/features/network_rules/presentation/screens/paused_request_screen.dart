import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_empty_view.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_input.dart';
import 'package:ispect/src/common/widgets/ispect_page_width.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/network_rules/controllers/paused_request_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Decides what happens to one paused request. Closing it without a decision
/// lets the request continue unchanged.
class PausedRequestScreen extends StatefulWidget {
  const PausedRequestScreen({this.request, this.rules, super.key});

  /// The request to decide on, or `null` when none is waiting.
  final PausedNetworkRequest? request;
  final ISpectNetworkRules? rules;

  /// A route for the oldest paused request.
  static Route<void> route({
    required ISpectScopeModel model,
    ISpectNetworkRules? rules,
  }) {
    final request = (rules ?? ISpectNetworkRules.shared).paused.firstOrNull;
    return MaterialPageRoute<void>(
      builder: (_) => ISpectScopeController(
        model: model,
        child: PausedRequestScreen(request: request, rules: rules),
      ),
      settings: const RouteSettings(name: 'ISpect Paused Request'),
    );
  }

  @override
  State<PausedRequestScreen> createState() => _PausedRequestScreenState();
}

class _PausedRequestScreenState extends State<PausedRequestScreen> {
  late final PausedRequestController _controller = PausedRequestController(
    request: widget.request,
    rules: widget.rules,
  );
  late final Map<PausedRequestField, TextEditingController> _inputs = {
    for (final field in PausedRequestField.values)
      field: TextEditingController(text: _controller.text(field)),
  };

  @override
  void dispose() {
    _controller.dispose();
    for (final input in _inputs.values) {
      input.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (_controller.submit()) Navigator.of(context).pop();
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
    return Scaffold(
      backgroundColor: context.ispectThemeBackground,
      appBar: ISpectFlatAppBar(
        title: ISpectAppBarTitle(child: Text(l10n.pausedRequestTitle)),
        leading: const ISpectAppBarBackButton(),
      ),
      body: SafeArea(
        child: ISpectPageWidth(
          child: _controller.isWaiting
              ? _buildForm(context)
              : ISpectEmptyView(
                  icon: Icons.play_circle_outline_rounded,
                  title: l10n.pausedRequestReleased,
                ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final l10n = context.ispectL10n;
    final choice = _controller.choice;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ISpectBorderedSurface(
                  backgroundColor: JsonColors.statusWarning.withValues(
                    alpha: 0.12,
                  ),
                  borderColor: JsonColors.statusWarning.withValues(alpha: 0.4),
                  child: Row(
                    children: [
                      const Icon(Icons.timer_outlined, size: 20),
                      const Gap(10),
                      Expanded(
                        child: Text(
                          l10n.pausedRequestTimeLeft(_controller.secondsLeft),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(12),
                Text(l10n.pausedRequestLiveValues),
                const Gap(12),
                _choices(
                  values: PausedRequestChoice.values,
                  selected: choice,
                  label: (value) => switch (value) {
                    PausedRequestChoice.send => l10n.composerSend,
                    PausedRequestChoice.respond => l10n.networkRuleRespond,
                    PausedRequestChoice.fail => l10n.networkRuleFail,
                  },
                  onSelected: _controller.setChoice,
                ),
                ...switch (choice) {
                  PausedRequestChoice.send => _requestFields(context),
                  PausedRequestChoice.respond => [
                    _field(
                      PausedRequestField.status,
                      l10n.networkRuleStatus,
                      error: _controller.hasError(PausedRequestError.status)
                          ? l10n.networkRuleStatusError
                          : null,
                      keyboardType: TextInputType.number,
                    ),
                    _field(
                      PausedRequestField.responseBody,
                      l10n.composerBody,
                      minLines: 6,
                    ),
                  ],
                  PausedRequestChoice.fail => [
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
                  ],
                },
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: Size.fromHeight(context.ispectMinButtonSize.height),
            ),
            onPressed: _submit,
            child: Text(l10n.pausedRequestContinue),
          ),
        ),
      ],
    );
  }

  List<Widget> _requestFields(BuildContext context) {
    final l10n = context.ispectL10n;
    String? error(PausedRequestError value, String message) =>
        _controller.hasError(value) ? message : null;
    return [
      _field(
        PausedRequestField.method,
        l10n.method,
        error: error(PausedRequestError.method, l10n.pausedRequestMethodError),
      ),
      _field(
        PausedRequestField.url,
        'URL',
        error: error(PausedRequestError.url, l10n.pausedRequestUrlError),
        keyboardType: TextInputType.url,
      ),
      _field(
        PausedRequestField.headers,
        l10n.composerHeaders,
        hint: l10n.networkRuleHeadersHint,
        error: error(PausedRequestError.headers, l10n.networkRuleHeadersError),
        minLines: 2,
      ),
      if (_controller.isBodyEditable)
        _field(
          PausedRequestField.body,
          l10n.composerBody,
          error: error(PausedRequestError.json, l10n.composerErrorInvalidJson),
          minLines: 6,
        )
      else
        Text(l10n.pausedRequestBodyLocked),
    ];
  }

  Widget _field(
    PausedRequestField field,
    String label, {
    String? hint,
    String? error,
    TextInputType? keyboardType,
    int? minLines,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: ISpectTextField(
      key: ValueKey(field),
      controller: _inputs[field]!,
      labelText: label,
      hintText: hint,
      errorText: error,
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
}
