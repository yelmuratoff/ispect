import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:material_ui/material_ui.dart';

/// The arrow of everything that unfolds: down when closed, up when open.
class ISpectExpandIcon extends StatelessWidget {
  const ISpectExpandIcon({
    required this.isExpanded,
    this.size = ISpectConstants.rowIconSize,
    this.color,
    super.key,
  });

  final bool isExpanded;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => AnimatedRotation(
    turns: isExpanded ? 0.5 : 0,
    duration: context.ispectMotion(ISpectMotion.short),
    curve: ISpectMotion.standardCurve,
    child: Icon(Icons.expand_more_rounded, size: size, color: color),
  );
}
