import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/features/controls/control_tile.dart';
import 'package:ispect/src/features/tools/controllers/app_tools.dart';
import 'package:ispect/src/features/tools/presentation/widgets/active_changes_bar.dart';
import 'package:material_ui/material_ui.dart';

const double _kContentMaxWidth = 720;

/// The controls the app declared.
class ControlsScreen extends StatefulWidget {
  const ControlsScreen({required this.tools, super.key});

  final AppTools tools;

  static Route<void> route({
    required ISpectScopeModel model,
    required AppTools tools,
  }) => MaterialPageRoute<void>(
    builder: (_) => ISpectScopeController(
      model: model,
      child: ControlsScreen(tools: tools),
    ),
    settings: const RouteSettings(name: 'ISpect Controls'),
  );

  @override
  State<ControlsScreen> createState() => _ControlsScreenState();
}

class _ControlsScreenState extends State<ControlsScreen> {
  late final AppLifecycleListener _lifecycle;
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: widget.tools.controls.refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _opened = true;
      widget.tools.controls.open();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    if (_opened) widget.tools.controls.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ISpectThemeScope(
    child: Builder(
      builder: (context) => ListenableBuilder(
        listenable: widget.tools.controls,
        builder: (context, _) => _buildScaffold(context),
      ),
    ),
  );

  Widget _buildScaffold(BuildContext context) {
    final controller = widget.tools.controls;
    return Scaffold(
      backgroundColor: context.ispectThemeBackground,
      appBar: ISpectFlatAppBar(
        title: ISpectAppBarTitle(child: Text(context.ispectL10n.controls)),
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
                      children: [
                        for (final control in controller.controls) ...[
                          ControlTile(
                            key: ValueKey(control.id),
                            control: control,
                            controller: controller,
                          ),
                          const Gap(8),
                        ],
                      ],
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
}
