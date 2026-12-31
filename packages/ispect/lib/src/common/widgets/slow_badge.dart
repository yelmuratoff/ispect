import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/common/widgets/ispect_badge.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:material_ui/material_ui.dart';

class SlowBadge extends StatelessWidget {
  const SlowBadge({required this.durationMs, super.key});

  final int durationMs;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    return ISpectBadge(
      label: l10n.slowCall(
        l10n.durationLabel(Duration(milliseconds: durationMs)),
      ),
      color: JsonColors.statusWarning,
    );
  }
}
