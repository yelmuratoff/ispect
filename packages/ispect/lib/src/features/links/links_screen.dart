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
import 'package:ispect/src/features/links/links_controller.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:ispect/src/features/tools/presentation/widgets/active_changes_bar.dart';
import 'package:material_ui/material_ui.dart';

const double _kContentMaxWidth = 720;

/// Opens a link in the app.
class LinksScreen extends StatefulWidget {
  const LinksScreen({required this.tools, super.key});

  final AppTools tools;

  static Route<void> route({
    required ISpectScopeModel model,
    required AppTools tools,
  }) => MaterialPageRoute<void>(
    builder: (_) => ISpectScopeController(
      model: model,
      child: LinksScreen(tools: tools),
    ),
    settings: const RouteSettings(name: 'ISpect Links'),
  );

  @override
  State<LinksScreen> createState() => _LinksScreenState();
}

class _LinksScreenState extends State<LinksScreen> {
  final _input = TextEditingController();
  bool _isInvalid = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _submit() {
    final link = LinksController.parse(_input.text);
    if (link == null) {
      setState(() => _isInvalid = true);
      return;
    }
    _input.clear();
    setState(() => _isInvalid = false);
    _open(context, link);
  }

  void _open(BuildContext context, Uri link) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final message = context.ispectL10n.linksFailed;
    Navigator.of(context).popUntil(
      (route) =>
          route.isFirst ||
          !(route.settings.name?.startsWith('ISpect') ?? false),
    );
    unawaited(_report(widget.tools.links.open(link), messenger, message));
  }

  Future<void> _report(
    Future<bool> opening,
    ScaffoldMessengerState? messenger,
    String message,
  ) async {
    if (await opening || messenger == null || !messenger.mounted) return;
    unawaited(
      ISpectToaster.showErrorToast(
        null,
        title: message,
        messenger: messenger,
      ).catchError((Object _) {}),
    );
  }

  @override
  Widget build(BuildContext context) => ISpectThemeScope(
    child: Builder(
      builder: (context) => ListenableBuilder(
        listenable: widget.tools.links,
        builder: (context, _) => _buildScaffold(context),
      ),
    ),
  );

  Widget _buildScaffold(BuildContext context) {
    final l10n = context.ispectL10n;
    final recent = widget.tools.links.recent;
    return Scaffold(
      backgroundColor: context.ispectThemeBackground,
      appBar: ISpectFlatAppBar(
        title: ISpectAppBarTitle(child: Text(l10n.links)),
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
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      ..._form(context),
                      if (recent.isNotEmpty) ..._recents(context, recent),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _form(BuildContext context) {
    final l10n = context.ispectL10n;
    return [
      Semantics(
        identifier: 'ispect-tools-links-field',
        child: ISpectTextField(
          controller: _input,
          labelText: l10n.linksField,
          keyboardType: TextInputType.url,
          onSubmitted: (_) => _submit(),
        ),
      ),
      if (_isInvalid) ...[
        const Gap(8),
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.linksInvalid,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
      const Gap(8),
      Semantics(
        identifier: 'ispect-tools-links-open',
        child: FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: context.ispectMinButtonSize,
          ),
          onPressed: _submit,
          child: Text(l10n.open),
        ),
      ),
    ];
  }

  List<Widget> _recents(BuildContext context, List<RecentLink> recent) {
    final l10n = context.ispectL10n;
    return [
      const Gap(16),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.linksRecent,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Semantics(
            identifier: 'ispect-tools-links-clear',
            child: TextButton(
              style: TextButton.styleFrom(
                minimumSize: context.ispectMinButtonSize,
              ),
              onPressed: widget.tools.links.clear,
              child: Text(l10n.linksClear),
            ),
          ),
        ],
      ),
      for (final (index, entry) in recent.indexed) ...[
        const Gap(8),
        ISpectBorderedSurface(
          padding: EdgeInsets.zero,
          child: Material(
            type: MaterialType.transparency,
            child: Semantics(
              identifier: 'ispect-tools-links-recent-$index',
              button: true,
              child: ListTile(
                title: Text(entry.masked.text),
                subtitle: entry.masked.parameters.isEmpty
                    ? null
                    : Text(
                        entry.masked.parameters
                            .map((pair) => '${pair.name}: ${pair.value}')
                            .join('\n'),
                      ),
                onTap: () => _open(context, entry.link),
              ),
            ),
          ),
        ),
      ],
    ];
  }
}
