import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_badges.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_helpers.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/pump_ispect.dart';

void main() {
  group('transactionMethodColor', () {
    Color colorOf(
      String method, {
      Brightness brightness = Brightness.light,
      String category = TraceCategoryIds.network,
    }) => transactionMethodColor(
      NetworkTransaction(
        requestId: 'a',
        request: ISpectLogData(
          'request',
          key: ISpectLogType.httpRequest.key,
          additionalData: {
            TraceKeys.category: category,
            TraceKeys.operation: method,
          },
        ),
      ),
      brightness,
    );

    test('follows the method and the theme in any case', () {
      for (final brightness in Brightness.values) {
        for (final method in ['GET', 'POST', 'PUT', 'DELETE']) {
          final color = JsonColors.methodColorFor(method, brightness);
          expect(colorOf(method, brightness: brightness), color);
          expect(colorOf(method.toLowerCase(), brightness: brightness), color);
        }
      }
    });

    test('is the color of the status for an unknown method', () {
      expect(colorOf('fetch'), JsonColors.statusWarning);
    });

    test('tells gRPC calls apart', () {
      expect(
        colorOf('Say', category: TraceCategoryIds.grpc),
        JsonColors.grpcColorFor(Brightness.light),
      );
    });
  });

  testWidgets('transaction action controls use visible Material ripples', (
    tester,
  ) async {
    await tester.pumpWidget(
      appShell(
        Row(
          children: [
            DetailChip(label: 'Request', color: Colors.green, onTap: () {}),
            SmallActionIcon(
              icon: Icons.share_rounded,
              color: Colors.green,
              tooltip: 'Share',
              onPressed: () {},
            ),
          ],
        ),
      ),
    );

    for (final control in [
      find.byType(DetailChip),
      find.byType(SmallActionIcon),
    ]) {
      expect(
        find.descendant(of: control, matching: find.byType(Material)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: control, matching: find.byType(InkWell)),
        findsOneWidget,
      );
    }
  });

  testWidgets('detail chip confines its ripple to the visual surface', (
    tester,
  ) async {
    await tester.pumpWidget(
      appShell(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            height: kMinInteractiveDimension,
            child: DetailChip(
              label: 'Request',
              color: Colors.green,
              onTap: () {},
            ),
          ),
        ),
      ),
    );

    final control = find.byType(DetailChip);
    final inkWellFinder = find.descendant(
      of: control,
      matching: find.byType(InkWell),
    );
    final surfaceFinder = find.descendant(
      of: control,
      matching: find.byType(Ink),
    );
    final inkWell = tester.widget<InkWell>(inkWellFinder);
    final tapSize = tester.getSize(inkWellFinder);
    final surfaceSize = tester.getSize(surfaceFinder);
    final clipBounds = inkWell.customBorder!
        .getOuterPath(Offset.zero & tapSize)
        .getBounds();

    expect(clipBounds.size, within<Size>(distance: 0.1, from: surfaceSize));
    expect(
      clipBounds.center,
      within<Offset>(distance: 0.1, from: (Offset.zero & tapSize).center),
    );
  });
}
