import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/features/display/display_overrides_controller.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:ispect/src/features/tools/presentation/widgets/active_changes_bar.dart';
import 'package:material_ui/material_ui.dart';

const double _kContentMaxWidth = 720;

/// Changes how the app behind ISpect is displayed.
class DisplayOverridesScreen extends StatelessWidget {
  const DisplayOverridesScreen({required this.tools, super.key});

  final AppTools tools;

  static Route<void> route({
    required ISpectScopeModel model,
    required AppTools tools,
  }) => MaterialPageRoute<void>(
    builder: (_) => ISpectScopeController(
      model: model,
      child: DisplayOverridesScreen(tools: tools),
    ),
    settings: const RouteSettings(name: 'ISpect Display'),
  );

  @override
  Widget build(BuildContext context) => ISpectThemeScope(
    child: Builder(
      builder: (context) => ListenableBuilder(
        listenable: tools.display,
        builder: (context, _) => _buildScaffold(context),
      ),
    ),
  );

  Widget _buildScaffold(BuildContext context) => Scaffold(
    backgroundColor: context.ispectThemeBackground,
    appBar: ISpectFlatAppBar(
      title: ISpectAppBarTitle(
        child: Text(context.ispectL10n.displayOverrides),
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
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _settings(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _settings(BuildContext context) {
    final l10n = context.ispectL10n;
    final display = tools.display;
    final app = context.findAncestorWidgetOfExactType<MaterialApp>();
    return [
      Text(l10n.displayAppBehind),
      const Gap(12),
      _ChoiceSetting<double?>(
        identifier: 'ispect-tools-display-text-size',
        title: l10n.displayTextSize,
        selected: display.textScale,
        choices: [
          (id: 'default', value: null, label: l10n.displayDefault),
          for (final scale in DisplayOverridesController.textScales)
            (
              id: '${(scale * 100).round()}',
              value: scale,
              label: DisplayOverridesController.textScaleLabel(scale),
            ),
        ],
        onSelected: (value) => display.textScale = value,
      ),
      const Gap(8),
      _ChoiceSetting<Brightness?>(
        identifier: 'ispect-tools-display-theme',
        title: l10n.displayTheme,
        note: app != null && app.darkTheme == null
            ? l10n.displayNoDarkTheme
            : null,
        selected: display.brightness,
        choices: [
          (id: 'default', value: null, label: l10n.displayDefault),
          (id: 'light', value: Brightness.light, label: l10n.displayLight),
          (id: 'dark', value: Brightness.dark, label: l10n.displayDark),
        ],
        onSelected: (value) => display.brightness = value,
      ),
      const Gap(8),
      _ChoiceSetting<TextDirection?>(
        identifier: 'ispect-tools-display-direction',
        title: l10n.displayDirection,
        selected: display.direction,
        choices: [
          (id: 'default', value: null, label: l10n.displayDefault),
          (id: 'ltr', value: TextDirection.ltr, label: l10n.displayLeftToRight),
          (id: 'rtl', value: TextDirection.rtl, label: l10n.displayRightToLeft),
        ],
        onSelected: (value) => display.direction = value,
      ),
      const Gap(8),
      _SwitchSetting(
        identifier: 'ispect-tools-display-bold-text',
        title: l10n.displayBoldText,
        value: display.boldText ?? false,
        onChanged: (on) => display.boldText = on ? true : null,
      ),
      const Gap(8),
      _SwitchSetting(
        identifier: 'ispect-tools-display-reduced-motion',
        title: l10n.displayReducedMotion,
        note: l10n.displayReducedMotionHint,
        value: display.reduceMotion ?? false,
        onChanged: (on) => display.reduceMotion = on ? true : null,
      ),
    ];
  }
}

class _ChoiceSetting<T> extends StatelessWidget {
  const _ChoiceSetting({
    required this.identifier,
    required this.title,
    required this.selected,
    required this.choices,
    required this.onSelected,
    this.note,
  });

  final String identifier;
  final String title;
  final String? note;
  final T selected;
  final List<({String id, T value, String label})> choices;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => ISpectBorderedSurface(
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title)),
          if (note != null) ...[
            const Gap(4),
            Text(note!, style: Theme.of(context).textTheme.bodySmall),
          ],
          const Gap(8),
          Wrap(
            spacing: 8,
            children: [
              for (final choice in choices)
                Semantics(
                  identifier: '$identifier-${choice.id}',
                  child: ChoiceChip(
                    label: Text(choice.label),
                    selected: choice.value == selected,
                    showCheckmark: true,
                    materialTapTargetSize: context.ispectTapTargetSize,
                    onSelected: (_) => onSelected(choice.value),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _SwitchSetting extends StatelessWidget {
  const _SwitchSetting({
    required this.identifier,
    required this.title,
    required this.value,
    required this.onChanged,
    this.note,
  });

  final String identifier;
  final String title;
  final String? note;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => ISpectBorderedSurface(
    padding: EdgeInsets.zero,
    child: Material(
      type: MaterialType.transparency,
      child: Semantics(
        identifier: identifier,
        child: SwitchListTile(
          title: Text(title),
          subtitle: note == null ? null : Text(note!),
          value: value,
          onChanged: onChanged,
        ),
      ),
    ),
  );
}
