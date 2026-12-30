import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_input.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/features/storage/storage_controller.dart';
import 'package:ispect/src/features/storage/storage_entry_screen.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:ispect/src/features/tools/presentation/widgets/active_changes_bar.dart';
import 'package:material_ui/material_ui.dart';

const double _kContentMaxWidth = 720;

/// The keys of a storage, or the storages when there are several.
class StorageScreen extends StatelessWidget {
  const StorageScreen({required this.tools, this.storageId, super.key});

  final AppTools tools;
  final String? storageId;

  static Route<void> route({
    required ISpectScopeModel model,
    required AppTools tools,
    String? storageId,
  }) => MaterialPageRoute<void>(
    builder: (_) => ISpectScopeController(
      model: model,
      child: StorageScreen(tools: tools, storageId: storageId),
    ),
    settings: const RouteSettings(name: 'ISpect Storage'),
  );

  @override
  Widget build(BuildContext context) => ISpectThemeScope(
    child: Builder(
      builder: (context) => ListenableBuilder(
        listenable: tools.storage,
        builder: (context, _) => _buildScaffold(context),
      ),
    ),
  );

  Widget _buildScaffold(BuildContext context) {
    final storages = tools.storage.storages;
    final id = storageId ?? (storages.length == 1 ? storages.single.id : null);
    final storage = id == null ? null : tools.storage.storageOf(id);
    return Scaffold(
      backgroundColor: context.ispectThemeBackground,
      appBar: ISpectFlatAppBar(
        title: ISpectAppBarTitle(
          child: Text(storage?.name ?? context.ispectL10n.storage),
        ),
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
                ActiveChangesBar(tools: tools, opensTools: false),
                Expanded(
                  child: storage == null
                      ? _StorageList(tools: tools)
                      : _KeyList(
                          key: ValueKey(storage.id),
                          tools: tools,
                          storage: storage,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StorageList extends StatelessWidget {
  const _StorageList({required this.tools});

  final AppTools tools;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(12),
    children: [
      for (final storage in tools.storage.storages) ...[
        _Row(
          identifier: 'ispect-tools-storage-${storage.id}',
          title: storage.name,
          onTap: () => Navigator.of(context).push(
            StorageScreen.route(
              model: ISpect.read(context),
              tools: tools,
              storageId: storage.id,
            ),
          ),
        ),
        const Gap(8),
      ],
    ],
  );
}

class _KeyList extends StatefulWidget {
  const _KeyList({required this.tools, required this.storage, super.key});

  final AppTools tools;
  final ISpectStorage storage;

  @override
  State<_KeyList> createState() => _KeyListState();
}

class _KeyListState extends State<_KeyList> {
  late final StorageKeysController _keys = StorageKeysController(
    storages: widget.tools.storage,
    storageId: widget.storage.id,
  );
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_keys.load());
  }

  @override
  void dispose() {
    _keys.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _keys,
    builder: (context, _) {
      final l10n = context.ispectL10n;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.storage.allowsChanges)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Text(l10n.storageReadOnly),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Semantics(
              identifier: 'ispect-tools-storage-search',
              child: ISpectTextField(
                controller: _search,
                hintText: l10n.search,
                prefixIcon: const Icon(Icons.search_rounded),
                onChanged: (value) => _keys.query = value,
              ),
            ),
          ),
          Expanded(child: _body(context)),
        ],
      );
    },
  );

  Widget _body(BuildContext context) {
    final l10n = context.ispectL10n;
    if (_keys.isLoading) {
      return Center(
        child: CircularProgressIndicator(semanticsLabel: widget.storage.name),
      );
    }
    if (_keys.failed) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Semantics(liveRegion: true, child: Text(l10n.storageLoadFailed)),
            const Gap(8),
            Semantics(
              identifier: 'ispect-tools-storage-try-again',
              child: FilledButton.tonal(
                style: FilledButton.styleFrom(
                  minimumSize: context.ispectMinButtonSize,
                ),
                onPressed: () => unawaited(_keys.load()),
                child: Text(l10n.storageTryAgain),
              ),
            ),
          ],
        ),
      );
    }
    final keys = _keys.visible;
    if (keys.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Text(l10n.storageNoKeys, textAlign: TextAlign.center),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      itemCount: keys.length,
      itemBuilder: (context, index) {
        final key = keys[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _Row(
            identifier: 'ispect-tools-storage-key-$key',
            title: key,
            onTap: () => Navigator.of(context).push(
              StorageEntryScreen.route(
                model: ISpect.read(context),
                tools: widget.tools,
                storageId: widget.storage.id,
                entryKey: key,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.identifier,
    required this.title,
    required this.onTap,
  });

  final String identifier;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ISpectBorderedSurface(
    padding: EdgeInsets.zero,
    child: Material(
      type: MaterialType.transparency,
      child: Semantics(
        identifier: identifier,
        button: true,
        child: ListTile(
          title: Text(title),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        ),
      ),
    ),
  );
}
