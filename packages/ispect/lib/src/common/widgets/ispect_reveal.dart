import 'package:ispect/src/common/extensions/context.dart';
import 'package:material_ui/material_ui.dart';

/// Content that slides open below its header and folds back.
///
/// [builder] runs only while some of the content shows.
class ISpectReveal extends StatefulWidget {
  const ISpectReveal({
    required this.isExpanded,
    required this.builder,
    super.key,
  });

  final bool isExpanded;
  final WidgetBuilder builder;

  @override
  State<ISpectReveal> createState() => _ISpectRevealState();
}

class _ISpectRevealState extends State<ISpectReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ISpectMotion.short,
    value: widget.isExpanded ? 1 : 0,
  )..addStatusListener(_onStatus);
  late final CurvedAnimation _size = CurvedAnimation(
    parent: _controller,
    curve: ISpectMotion.standardCurve,
    reverseCurve: ISpectMotion.standardCurve.flipped,
  );

  void _onStatus(AnimationStatus status) {
    if (status.isDismissed) setState(() {});
  }

  @override
  void didUpdateWidget(ISpectReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isExpanded == widget.isExpanded) return;
    if (context.ispectReducesMotion) {
      _controller.value = widget.isExpanded ? 1 : 0;
    } else if (widget.isExpanded) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _size.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      !widget.isExpanded && _controller.isDismissed
      ? const SizedBox(width: double.infinity)
      : SizeTransition(
          sizeFactor: _size,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: double.infinity,
            child: widget.builder(context),
          ),
        );
}
