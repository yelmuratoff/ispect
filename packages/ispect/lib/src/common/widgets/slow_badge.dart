import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:material_ui/material_ui.dart';

class SlowBadge extends StatelessWidget {
  const SlowBadge({required this.durationMs, super.key});

  final int durationMs;

  @override
  Widget build(BuildContext context) {
    final duration = durationMs < 1000
        ? '${durationMs}ms'
        : '${(durationMs / 1000).toStringAsFixed(1)}s';
    return DecoratedBox(
      decoration: ISpectSquircle.decoration(
        color: JsonColors.statusWarning.withValues(alpha: 0.12),
        radius: ISpectConstants.smallBorderRadius,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        child: Text(
          context.ispectL10n.slowCall(duration),
          style: TextStyle(
            color: JsonColors.statusTextColorFor(
              JsonColors.statusWarning,
              context.appTheme.brightness,
            ),
            fontSize: 10,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
