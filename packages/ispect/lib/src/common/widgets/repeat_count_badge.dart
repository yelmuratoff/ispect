import 'package:ispect/src/common/widgets/ispect_badge.dart';
import 'package:material_ui/material_ui.dart';

class RepeatCountBadge extends StatelessWidget {
  const RepeatCountBadge({required this.count, super.key});

  final int count;

  @override
  Widget build(BuildContext context) => ISpectBadge.neutral(label: '×$count');
}
