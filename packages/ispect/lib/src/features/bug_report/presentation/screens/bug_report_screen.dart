import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_page_width.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_field.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_preview.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_screenshot.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_setup.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_submit_bar.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_window_selector.dart';
import 'package:material_ui/material_ui.dart';

/// The form of a bug report. [controller] outlives the screen and keeps the
/// draft.
class BugReportScreen extends StatefulWidget {
  const BugReportScreen({required this.controller, super.key});

  final BugReportController controller;

  static Route<void> route({
    required ISpectScopeModel model,
    required BugReportController controller,
    double pixelRatio = 1,
  }) {
    controller.open(
      metadataProvider: model.options.metadataProvider,
      pixelRatio: pixelRatio,
      activeChanges: [
        if (kISpectEnabled)
          for (final change in model.tools.activeChanges) change.summary,
      ],
    );
    return MaterialPageRoute<void>(
      builder: (_) => ISpectScopeController(
        model: model,
        child: BugReportScreen(controller: controller),
      ),
      settings: const RouteSettings(name: 'ISpect Bug Report'),
    );
  }

  @override
  State<BugReportScreen> createState() => _BugReportScreenState();
}

class _BugReportScreenState extends State<BugReportScreen> {
  late final _whatHappened = TextEditingController(
    text: widget.controller.whatHappened,
  );
  late final _expected = TextEditingController(
    text: widget.controller.expected,
  );
  final _whatHappenedFocus = FocusNode();
  final _expectedFocus = FocusNode();
  bool _isStepsExpanded = false;
  bool _isSetupExpanded = false;
  late final int _sentCountAtOpening;
  late final int _opening;

  @override
  void initState() {
    super.initState();
    _sentCountAtOpening = widget.controller.sentCount;
    _opening = widget.controller.opening;
    widget.controller.addListener(_closeOnceSent);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _whatHappenedFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    widget.controller
      ..removeListener(_closeOnceSent)
      ..close(_opening);
    _whatHappened.dispose();
    _expected.dispose();
    _whatHappenedFocus.dispose();
    _expectedFocus.dispose();
    super.dispose();
  }

  void _closeOnceSent() {
    if (widget.controller.sentCount == _sentCountAtOpening) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    final navigator = Navigator.of(context);
    route.isCurrent ? navigator.pop() : navigator.removeRoute(route);
  }

  Future<void> _submit() async {
    final controller = widget.controller;
    final l10n = context.ispectL10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final outcome = await controller.send(
      onShare: context.iSpect.options.onShare,
      l10n: l10n,
    );
    switch (outcome) {
      case BugReportOutcome.busy || BugReportOutcome.copied:
        return;
      case BugReportOutcome.failed:
        if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) return;
        unawaited(
          ISpectToaster.showErrorToast(
            null,
            title: l10n.bugReportFailed,
            messenger: messenger,
          ),
        );
      case BugReportOutcome.missingText:
        _showMissingText();
      case BugReportOutcome.shared || BugReportOutcome.saved:
        unawaited(
          ISpectToaster.showSuccessToast(
            null,
            title: outcome == BugReportOutcome.shared
                ? l10n.bugReportSent
                : l10n.bugReportSaved(controller.savedPath),
            messenger: messenger,
          ),
        );
    }
  }

  void _showMissingText() {
    if (!mounted) return;
    _whatHappenedFocus.requestFocus();
    final field = _whatHappenedFocus.context;
    if (field != null && field.mounted) {
      unawaited(Scrollable.ensureVisible(field));
    }
  }

  Future<void> _copyText() async {
    final l10n = context.ispectL10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final copy = await widget.controller.copyText(l10n: l10n);
    if (messenger == null || !messenger.mounted) return;
    if (copy.text case final text?) {
      copyClipboard(
        null,
        value: text,
        title: l10n.bugReportTextCopied,
        showValue: false,
        l10n: l10n,
        messenger: messenger,
      );
    } else if (copy.outcome == BugReportOutcome.missingText) {
      _showMissingText();
    } else if (copy.outcome == BugReportOutcome.failed) {
      unawaited(
        ISpectToaster.showErrorToast(
          null,
          title: l10n.copyToClipboardFailed,
          messenger: messenger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ISpectThemeScope(
    child: Builder(
      builder: (context) => ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) => _buildScaffold(context),
      ),
    ),
  );

  Widget _buildScaffold(BuildContext context) {
    final l10n = context.ispectL10n;
    final controller = widget.controller;
    final options = context.iSpect.options;
    final canShare = controller.sharesThrough(options.onShare);
    final isSending = controller.isSending;

    return Scaffold(
      backgroundColor: context.ispectThemeBackground,
      appBar: ISpectFlatAppBar(
        title: ISpectAppBarTitle(child: Text(l10n.bugReport)),
        leading: const ISpectAppBarBackButton(),
      ),
      body: SafeArea(
        child: ISpectPageWidth(
          child: Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                      sliver: SliverToBoxAdapter(child: _buildFields(context)),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      sliver: BugReportPreview(
                        controller: controller,
                        isStepsExpanded: _isStepsExpanded,
                        onToggleSteps: () => setState(
                          () => _isStepsExpanded = !_isStepsExpanded,
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      sliver: SliverToBoxAdapter(
                        child: BugReportSetup(
                          needsMetadata:
                              controller.metadataState ==
                              BugReportMetadataState.notConfigured,
                          needsTaps: !options.recordUserActions,
                          needsShare: controller.needsShareSetup(
                            options.onShare,
                          ),
                          isExpanded: _isSetupExpanded,
                          onToggle: () => setState(
                            () => _isSetupExpanded = !_isSetupExpanded,
                          ),
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 12)),
                  ],
                ),
              ),
              BugReportSubmitBar(
                canShare: canShare,
                isSending: isSending,
                hasFailed: controller.hasFailed,
                onSubmit: _submit,
                onCopyText: _copyText,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFields(BuildContext context) {
    final l10n = context.ispectL10n;
    final controller = widget.controller;
    final isSending = controller.isSending;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BugReportField(
          identifier: 'ispect-bug-report-what-happened',
          label: l10n.bugReportWhatHappened,
          controller: _whatHappened,
          focusNode: _whatHappenedFocus,
          readOnly: isSending,
          errorText: controller.isTextMissing
              ? l10n.bugReportWhatHappenedRequired
              : null,
          onChanged: (value) => controller.whatHappened = value,
        ),
        const Gap(16),
        BugReportField(
          identifier: 'ispect-bug-report-expected',
          label: l10n.bugReportExpected,
          controller: _expected,
          focusNode: _expectedFocus,
          readOnly: isSending,
          helperText: l10n.bugReportOptional,
          onChanged: (value) => controller.expected = value,
        ),
        const Gap(16),
        BugReportScreenshot(controller: controller),
        const Gap(16),
        BugReportWindowSelector(
          selected: controller.window,
          onSelected: isSending ? null : controller.selectWindow,
        ),
        const Gap(16),
      ],
    );
  }
}
