import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect_example/src/demo/checkout_page.dart';
import 'package:ispect_example/src/demo/demo_app_tools.dart';
import 'package:material_ui/material_ui.dart';

final class _StatusAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      ResponseBody.fromString('', int.parse(options.uri.pathSegments.last));

  @override
  void close({bool force = false}) {}
}

void main() {
  late DemoSettings settings;
  late Dio dio;

  setUp(() {
    ISpect.initialize(
      ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false)),
    );
    settings = DemoSettings();
    dio = Dio(BaseOptions(baseUrl: 'https://example.com'))
      ..httpClientAdapter = _StatusAdapter();
  });

  tearDown(() async {
    dio.close();
    settings.dispose();
    await ISpect.dispose();
  });

  Future<void> pay(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(home: CheckoutPage(dio: dio, settings: settings)),
    );
    await tester.tap(find.byKey(const ValueKey('checkout-pay')));
    await tester.pumpAndSettle();
  }

  testWidgets('a failed payment is shown and logged', (tester) async {
    await pay(tester);

    expect(find.textContaining('did not go through'), findsOneWidget);
    expect(
      ISpect.logger.history.where((log) => log.message == 'Payment failed'),
      hasLength(1),
    );
  });

  testWidgets('the payment goes through when a tester turns the bug off',
      (tester) async {
    final control = settings.controls
        .whereType<ISpectToggleControl>()
        .firstWhere((control) => control.id == 'payment-fails');
    await control.write(false);

    await pay(tester);

    expect(find.text('Paid. Thank you!'), findsOneWidget);
  });
}
