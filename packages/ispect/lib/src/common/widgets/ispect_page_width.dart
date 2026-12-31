import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps the content of a screen in a readable column on wide windows.
class ISpectPageWidth extends StatelessWidget {
  const ISpectPageWidth({
    required this.child,
    this.maxWidth = ISpectConstants.pageMaxWidth,
    super.key,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}
