import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/src/common/widgets/ispect_toggle_chip.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_ispect.dart';

void main() {
  testWidgets('a tap reports and a screen reader hears whether it is on', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var isSelected = false;
    await tester.pumpWidget(
      appShell(
        Center(
          child: StatefulBuilder(
            builder: (context, setState) => ISpectToggleChip(
              icon: Icons.route_rounded,
              color: Colors.purple,
              label: 'route',
              semanticsLabel: 'Navigation events',
              isSelected: isSelected,
              onTap: () => setState(() => isSelected = !isSelected),
            ),
          ),
        ),
      ),
    );

    for (final expected in [false, true]) {
      expect(isSelected, expected);
      expect(
        tester.getSemantics(find.byType(ISpectToggleChip)),
        isSemantics(
          label: 'Navigation events',
          hasToggledState: true,
          isToggled: expected,
          hasTapAction: true,
        ),
      );
      await tester.tap(find.text('route'));
      await tester.pumpAndSettle();
    }
    handle.dispose();
  });
}
