import 'dart:async';

import 'package:flutter/services.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/adaptive_sheet.dart';
import 'package:ispect/src/common/widgets/ispect_alert_dialog.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/features/bug_report/controllers/screenshot_editor_controller.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/screenshot_editor_canvas.dart';
import 'package:material_ui/material_ui.dart';

/// Draws on a screenshot and hides parts of it. Pops the new picture.
class ScreenshotEditorScreen extends StatefulWidget {
  const ScreenshotEditorScreen({
    required this.image,
    required this.maxBytes,
    super.key,
  });

  final ISpectReportImage image;
  final int maxBytes;

  static Route<ISpectReportImage> route({
    required ISpectScopeModel model,
    required ISpectReportImage image,
    required int maxBytes,
  }) => MaterialPageRoute<ISpectReportImage>(
    builder: (_) => ISpectScopeController(
      model: model,
      child: ScreenshotEditorScreen(image: image, maxBytes: maxBytes),
    ),
    settings: const RouteSettings(name: 'ISpect Screenshot Editor'),
  );

  @override
  State<ScreenshotEditorScreen> createState() => _ScreenshotEditorScreenState();
}

class _ScreenshotEditorScreenState extends State<ScreenshotEditorScreen> {
  late final _controller = ScreenshotEditorController(widget.image);
  int? _focusedIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _addArea() {
    _focusedIndex = _controller.marks.length;
    _controller.hideAt(_controller.size.center(Offset.zero));
  }

  void _undo() {
    _focusedIndex = null;
    _controller.undo();
  }

  Future<void> _done() async {
    if (_controller.isSaving) return;
    final navigator = Navigator.of(context);
    if (_controller.marks.isEmpty) {
      navigator.pop();
      return;
    }
    final image = await _controller.flatten(maxBytes: widget.maxBytes);
    if (image == null || !mounted) return;
    navigator.pop(image);
  }

  Future<void> _confirmLeave(BuildContext context) async {
    final l10n = context.ispectL10n;
    final discard = await showISpectDialog<bool>(
      context,
      builder: (dialogContext) => ISpectAlertDialog(
        title: Text(l10n.screenshotEditorDiscardTitle),
        actions: [
          Semantics(
            identifier: 'ispect-screenshot-editor-keep',
            child: TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.networkRuleKeepEditing),
            ),
          ),
          Semantics(
            identifier: 'ispect-screenshot-editor-discard',
            child: TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.networkRuleDiscard),
            ),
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
          canPop: !_controller.isSaving && _controller.marks.isEmpty,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || _controller.isSaving) return;
            unawaited(_confirmLeave(context));
          },
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  unawaited(Navigator.of(context).maybePop()),
            },
            child: Focus(autofocus: true, child: _buildScaffold(context)),
          ),
        ),
      ),
    ),
  );

  Widget _buildScaffold(BuildContext context) {
    final l10n = context.ispectL10n;
    return Scaffold(
      backgroundColor: context.ispectThemeBackground,
      appBar: ISpectFlatAppBar(
        title: ISpectAppBarTitle(child: Text(l10n.screenshotEditorTitle)),
        leading: ISpectAppBarBackButton(
          onPressed: () => unawaited(Navigator.of(context).maybePop()),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: ScreenshotEditorCanvas(
                    controller: _controller,
                    focusedIndex: _focusedIndex,
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight / 2,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: _buildToolbar(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    final l10n = context.ispectL10n;
    final isSaving = _controller.isSaving;
    final buttonStyle = TextButton.styleFrom(
      minimumSize: context.ispectMinButtonSize,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_controller.hasFailed)
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.screenshotEditorFailed,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.appTheme.colorScheme.error),
            ),
          ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            _tool(
              ScreenshotTool.draw,
              identifier: 'ispect-screenshot-editor-draw',
              label: l10n.screenshotEditorDraw,
            ),
            _tool(
              ScreenshotTool.hide,
              identifier: 'ispect-screenshot-editor-hide',
              label: l10n.screenshotEditorHide,
            ),
            if (_controller.tool == ScreenshotTool.hide)
              Semantics(
                identifier: 'ispect-screenshot-editor-add-area',
                child: TextButton.icon(
                  style: buttonStyle,
                  onPressed: isSaving ? null : _addArea,
                  icon: const Icon(Icons.add_box_outlined),
                  label: Text(l10n.screenshotEditorAddArea),
                ),
              ),
            Semantics(
              identifier: 'ispect-screenshot-editor-undo',
              child: TextButton.icon(
                style: buttonStyle,
                onPressed: _controller.canUndo ? _undo : null,
                icon: const Icon(Icons.undo_rounded),
                label: Text(l10n.screenshotEditorUndo),
              ),
            ),
            Semantics(
              identifier: 'ispect-screenshot-editor-done',
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: context.ispectMinButtonSize,
                ),
                onPressed: isSaving ? null : () => unawaited(_done()),
                icon: isSaving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(l10n.screenshotEditorDone),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _tool(
    ScreenshotTool tool, {
    required String identifier,
    required String label,
  }) => Semantics(
    identifier: identifier,
    child: ChoiceChip(
      showCheckmark: false,
      label: Text(label),
      materialTapTargetSize: context.ispectTapTargetSize,
      selected: _controller.tool == tool,
      onSelected: _controller.isSaving ? null : (_) => _controller.tool = tool,
    ),
  );
}
