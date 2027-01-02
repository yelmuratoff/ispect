import 'dart:async';
import 'dart:math' as math;

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_page_width.dart';
import 'package:ispect/src/common/widgets/ispect_reveal.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/common/widgets/undo_snack_bar.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/controllers/unsent_reports.dart';
import 'package:ispect/src/features/bug_report/presentation/open_report_replay.dart';
import 'package:ispect/src/features/bug_report/presentation/report_summaries.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_about.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_custom_fields.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_field.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_launch.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_marks.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_preview.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_row.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_screenshot.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_setup.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_submit_bar.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_unsent.dart';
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
    ISpectLogData? about,
  }) {
    controller.open(
      about: about,
      metadataProvider: model.options.metadataProvider,
      pixelRatio: pixelRatio,
      customFields: model.options.reportFields,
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
  static const _linkToastDuration = Duration(seconds: 10);

  late final _whatHappened = TextEditingController(
    text: widget.controller.whatHappened,
  );
  late final _expected = TextEditingController(
    text: widget.controller.expected,
  );
  final _whatHappenedFocus = FocusNode();
  final _expectedFocus = FocusNode();
  final _customFields = GlobalKey<BugReportCustomFieldsState>();
  bool _isDetailsExpanded = false;
  bool _isIncludedExpanded = false;
  bool _isStepsExpanded = false;
  bool _isSetupExpanded = false;
  bool _isUnsentExpanded = false;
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

  void _hideKeyboard() {
    if (MediaQuery.viewInsetsOf(context).bottom == 0) return;
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Future<void> _submit({required bool exportsFile}) async {
    _hideKeyboard();
    final controller = widget.controller;
    final l10n = context.ispectL10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final options = context.iSpect.options;
    final outcome = await controller.send(
      onShare: options.onShare,
      onSendReport: exportsFile ? null : options.onSendReport,
      l10n: l10n,
    );
    _showOutcome(outcome, l10n, messenger);
  }

  Future<void> _sendLater() async {
    _hideKeyboard();
    final l10n = context.ispectL10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final outcome = await widget.controller.keepForLater(l10n: l10n);
    _showOutcome(outcome, l10n, messenger);
  }

  Future<void> _sendAgain(
    UnsentReport report,
    ISpectSendReportCallback onSendReport,
  ) async {
    _hideKeyboard();
    final l10n = context.ispectL10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final link = await widget.controller.unsent.sendAgain(report, onSendReport);
    if (link != null) _showSent(link, l10n, messenger);
  }

  Future<void> _deleteUnsent(UnsentReport report) async {
    _hideKeyboard();
    final l10n = context.ispectL10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final (:isDone, :undo) = await widget.controller.unsent.delete(report);
    if (messenger == null || !messenger.mounted) return;
    if (!isDone) {
      unawaited(
        ISpectToaster.showErrorToast(
          null,
          title: l10n.bugReportNotDeleted,
          messenger: messenger,
        ),
      );
      return;
    }
    showUndoSnackBar(
      messenger,
      message: l10n.storageDeleted(report.title),
      undoLabel: l10n.screenshotEditorUndo,
      undoFailedMessage: l10n.bugReportNotKept,
      undo: undo,
    );
  }

  void _showOutcome(
    BugReportOutcome outcome,
    ISpectGeneratedLocalization l10n,
    ScaffoldMessengerState? messenger,
  ) {
    switch (outcome) {
      case BugReportOutcome.busy || BugReportOutcome.copied:
        return;
      case BugReportOutcome.failed || BugReportOutcome.notSent:
        if (mounted && outcome == BugReportOutcome.failed) {
          setState(() => _isIncludedExpanded = true);
        }
        if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) return;
        if (messenger == null || !messenger.mounted) return;
        unawaited(
          ISpectToaster.showErrorToast(
            null,
            title: outcome == BugReportOutcome.notSent
                ? l10n.bugReportNotSent
                : l10n.bugReportFailed,
            messenger: messenger,
          ),
        );
      case BugReportOutcome.missingText:
        _showMissingText();
      case BugReportOutcome.missingField:
        _customFields.currentState?.showMissing();
      case BugReportOutcome.notKept:
        if (messenger == null || !messenger.mounted) return;
        unawaited(
          ISpectToaster.showErrorToast(
            null,
            title: l10n.bugReportNotKept,
            messenger: messenger,
          ),
        );
      case BugReportOutcome.sent:
        _showSent(widget.controller.sentLink, l10n, messenger);
      case BugReportOutcome.shared:
        final isLeft = !mounted || !(ModalRoute.of(context)?.isActive ?? false);
        final isReopened =
            widget.controller.isOpen && widget.controller.opening != _opening;
        if (isLeft && !isReopened) _clearShared(l10n, messenger);
      case BugReportOutcome.saved || BugReportOutcome.kept:
        if (messenger == null || !messenger.mounted) return;
        unawaited(
          ISpectToaster.showSuccessToast(
            null,
            title: outcome == BugReportOutcome.saved
                ? l10n.bugReportSaved(widget.controller.savedPath)
                : l10n.bugReportKept(UnsentReports.keptFor.inDays),
            persist: false,
            messenger: messenger,
          ),
        );
    }
  }

  void _onLeft() {
    if (!widget.controller.hasSharedDraft) return;
    _clearShared(context.ispectL10n, ScaffoldMessenger.maybeOf(context));
  }

  void _clearShared(
    ISpectGeneratedLocalization l10n,
    ScaffoldMessengerState? messenger,
  ) {
    final controller = widget.controller;
    if (messenger == null || !messenger.mounted) {
      controller.clearSharedDraft();
      return;
    }
    controller.clearSharedDraftAfter(undoDuration);
    final bar = showUndoSnackBar(
      messenger,
      message: l10n.bugReportDraftCleared,
      undoLabel: l10n.screenshotEditorUndo,
      undoFailedMessage: l10n.bugReportNotKept,
      undo: () async {
        controller.keepSharedDraft();
        return true;
      },
    );
    void hideOnceReopened() {
      if (controller.opening == _opening || !messenger.mounted) return;
      messenger.hideCurrentSnackBar();
    }

    controller.addListener(hideOnceReopened);
    unawaited(
      bar.closed.whenComplete(
        () => controller.removeListener(hideOnceReopened),
      ),
    );
  }

  void _showSent(
    String link,
    ISpectGeneratedLocalization l10n,
    ScaffoldMessengerState? messenger,
  ) {
    if (messenger == null || !messenger.mounted) return;
    unawaited(
      ISpectToaster.showSuccessToast(
        null,
        title: l10n.bugReportSent,
        message: link.isEmpty ? null : link,
        duration: link.isEmpty ? null : _linkToastDuration,
        persist: false,
        action: link.isEmpty
            ? null
            : SnackBarAction(
                label: l10n.copy,
                textColor: ISpectConstants.toastForegroundColor,
                onPressed: () => copyClipboard(
                  null,
                  value: link,
                  l10n: l10n,
                  messenger: messenger,
                ),
              ),
        messenger: messenger,
      ),
    );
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
    _hideKeyboard();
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
    } else if (copy.outcome == BugReportOutcome.missingField) {
      _customFields.currentState?.showMissing();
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
  Widget build(BuildContext context) => PopScope<Object?>(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _onLeft();
    },
    child: ISpectThemeScope(
      child: Builder(
        builder: (context) => ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) => _buildScaffold(context),
        ),
      ),
    ),
  );

  Widget _buildScaffold(BuildContext context) {
    final l10n = context.ispectL10n;
    final controller = widget.controller;
    final options = context.iSpect.options;
    final canShare = controller.sharesThrough(options.onShare);
    final sendsReport = options.onSendReport != null;
    final isSending = controller.isSending;

    return Scaffold(
      backgroundColor: context.ispectThemeBackground,
      appBar: ISpectFlatAppBar(
        title: ISpectAppBarTitle(child: Text(l10n.bugReport)),
        leading: const ISpectAppBarBackButton(),
      ),
      body: SafeArea(
        child: ISpectPageWidth(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(12),
                sliver: SliverToBoxAdapter(child: _buildFields(context)),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                sliver: BugReportPreview(
                  controller: controller,
                  isExpanded: _isIncludedExpanded,
                  onToggle: () => setState(
                    () => _isIncludedExpanded = !_isIncludedExpanded,
                  ),
                  isStepsExpanded: _isStepsExpanded,
                  onToggleSteps: () =>
                      setState(() => _isStepsExpanded = !_isStepsExpanded),
                  setup: BugReportSetup(
                    needsMetadata:
                        controller.metadataState ==
                        BugReportMetadataState.notConfigured,
                    needsTaps: !options.recordUserActions,
                    needsShare: controller.needsShareSetup(
                      options.onShare,
                      options.onSendReport,
                    ),
                    isExpanded: _isSetupExpanded,
                    onToggle: () =>
                        setState(() => _isSetupExpanded = !_isSetupExpanded),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 12)),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _BottomActions(
        headerHeight: kToolbarHeight + MediaQuery.paddingOf(context).top,
        child: BugReportSubmitBar(
          canShare: canShare,
          destination: !sendsReport
              ? null
              : switch (options.reportDestination?.trim()) {
                  final name? when name.isNotEmpty => l10n.bugReportSendTo(
                    name,
                  ),
                  _ => l10n.bugReportSendToTracker,
                },
          isSending: isSending,
          isBusy: controller.isBusy,
          failure: !controller.hasFailed
              ? null
              : controller.isNotSent
              ? l10n.bugReportNotSent
              : l10n.bugReportFailed,
          onSendReport: () => _submit(exportsFile: false),
          onExportFile: () => _submit(exportsFile: true),
          onCopyText: _copyText,
          onSendLater: controller.canKeep ? _sendLater : null,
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
        if (controller.unsent.reports.isNotEmpty) ...[
          BugReportUnsent(
            unsent: controller.unsent,
            isExpanded: _isUnsentExpanded,
            onToggle: () =>
                setState(() => _isUnsentExpanded = !_isUnsentExpanded),
            onSend: switch (context.iSpect.options.onSendReport) {
              final onSendReport? => (report) => unawaited(
                _sendAgain(report, onSendReport),
              ),
              null => null,
            },
            onDelete: (report) => unawaited(_deleteUnsent(report)),
          ),
          const Gap(16),
        ],
        if (controller.crashedLaunch case final end?) ...[
          BugReportLaunch(controller: controller, end: end),
          const Gap(16),
        ],
        if (controller.about case final about?
            when !controller.isAboutLastLaunch) ...[
          BugReportAbout(
            step: about,
            errorCode: controller.errorCode,
            onRemove: isSending ? null : controller.removeAbout,
          ),
          const Gap(16),
        ],
        BugReportField(
          identifier: 'ispect-bug-report-what-happened',
          label: l10n.bugReportWhatHappened,
          controller: _whatHappened,
          focusNode: _whatHappenedFocus,
          readOnly: isSending,
          errorText: !controller.isTextMissing
              ? null
              : controller.canAddPicture
              ? l10n.bugReportProblemRequired
              : l10n.bugReportWhatHappenedRequired,
          onChanged: (value) => controller.whatHappened = value,
        ),
        const Gap(16),
        if (controller.requiredFields case final fields when fields.isNotEmpty)
          BugReportCustomFields(
            key: _customFields,
            controller: controller,
            fields: fields,
          ),
        if (!controller.isAboutLastLaunch) ...[
          BugReportScreenshot(controller: controller),
          const Gap(16),
        ],
        if (controller.markedMoments case final moments
            when moments.isNotEmpty) ...[
          BugReportMarks(
            moments: moments,
            onOpen: (moment) => unawaited(
              openReportReplay(context, controller, startAt: moment.time),
            ),
            onRemove: isSending ? null : controller.removeMark,
          ),
          const Gap(16),
        ],
        ISpectBorderedSurface(
          backgroundColor: context.ispectCardColor,
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BugReportRow(
                identifier: 'ispect-bug-report-details',
                icon: Icons.edit_note_rounded,
                title: l10n.bugReportDetails,
                isHeader: true,
                note: l10n.bugReportOptional,
                details: [
                  if (!_isDetailsExpanded)
                    reportDetailsSummary(controller, l10n),
                ],
                detailsMaxLines: 2,
                isExpanded: _isDetailsExpanded,
                onPressed: () =>
                    setState(() => _isDetailsExpanded = !_isDetailsExpanded),
              ),
              ISpectReveal(
                isExpanded: _isDetailsExpanded,
                builder: (context) => Padding(
                  padding: const EdgeInsets.fromLTRB(
                    BugReportRow.inset,
                    4,
                    BugReportRow.inset,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      BugReportField(
                        identifier: 'ispect-bug-report-expected',
                        label: l10n.bugReportExpected,
                        controller: _expected,
                        focusNode: _expectedFocus,
                        readOnly: isSending,
                        onChanged: (value) => controller.expected = value,
                      ),
                      const Gap(16),
                      BugReportCustomFields(
                        controller: controller,
                        fields: controller.optionalFields,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Keeps the actions above the keyboard and leaves room for the fields. As the
/// bottom bar of the [Scaffold], it also keeps messages off the actions.
class _BottomActions extends StatelessWidget {
  const _BottomActions({required this.headerHeight, required this.child});

  static const _maxShare = 0.6;

  final double headerHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) => ISpectPageWidth(
          heightFactor: 1,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: math.max(
                0,
                (constraints.maxHeight - headerHeight) * _maxShare,
              ),
            ),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: context.ispectSubtleBorderColor),
              ),
            ),
            child: SingleChildScrollView(reverse: true, child: child),
          ),
        ),
      ),
    ),
  );
}
