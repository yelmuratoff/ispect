import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:material_ui/material_ui.dart';

class RepeatCountBadge extends StatelessWidget {
  const RepeatCountBadge({required this.count, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final textColor = context.appTheme.textColor;
    return DecoratedBox(
      decoration: ISpectSquircle.decoration(
        color: textColor.withValues(alpha: 0.1),
        radius: ISpectConstants.smallBorderRadius,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        child: Text(
          '×$count',
          maxLines: 1,
          style: TextStyle(
            color: textColor.withValues(alpha: 0.8),
            fontSize: 10,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
