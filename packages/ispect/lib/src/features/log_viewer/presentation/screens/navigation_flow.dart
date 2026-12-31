import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/observers/transition.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_empty_view.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_page_width.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/navigation_flow/actions_sheet.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/navigation_flow/navigation_transition_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

class ISpectNavigationFlowScreen extends StatefulWidget {
  const ISpectNavigationFlowScreen({
    required this.observer,
    this.log,
    super.key,
  });

  final ISpectNavigatorObserver observer;
  final ISpectLogData? log;

  void push(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => this,
        settings: RouteSettings(
          name: 'ISpect Navigation Flow Screen',
          arguments: log != null ? {'id': log?.traceCorrelationId} : null,
        ),
      ),
    );
  }

  @override
  State<ISpectNavigationFlowScreen> createState() =>
      _ISpectNavigationFlowScreenState();
}

class _ISpectNavigationFlowScreenState
    extends State<ISpectNavigationFlowScreen> {
  late final List<RouteTransition> _items;

  @override
  void initState() {
    super.initState();
    _items = widget.observer.transitions.reversed.toList();
  }

  @override
  Widget build(BuildContext context) =>
      ISpectThemeScope(child: Builder(builder: _buildScaffold));

  Widget _buildScaffold(BuildContext context) => Scaffold(
    backgroundColor: context.ispectThemeBackground,
    appBar: ISpectFlatAppBar(
      title: ISpectAppBarTitle(child: Text(context.ispectL10n.navigationFlow)),
      leading: const ISpectAppBarBackButton(),
      actions: [
        ISpectAppBarIconButton(
          icon: Icons.more_horiz_rounded,
          tooltip: context.ispectL10n.moreOptions,
          onPressed: () {
            ISpectNavigationFlowActionsSheet(
              items: _items,
              transition: null,
              log: widget.log,
            ).show(context);
          },
        ),
      ],
    ),
    body: _items.isEmpty
        ? ISpectEmptyView(
            icon: Icons.route_rounded,
            title: context.ispectL10n.noNavigationTransitions,
            hint: context.ispectL10n.navigationEmptyHint,
          )
        : ISpectPageWidth(
            child: SuperListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: _items.length,
              separatorBuilder: (_, _) => const Gap(8),
              itemBuilder: (context, index) => NavigationTransitionCard(
                transition: _items[index],
                index: index,
                totalItems: _items.length,
                log: widget.log,
                selectedTransitionId: widget.log?.traceCorrelationId,
                items: _items,
              ),
            ),
          ),
  );
}
