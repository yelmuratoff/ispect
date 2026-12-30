import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/adaptive_sheet.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_alert_dialog.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_input.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/features/storage/storage_controller.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:ispect/src/features/tools/presentation/widgets/active_changes_bar.dart';
import 'package:material_ui/material_ui.dart';

const double _kContentMaxWidth = 720;
const Duration _kUndoDuration = Duration(seconds: 10);

/// One key of a storage and its masked value.
class StorageEntryScreen extends StatefulWidget {
  const StorageEntryScreen({
    required this.tools,
    required this.storageId,
    required this.entryKey,
    super.key,
  });

  final AppTools tools;
  final String storageId;
  final String entryKey;

  static Route<void> route({
    required ISpectScopeModel model,
    required AppTools tools,
    required String storageId,
    required String entryKey,
  }) => MaterialPageRoute<void>(
    builder: (_) => ISpectScopeController(
      model: model,
      child: StorageEntryScreen(
        tools: tools,
        storageId: storageId,
        entryKey: entryKey,
      ),
    ),
    settings: const RouteSettings(name: 'ISpect Storage Entry'),
  );

  @override
  State<StorageEntryScreen> createState() => _StorageEntryScreenState();
}

class _StorageEntryScreenState extends State<StorageEntryScreen> {
  StorageRead? _read;
  String? Function(ISpectGeneratedLocalization)? _failure;
  bool _editing = false;
  bool _busy = false;
  int _revision = 0;
  int _load = 0;

  StorageController get _controller => widget.tools.storage;

  @override
  void initState() {
    super.initState();
    _revision = _controller.revisionOf(widget.storageId, widget.entryKey);
    _controller.addListener(_onStorageChanged);
    unawaited(_reload());
  }

  @override
  void dispose() {
    _controller.removeListener(_onStorageChanged);
    super.dispose();
  }

  void _onStorageChanged() {
    final revision = _controller.revisionOf(widget.storageId, widget.entryKey);
    if (revision == _revision) return;
    _revision = revision;
    if (!_busy) unawaited(_reload());
  }

  Future<void> _reload() async {
    final load = ++_load;
    final read = await _controller.read(widget.storageId, widget.entryKey);
    if (!mounted || load != _load) return;
    setState(() {
      _read = read;
      _editing = false;
    });
  }

  Future<void> _save(Object value) async {
    setState(() {
      _busy = true;
      _failure = null;
    });
    final saved = await _controller.write(
      widget.storageId,
      widget.entryKey,
      value,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!saved) _failure = (l10n) => l10n.controlWriteFailed;
    });
    if (saved) await _reload();
  }

  Future<void> _delete(ISpectStorage storage) async {
    final l10n = context.ispectL10n;
    if (storage.hidesValues && !await _confirm()) return;
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() {
      _busy = true;
      _failure = null;
    });
    final deletion = await _controller.delete(
      widget.storageId,
      widget.entryKey,
    );
    if (deletion.done && messenger != null && messenger.mounted) {
      _announce(messenger, l10n, deletion.undo);
    }
    if (!mounted) return;
    if (!deletion.done) {
      setState(() {
        _busy = false;
        _failure = (l10n) => l10n.storageDeleteFailed;
      });
      return;
    }
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent) Navigator.of(context).pop();
  }

  Future<bool> _confirm() async {
    final l10n = context.ispectL10n;
    final confirmed = await showISpectDialog<bool>(
      context,
      builder: (dialogContext) => ISpectAlertDialog(
        title: Text(l10n.storageDeleteTitle(widget.entryKey)),
        content: Text(l10n.storageDeleteHidden),
        actions: [
          Semantics(
            identifier: 'ispect-tools-storage-delete-cancel',
            child: TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
          ),
          Semantics(
            identifier: 'ispect-tools-storage-delete-confirm',
            child: TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(
                foregroundColor: dialogContext.appTheme.colorScheme.error,
              ),
              child: Text(l10n.storageDelete),
            ),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  void _announce(
    ScaffoldMessengerState messenger,
    ISpectGeneratedLocalization l10n,
    Future<bool> Function()? undo,
  ) {
    messenger.hideCurrentSnackBar();
    final snackBar = messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ISpectConstants.toastBackgroundColor,
        duration: _kUndoDuration,
        content: Text(
          l10n.storageDeleted(widget.entryKey),
          style: const TextStyle(color: Colors.white),
        ),
        action: undo == null
            ? null
            : SnackBarAction(
                label: l10n.screenshotEditorUndo,
                textColor: Colors.white,
                onPressed: () => unawaited(_undo(messenger, l10n, undo)),
              ),
      ),
    );
    final timer = Timer(_kUndoDuration, () {
      if (messenger.mounted) snackBar.close();
    });
    unawaited(snackBar.closed.whenComplete(timer.cancel));
  }

  static Future<void> _undo(
    ScaffoldMessengerState messenger,
    ISpectGeneratedLocalization l10n,
    Future<bool> Function() undo,
  ) async {
    if (await undo() || !messenger.mounted) return;
    await ISpectToaster.showErrorToast(
      null,
      title: l10n.controlWriteFailed,
      messenger: messenger,
    );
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
    final storage = _controller.storageOf(widget.storageId);
    return Scaffold(
      backgroundColor: context.ispectThemeBackground,
      appBar: ISpectFlatAppBar(
        title: ISpectAppBarTitle(child: Text(widget.entryKey)),
        leading: const ISpectAppBarBackButton(),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _kContentMaxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ActiveChangesBar(tools: widget.tools, opensTools: false),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: storage == null
                          ? const []
                          : _content(context, storage),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, ISpectStorage storage) {
    final l10n = context.ispectL10n;
    final read = _read;
    final value = read?.value;
    final canDelete =
        storage.allowsChanges && (storage.hidesValues || value != null);
    final failure = _failure?.call(l10n);
    return [
      Semantics(header: true, child: SelectableText(widget.entryKey)),
      if (!storage.allowsChanges) ...[const Gap(8), Text(l10n.storageReadOnly)],
      const Gap(12),
      if (storage.hidesValues)
        Text(l10n.storageValuesHidden)
      else if (read == null)
        LinearProgressIndicator(semanticsLabel: widget.entryKey)
      else if (read.failed) ...[
        Semantics(liveRegion: true, child: Text(l10n.controlReadFailed)),
        const Gap(8),
        _Button(
          identifier: 'ispect-tools-storage-try-again',
          label: l10n.storageTryAgain,
          onPressed: () => unawaited(_reload()),
        ),
      ] else if (value == null)
        Text(l10n.storageNoValue)
      else if (_editing)
        _Editor(
          value: value,
          enabled: !_busy,
          onSave: (next) => unawaited(_save(next)),
          onCancel: () => setState(() {
            _editing = false;
            _failure = null;
          }),
        )
      else ...[
        ISpectBorderedSurface(
          semanticsIdentifier: 'ispect-tools-storage-value',
          child: SelectableText(value.text),
        ),
        if (value.isTruncated) ...[const Gap(8), Text(l10n.storageTruncated)],
      ],
      if (failure != null) ...[
        const Gap(8),
        Semantics(
          liveRegion: true,
          child: Text(
            failure,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
      if (!_editing && storage.allowsChanges) ...[
        const Gap(12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (value != null && value.isEditable)
              _Button(
                identifier: 'ispect-tools-storage-edit',
                label: l10n.storageEdit,
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _editing = true;
                        _failure = null;
                      }),
              ),
            if (canDelete)
              _Button(
                identifier: 'ispect-tools-storage-delete',
                label: l10n.storageDelete,
                isDestructive: true,
                onPressed: _busy ? null : () => unawaited(_delete(storage)),
              ),
          ],
        ),
      ],
    ];
  }
}

class _Button extends StatelessWidget {
  const _Button({
    required this.identifier,
    required this.label,
    required this.onPressed,
    this.isDestructive = false,
  });

  final String identifier;
  final String label;
  final VoidCallback? onPressed;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final minimumSize = context.ispectMinButtonSize;
    return Semantics(
      identifier: identifier,
      child: isDestructive
          ? TextButton(
              style: TextButton.styleFrom(
                minimumSize: minimumSize,
                foregroundColor: context.appTheme.colorScheme.error,
              ),
              onPressed: onPressed,
              child: Text(label),
            )
          : FilledButton.tonal(
              style: FilledButton.styleFrom(minimumSize: minimumSize),
              onPressed: onPressed,
              child: Text(label),
            ),
    );
  }
}

class _Editor extends StatefulWidget {
  const _Editor({
    required this.value,
    required this.enabled,
    required this.onSave,
    required this.onCancel,
  });

  final StorageValue value;
  final bool enabled;
  final ValueChanged<Object> onSave;
  final VoidCallback onCancel;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final _text = TextEditingController(text: widget.value.editText);
  late bool _flag = widget.value.flag;
  late Object? _parsed = _parse();
  bool _touched = false;

  bool get _isBoolean => widget.value.kind == StorageValueKind.boolean;

  Object? _parse() => parseStorageValue(widget.value.kind, _text.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final kind = widget.value.kind;
    final next = _isBoolean
        ? _flag
        : widget.value.isMasked && !_touched
        ? null
        : _parsed;
    final error = !_touched || _parsed != null
        ? null
        : kind == StorageValueKind.textList
        ? l10n.storageEnterList
        : l10n.controlEnterNumber;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.value.isMasked) ...[Text(l10n.storageMasked), const Gap(8)],
        if (_isBoolean)
          Material(
            type: MaterialType.transparency,
            child: Semantics(
              identifier: 'ispect-tools-storage-field',
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.storageValue),
                value: _flag,
                onChanged: widget.enabled
                    ? (on) => setState(() => _flag = on)
                    : null,
              ),
            ),
          )
        else
          Semantics(
            identifier: 'ispect-tools-storage-field',
            child: ISpectTextField(
              controller: _text,
              labelText: l10n.storageValue,
              errorText: error,
              keyboardType: switch (kind) {
                StorageValueKind.integer || StorageValueKind.decimal =>
                  const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                _ => TextInputType.multiline,
              },
              minLines: 1,
              maxLines: switch (kind) {
                StorageValueKind.integer || StorageValueKind.decimal => 1,
                _ => 8,
              },
              onChanged: (_) => setState(() {
                _touched = true;
                _parsed = _parse();
              }),
            ),
          ),
        const Gap(12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Button(
              identifier: 'ispect-tools-storage-save',
              label: l10n.storageSave,
              onPressed: widget.enabled && next != null
                  ? () => widget.onSave(next)
                  : null,
            ),
            _Button(
              identifier: 'ispect-tools-storage-cancel',
              label: l10n.cancel,
              onPressed: widget.enabled ? widget.onCancel : null,
            ),
          ],
        ),
      ],
    );
  }
}
