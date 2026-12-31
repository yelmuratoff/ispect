import 'dart:async';

import 'package:flutter/services.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/common/utils/resource_limits.dart';
import 'package:ispect/src/common/utils/screen_size.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/adaptive_sheet.dart';
import 'package:ispect/src/common/widgets/bottom_sheet_header.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_alert_dialog.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_empty_view.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_input.dart';
import 'package:ispect/src/common/widgets/ispect_nav_row.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/common/widgets/resizable_split_view.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/http_composer/controllers/http_composer_controller.dart';
import 'package:material_ui/material_ui.dart';

const double _kTabletFormMaxWidth = 720;
const int _kInlinePreviewMaxLines = 12;
const EdgeInsets _kSectionPadding = EdgeInsets.only(bottom: 8);

typedef _RowEdit = void Function(int index, {String? key, String? value});

/// In-app HTTP composer ("mini-Postman"): edit/replay a captured request or
/// build one from scratch and send it through a registered client.
class HttpComposerScreen extends StatefulWidget {
  const HttpComposerScreen({
    required this.senders,
    this.onPickComposerFile,
    this.replay,
    super.key,
  });

  final List<NetworkRequestSender> senders;
  final ISpectComposerFilePicker? onPickComposerFile;

  /// Optional captured request to pre-fill the form (used by "edit & resend"),
  /// with the redacted values it had to leave out.
  final ParsedReplayRequest? replay;

  /// Whether [openFromLog] can open the composer for [log]: a client is
  /// registered and [log] carries a request that can be rebuilt.
  static bool canOpenFromLog(ISpectLogData log) =>
      ISpect.senders.isNotEmpty &&
      HttpComposerController.seedFromLog(log) != null;

  /// Opens the composer pre-filled from a captured network [log].
  ///
  /// Pushes [route] onto the nearest navigator (ISpect's own).
  static Future<void> openFromLog(BuildContext context, ISpectLogData log) {
    final model = ISpect.read(context);
    final replay = HttpComposerController.replayFromLog(log);
    return Navigator.of(context).push(route(model: model, replay: replay));
  }

  /// Builds the composer route, reusing the registered senders and the host's
  /// file picker from [model].
  ///
  /// Wrapped in [ISpectScopeController] so the screen resolves ISpect
  /// theme/localization on routes that don't inherit the scope.
  static Route<void> route({
    required ISpectScopeModel model,
    ParsedReplayRequest? replay,
  }) => MaterialPageRoute<void>(
    builder: (_) => ISpectScopeController(
      model: model,
      child: HttpComposerScreen(
        senders: ISpect.senders,
        onPickComposerFile: model.options.onPickComposerFile,
        replay: replay,
      ),
    ),
    settings: const RouteSettings(name: 'ISpect HTTP Composer'),
  );

  @override
  State<HttpComposerScreen> createState() => _HttpComposerScreenState();
}

class _HttpComposerScreenState extends State<HttpComposerScreen> {
  late final HttpComposerController _controller = HttpComposerController(
    senders: widget.senders,
    filePicker: widget.onPickComposerFile,
    seed: widget.replay?.request,
    withheldHeaders: widget.replay?.redactedHeaderKeys ?? const {},
    bodyWithheld: widget.replay?.bodyRedacted ?? false,
    resourceLimits: ISpectResourceLimits.current,
  );
  late final TextEditingController _urlController = TextEditingController(
    text: _controller.url,
  );
  late final TextEditingController _bodyController = TextEditingController(
    text: _controller.bodyText,
  );

  double _splitRatio = 0.5;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncUrlField);
  }

  void _syncUrlField() {
    final url = _controller.url;
    if (_urlController.text == url) return;
    _urlController.value = TextEditingValue(
      text: url,
      selection: TextSelection.collapsed(offset: url.length),
    );
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_syncUrlField)
      ..dispose();
    _urlController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ISpectThemeScope(child: Builder(builder: _buildScaffold));

  Widget _buildScaffold(BuildContext context) => Scaffold(
    backgroundColor: context.ispectThemeBackground,
    appBar: ISpectFlatAppBar(
      title: ISpectAppBarTitle(child: Text(context.ispectL10n.composerTitle)),
      leading: const ISpectAppBarBackButton(),
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => _ComposerBody(
          controller: _controller,
          urlController: _urlController,
          bodyController: _bodyController,
          initialSplitRatio: _splitRatio,
          onSplitRatioChanged: (ratio) => _splitRatio = ratio,
        ),
      ),
    ),
  );
}

class _ComposerBody extends StatelessWidget {
  const _ComposerBody({
    required this.controller,
    required this.urlController,
    required this.bodyController,
    required this.initialSplitRatio,
    required this.onSplitRatioChanged,
  });

  final HttpComposerController controller;
  final TextEditingController urlController;
  final TextEditingController bodyController;
  final double initialSplitRatio;
  final ValueChanged<double> onSplitRatioChanged;

  @override
  Widget build(BuildContext context) {
    if (controller.senders.isEmpty) {
      return ISpectEmptyView(
        icon: Icons.cloud_off_rounded,
        title: context.ispectL10n.composerNoClients,
      );
    }

    return context.screenSizeWhen(
      phone: () => _RequestPane(
        controller: controller,
        urlController: urlController,
        bodyController: bodyController,
        showInlineResult: true,
      ),
      tablet: () => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _kTabletFormMaxWidth),
          child: _RequestPane(
            controller: controller,
            urlController: urlController,
            bodyController: bodyController,
            showInlineResult: true,
          ),
        ),
      ),
      desktop: () => ResizableSplitView(
        initialRatio: initialSplitRatio,
        minRatio: 0.3,
        maxRatio: 0.7,
        onRatioChanged: onSplitRatioChanged,
        left: _RequestPane(
          controller: controller,
          urlController: urlController,
          bodyController: bodyController,
          showInlineResult: false,
        ),
        right: _ResponsePane(controller: controller),
      ),
    );
  }
}

class _RequestPane extends StatefulWidget {
  const _RequestPane({
    required this.controller,
    required this.urlController,
    required this.bodyController,
    required this.showInlineResult,
  });

  final HttpComposerController controller;
  final TextEditingController urlController;
  final TextEditingController bodyController;
  final bool showInlineResult;

  @override
  State<_RequestPane> createState() => _RequestPaneState();
}

class _RequestPaneState extends State<_RequestPane> {
  final _responseKey = GlobalKey();
  late bool _wasSending = widget.controller.isSending;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_followResponse);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_followResponse);
    super.dispose();
  }

  void _followResponse() {
    final isSending = widget.controller.isSending;
    if (isSending == _wasSending) return;
    _wasSending = isSending;
    if (!widget.showInlineResult) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final response = _responseKey.currentContext;
      if (response == null || !response.mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          response,
          duration: MediaQuery.disableAnimationsOf(response)
              ? Duration.zero
              : ISpectMotion.short,
          curve: ISpectMotion.standardCurve,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final controller = widget.controller;
    final urlController = widget.urlController;
    final bodyController = widget.bodyController;
    final showsResponse =
        widget.showInlineResult &&
        (controller.isSending || controller.result != null);
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (controller.hasWithheldValues) ...[
                  _WithheldNotice(controller: controller),
                  const Gap(16),
                ],
                _RequestHeaderCard(
                  controller: controller,
                  urlController: urlController,
                ),
                const Gap(16),
                _KeyValueSection(
                  title: l10n.composerHeaders,
                  addLabel: l10n.composerAddHeader,
                  rows: controller.headers,
                  onAdd: controller.addHeader,
                  onRemove: controller.removeHeaderAt,
                  onEdit: controller.updateHeader,
                ),
                const Gap(12),
                _KeyValueSection(
                  title: l10n.composerQueryParameters,
                  addLabel: l10n.composerAddParameter,
                  rows: controller.queryParams,
                  onAdd: controller.addQueryParam,
                  onRemove: controller.removeQueryParamAt,
                  onEdit: controller.updateQueryParam,
                ),
                const Gap(12),
                _ComposerSection(
                  title: l10n.composerBody,
                  child: _BodyEditor(
                    controller: controller,
                    bodyController: bodyController,
                  ),
                ),
                if (showsResponse)
                  Padding(
                    key: _responseKey,
                    padding: const EdgeInsets.only(top: 20),
                    child: _Response(controller: controller),
                  ),
              ],
            ),
          ),
        ),
        _ComposerFooter(controller: controller),
      ],
    );
  }
}

class _ResponsePane extends StatelessWidget {
  const _ResponsePane({required this.controller});

  final HttpComposerController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.result == null && !controller.isSending) {
      return ISpectEmptyView(
        icon: Icons.inbox_rounded,
        title: context.ispectL10n.composerResponsePlaceholder,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _Response(
            controller: controller,
            previewMaxLines: _previewLinesFor(constraints.maxHeight),
          ),
        ],
      ),
    );
  }

  static int _previewLinesFor(double paneHeight) {
    const lineHeight = ISpectInputStyle.fontSize * 1.4;
    const chromeHeight = 140.0;
    return ((paneHeight - chromeHeight) / lineHeight).floor().clamp(
      _kInlinePreviewMaxLines,
      400,
    );
  }
}

/// The progress of the request, then its response.
class _Response extends StatelessWidget {
  const _Response({
    required this.controller,
    this.previewMaxLines = _kInlinePreviewMaxLines,
  });

  final HttpComposerController controller;
  final int previewMaxLines;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    if (controller.result case final result? when !controller.isSending) {
      return _ResultView(
        result: result,
        jsonData: controller.resultJsonData,
        text: controller.resultText,
        previewMaxLines: previewMaxLines,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ISpectSectionLabel(
          title: l10n.composerResponse,
          padding: _kSectionPadding,
        ),
        LinearProgressIndicator(semanticsLabel: l10n.composerSending),
      ],
    );
  }
}

class _ComposerFooter extends StatelessWidget {
  const _ComposerFooter({required this.controller});

  final HttpComposerController controller;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: context.ispectSubtleBorderColor)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (controller.validationError != null) ...[
              _ValidationText(error: controller.validationError!),
              const Gap(12),
            ],
            _SendButton(controller: controller),
          ],
        ),
      ),
    ),
  );
}

class _RequestHeaderCard extends StatelessWidget {
  const _RequestHeaderCard({
    required this.controller,
    required this.urlController,
  });

  final HttpComposerController controller;
  final TextEditingController urlController;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _MethodPill(controller: controller),
            if (controller.senders.length > 1) ...[
              const Gap(8),
              Expanded(child: _ClientPill(controller: controller)),
            ],
          ],
        ),
        const Gap(10),
        ISpectTextField(
          controller: urlController,
          hintText: l10n.composerUrlHint,
          keyboardType: TextInputType.url,
          minLines: 1,
          maxLines: 4,
          inputFormatters: [FilteringTextInputFormatter.singleLineFormatter],
          prefixIcon: Icon(
            Icons.link_rounded,
            size: 18,
            color: context.appTheme.colorScheme.onSurface.withValues(
              alpha: 0.7,
            ),
          ),
          suffixIcon: controller.url.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  tooltip: l10n.composerClearUrl,
                  color: context.appTheme.colorScheme.onSurface.withValues(
                    alpha: 0.7,
                  ),
                  onPressed: () {
                    urlController.clear();
                    controller.setUrl('');
                  },
                ),
          onChanged: controller.setUrl,
        ),
      ],
    );
  }
}

class _MethodPill extends StatelessWidget {
  const _MethodPill({required this.controller});

  final HttpComposerController controller;

  Future<void> _askCustomMethod(BuildContext context) async {
    final method = await showISpectDialog<String>(
      context,
      builder: (_) => _CustomMethodDialog(initialMethod: controller.method),
    );
    if (method != null) controller.setMethod(method);
  }

  @override
  Widget build(BuildContext context) => _SelectPill<String>(
    semanticsLabel: context.ispectL10n.composerMethod,
    value: controller.method,
    items: controller.methodChoices,
    labelOf: (method) => method,
    accentOf: (method) =>
        JsonColors.methodColorFor(method, Theme.of(context).brightness) ??
        context.ispectPrimaryColor,
    onSelected: controller.setMethod,
    menuFooter: [
      _SelectMenuItem<String>(
        key: const ValueKey('composer-custom-method'),
        label: context.ispectL10n.composerCustomMethodMenu,
        selected: false,
        onPressed: () => _askCustomMethod(context),
      ),
    ],
  );
}

class _CustomMethodDialog extends StatefulWidget {
  const _CustomMethodDialog({required this.initialMethod});

  final String initialMethod;

  @override
  State<_CustomMethodDialog> createState() => _CustomMethodDialogState();
}

class _CustomMethodDialogState extends State<_CustomMethodDialog> {
  late final _controller = TextEditingController(
    text: HttpComposerController.presetMethods.contains(widget.initialMethod)
        ? ''
        : widget.initialMethod,
  );
  bool _showInvalid = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    if (_showInvalid) setState(() => _showInvalid = false);
  }

  void _submit() {
    final method = HttpComposerController.normalizeMethod(_controller.text);
    if (method == null) {
      setState(() => _showInvalid = true);
      return;
    }
    Navigator.of(context).pop(method);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    return ISpectAlertDialog(
      title: Text(l10n.composerCustomMethod),
      content: Semantics(
        label: l10n.composerMethod,
        child: ISpectTextField(
          controller: _controller,
          autofocus: true,
          hintText: 'SEARCH',
          errorText: _showInvalid ? l10n.composerCustomMethodInvalid : null,
          onChanged: _onChanged,
          onSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.apply)),
      ],
    );
  }
}

class _ClientPill extends StatelessWidget {
  const _ClientPill({required this.controller});

  final HttpComposerController controller;

  @override
  Widget build(BuildContext context) {
    final senders = controller.senders;
    return _SelectPill<String>(
      semanticsLabel: context.ispectL10n.composerClient,
      value: controller.selectedSenderId ?? senders.first.id,
      items: [for (final sender in senders) sender.id],
      labelOf: (id) => senders.firstWhere((s) => s.id == id).label,
      leading: Icons.dns_rounded,
      isExpanded: true,
      onSelected: controller.selectSender,
    );
  }
}

class _SelectPill<T> extends StatelessWidget {
  const _SelectPill({
    required this.semanticsLabel,
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onSelected,
    this.accentOf,
    this.leading,
    this.isExpanded = false,
    this.menuFooter = const [],
  });

  final String semanticsLabel;
  final T value;
  final List<T> items;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;
  final Color Function(T value)? accentOf;
  final IconData? leading;
  final bool isExpanded;
  final List<Widget> menuFooter;

  @override
  Widget build(BuildContext context) {
    final onSurface = context.appTheme.colorScheme.onSurface;
    final labelColor = accentOf?.call(value) ?? onSurface;
    final leadingIcon = leading;

    final label = Text(
      labelOf(value),
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: labelColor,
        fontWeight: FontWeight.w700,
        fontSize: 14,
      ),
    );

    return MenuAnchor(
      alignmentOffset: const Offset(0, 4),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(context.ispectCardColor),
        elevation: const WidgetStatePropertyAll(8),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 6),
        ),
        shape: WidgetStatePropertyAll(
          ISpectSquircle.border(
            side: BorderSide(color: context.ispectSubtleBorderColor),
          ),
        ),
      ),
      menuChildren: [
        for (final item in items)
          _SelectMenuItem<T>(
            label: labelOf(item),
            color: accentOf?.call(item),
            selected: item == value,
            onPressed: () => onSelected(item),
          ),
        ...menuFooter,
      ],
      builder: (context, menu, _) => ISpectBorderedSurface(
        onTap: () => menu.isOpen ? menu.close() : menu.open(),
        semanticsLabel: '$semanticsLabel, ${labelOf(value)}',
        backgroundColor: context.ispectCardColor,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
          children: [
            if (leadingIcon != null) ...[
              Icon(
                leadingIcon,
                size: 16,
                color: onSurface.withValues(alpha: 0.7),
              ),
              const Gap(8),
            ],
            if (isExpanded) Expanded(child: label) else label,
            const Gap(8),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: onSurface.withValues(alpha: 0.7),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectMenuItem<T> extends StatelessWidget {
  const _SelectMenuItem({
    required this.label,
    required this.selected,
    required this.onPressed,
    this.color,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final primary = context.ispectPrimaryColor;
    return MenuItemButton(
      onPressed: onPressed,
      trailingIcon: selected
          ? Icon(Icons.check_rounded, size: 18, color: primary)
          : null,
      child: Text(
        label,
        style: TextStyle(
          color: color ?? context.appTheme.colorScheme.onSurface,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}

class _ComposerSection extends StatelessWidget {
  const _ComposerSection({
    required this.title,
    required this.child,
    this.count,
  });

  final String title;
  final Widget child;
  final int? count;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _SectionHeader(title: title, count: count),
      ISpectBorderedSurface(
        backgroundColor: context.ispectCardColor,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: child,
      ),
    ],
  );
}

class _KeyValueSection extends StatelessWidget {
  const _KeyValueSection({
    required this.title,
    required this.addLabel,
    required this.rows,
    required this.onAdd,
    required this.onRemove,
    required this.onEdit,
  });

  final String title;
  final String addLabel;
  final List<ComposerKeyValue> rows;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;
  final _RowEdit onEdit;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(title: title),
          _SlimAddButton(label: addLabel, onTap: onAdd),
        ],
      );
    }
    return _ComposerSection(
      title: title,
      count: rows.length,
      child: _KeyValueEditor(
        rows: rows,
        addLabel: addLabel,
        onAdd: onAdd,
        onRemove: onRemove,
        onEdit: onEdit,
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.count});

  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final badgeCount = count;
    return ISpectSectionLabel(
      title: title,
      padding: _kSectionPadding,
      trailing: badgeCount != null && badgeCount > 0
          ? _CountBadge(count: badgeCount)
          : null,
    );
  }
}

class _SlimAddButton extends StatelessWidget {
  const _SlimAddButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = context.ispectPrimaryColor;
    return ISpectBorderedSurface(
      onTap: onTap,
      backgroundColor: Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.add_rounded, size: 18, color: primary),
          const Gap(8),
          Flexible(
            child: Text(
              label,
              style: TextStyle(color: primary, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final onSurface = context.appTheme.colorScheme.onSurface;
    return DecoratedBox(
      decoration: ISpectSquircle.decoration(
        color: onSurface.withValues(alpha: 0.06),
        radius: ISpectConstants.standardBorderRadius,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        child: Text(
          '$count',
          style: TextStyle(
            color: onSurface.withValues(alpha: 0.7),
            fontSize: 11,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _BodyEditor extends StatelessWidget {
  const _BodyEditor({required this.controller, required this.bodyController});

  final HttpComposerController controller;
  final TextEditingController bodyController;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final kind = controller.bodyKind;
    final editor = switch (kind) {
      ComposerBodyKind.none => null,
      ComposerBodyKind.json || ComposerBodyKind.text => ISpectTextField(
        controller: bodyController,
        minLines: 4,
        maxLines: 12,
        onChanged: controller.setBodyText,
      ),
      ComposerBodyKind.formUrlEncoded => _KeyValueEditor(
        rows: controller.formFields,
        addLabel: l10n.composerAddField,
        onAdd: controller.addFormField,
        onRemove: controller.removeFormFieldAt,
        onEdit: controller.updateFormField,
      ),
      ComposerBodyKind.multipart => _MultipartEditor(controller: controller),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _BodyKindSelector(selected: kind, onSelected: controller.setBodyKind),
        if (editor != null) ...[const Gap(12), editor],
      ],
    );
  }
}

class _BodyKindSelector extends StatelessWidget {
  const _BodyKindSelector({required this.selected, required this.onSelected});

  final ComposerBodyKind selected;
  final ValueChanged<ComposerBodyKind> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final kind in ComposerBodyKind.values)
        ChoiceChip(
          label: Text(_bodyKindLabel(context.ispectL10n, kind)),
          selected: kind == selected,
          materialTapTargetSize: context.ispectTapTargetSize,
          onSelected: (_) => onSelected(kind),
        ),
    ],
  );

  static String _bodyKindLabel(
    ISpectGeneratedLocalization l10n,
    ComposerBodyKind kind,
  ) => switch (kind) {
    ComposerBodyKind.none => l10n.composerBodyNone,
    ComposerBodyKind.json => 'JSON',
    ComposerBodyKind.text => l10n.composerBodyText,
    ComposerBodyKind.formUrlEncoded => l10n.composerBodyForm,
    ComposerBodyKind.multipart => l10n.composerBodyMultipart,
  };
}

class _MultipartEditor extends StatelessWidget {
  const _MultipartEditor({required this.controller});

  final HttpComposerController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _KeyValueEditor(
          rows: controller.multipartFields,
          addLabel: l10n.composerAddField,
          onAdd: controller.addMultipartField,
          onRemove: controller.removeMultipartFieldAt,
          onEdit: controller.updateMultipartField,
        ),
        for (final (index, file) in controller.multipartFiles.indexed)
          _FileRow(
            key: ObjectKey(file),
            file: file,
            onFieldChanged: (field) => controller.updateFileField(index, field),
            onRemove: () => controller.removeFileAt(index),
          ),
        if (controller.canAttachFiles)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.composerAttachFile),
              onPressed: () => controller.attachFile('file'),
            ),
          ),
      ],
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.file,
    required this.onFieldChanged,
    required this.onRemove,
    super.key,
  });

  final ComposerFile file;
  final ValueChanged<String> onFieldChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: TextFormField(
            initialValue: file.field,
            style: ISpectInputStyle.textStyle(context),
            decoration: ispectInputDecoration(
              context,
              hintText: context.ispectL10n.composerKeyHint,
            ),
            onChanged: onFieldChanged,
          ),
        ),
        const Gap(8),
        Expanded(
          child: Row(
            children: [
              const Icon(Icons.attach_file_rounded, size: 18),
              const Gap(4),
              Expanded(
                child: Text(
                  file.file.filename,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        _RemoveButton(onPressed: onRemove),
      ],
    ),
  );
}

class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.close_rounded),
    tooltip: context.ispectL10n.bugReportRemoveScreenshot,
    onPressed: onPressed,
  );
}

class _KeyValueEditor extends StatelessWidget {
  const _KeyValueEditor({
    required this.rows,
    required this.addLabel,
    required this.onAdd,
    required this.onRemove,
    required this.onEdit,
  });

  final List<ComposerKeyValue> rows;
  final String addLabel;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;
  final _RowEdit onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < rows.length; i++)
          Padding(
            key: ObjectKey(rows[i]),
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: rows[i].key,
                    style: ISpectInputStyle.textStyle(context),
                    decoration: ispectInputDecoration(
                      context,
                      hintText: l10n.composerKeyHint,
                    ),
                    onChanged: (value) => onEdit(i, key: value),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    initialValue: rows[i].value,
                    style: ISpectInputStyle.textStyle(context),
                    decoration: ispectInputDecoration(
                      context,
                      hintText: l10n.composerValueHint,
                    ),
                    onChanged: (value) => onEdit(i, value: value),
                  ),
                ),
                _RemoveButton(onPressed: () => onRemove(i)),
              ],
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            icon: const Icon(Icons.add_rounded),
            label: Text(addLabel),
            onPressed: onAdd,
          ),
        ),
      ],
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({required this.controller});

  final HttpComposerController controller;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: controller.isSending
        ? null
        : () {
            FocusManager.instance.primaryFocus?.unfocus();
            unawaited(controller.send());
          },
    icon: controller.isSending
        ? const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.send_rounded),
    label: Text(
      controller.isSending
          ? context.ispectL10n.composerSending
          : context.ispectL10n.composerSend,
    ),
    style: FilledButton.styleFrom(
      minimumSize: const Size(double.infinity, 50),
      shape: ISpectSquircle.border(),
    ),
  );
}

class _WithheldNotice extends StatelessWidget {
  const _WithheldNotice({required this.controller});

  final HttpComposerController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final headerNames = controller.withheldHeaderNames;
    final textStyle = TextStyle(
      color: context.appTheme.textColor.withValues(alpha: 0.85),
      height: 1.4,
    );
    return DecoratedBox(
      key: const ValueKey('composer-withheld-notice'),
      decoration: ISpectSquircle.decoration(
        color: JsonColors.statusWarning.withValues(alpha: 0.1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.visibility_off_outlined,
              size: 18,
              color: JsonColors.statusWarning,
            ),
            const Gap(10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (controller.bodyWithheld)
                    Text(l10n.composerBodyWithheld, style: textStyle),
                  if (controller.bodyWithheld && headerNames.isNotEmpty)
                    const Gap(ISpectConstants.standardGap),
                  if (headerNames.isNotEmpty)
                    Text(
                      l10n.composerHeadersWithheld(headerNames.join(', ')),
                      style: textStyle,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ValidationText extends StatelessWidget {
  const _ValidationText({required this.error});

  final ComposerValidation error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final color = context.appTheme.colorScheme.error;
    final message = switch (error) {
      ComposerValidation.urlRequired => l10n.composerErrorUrlRequired,
      ComposerValidation.urlInvalid => l10n.composerErrorUrlInvalid,
      ComposerValidation.jsonInvalid => l10n.composerErrorInvalidJson,
      ComposerValidation.noClient => l10n.composerErrorNoClient,
    };
    return Row(
      children: [
        Icon(Icons.error_outline_rounded, size: 18, color: color),
        const Gap(8),
        Expanded(
          child: Text(message, style: TextStyle(color: color)),
        ),
      ],
    );
  }
}

class _ResultView extends StatelessWidget {
  const _ResultView({
    required this.result,
    required this.jsonData,
    required this.text,
    this.previewMaxLines = _kInlinePreviewMaxLines,
  });

  final NetworkReplayResult result;
  final Map<String, dynamic>? jsonData;
  final String text;
  final int previewMaxLines;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final status = result.statusCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ISpectSectionLabel(
          title: l10n.composerResponse,
          padding: _kSectionPadding,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _StatusChip(status: status),
              if (result.durationMs case final durationMs?) ...[
                const Gap(8),
                Text(
                  l10n.durationLabel(Duration(milliseconds: durationMs)),
                  style: TextStyle(
                    color: context.appTheme.colorScheme.onSurface.withValues(
                      alpha: 0.7,
                    ),
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (jsonData case final data?)
          _JsonResultCard(data: data, preview: text, maxLines: previewMaxLines)
        else
          ISpectBorderedSurface(
            backgroundColor: context.ispectCardColor,
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              text,
              style: ISpectInputStyle.textStyle(context),
            ),
          ),
      ],
    );
  }
}

class _JsonResultCard extends StatelessWidget {
  const _JsonResultCard({
    required this.data,
    required this.preview,
    required this.maxLines,
  });

  final Map<String, dynamic> data;
  final String preview;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final primary = context.ispectPrimaryColor;
    return ISpectBorderedSurface(
      onTap: () => JsonScreen(data: data).push(context),
      backgroundColor: context.ispectCardColor,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            preview,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: ISpectInputStyle.textStyle(context),
          ),
          const Gap(10),
          Row(
            children: [
              Icon(Icons.data_object_rounded, size: 16, color: primary),
              const Gap(6),
              Expanded(
                child: Text(
                  context.ispectL10n.composerViewJson,
                  style: TextStyle(
                    color: primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              const ISpectChevron(),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final int? status;

  @override
  Widget build(BuildContext context) {
    final status = this.status;
    final color = status == null
        ? JsonColors.statusError
        : JsonColors.statusCodeColors(status).$1;
    return DecoratedBox(
      decoration: ISpectSquircle.decoration(
        color: color.withValues(alpha: 0.12),
        radius: ISpectConstants.standardBorderRadius,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          status == null ? context.ispectL10n.error : '$status',
          style: TextStyle(
            color: JsonColors.statusTextColorFor(
              color,
              Theme.of(context).brightness,
            ),
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
