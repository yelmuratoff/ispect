import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_ispect.dart';

void main() {
  for (final (name, show, icon, color) in [
    (
      'error',
      (BuildContext context) =>
          ISpectToaster.showErrorToast(context, title: 'title'),
      Icons.error_rounded,
      JsonColors.statusError,
    ),
    (
      'success',
      (BuildContext context) =>
          ISpectToaster.showSuccessToast(context, title: 'title'),
      Icons.check_circle_rounded,
      JsonColors.statusSuccess,
    ),
    (
      'copied',
      (BuildContext context) =>
          ISpectToaster.showCopiedToast(context, value: 'x', title: 'title'),
      Icons.check_circle_rounded,
      JsonColors.statusSuccess,
    ),
  ]) {
    testWidgets('the $name toast tells its outcome with an icon on the shared '
        'dark surface', (tester) async {
      await tester.pumpWidget(appShell(const SizedBox.expand()));
      await show(tester.element(find.byType(SizedBox).first));
      await tester.pumpAndSettle();

      expect(find.text('title'), findsOneWidget);
      expect(tester.widget<Icon>(find.byIcon(icon)).color, color);
      expect(
        tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
        ISpectConstants.toastBackgroundColor,
      );
    });
  }
}
