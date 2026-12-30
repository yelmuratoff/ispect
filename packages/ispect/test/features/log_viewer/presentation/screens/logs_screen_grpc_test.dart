import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/logs_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_card.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/timeline/network_timeline_view.dart';
import 'package:material_ui/material_ui.dart';

const _sizes = [Size(360, 800), Size(1280, 900)];
const _status = 'PERMISSION_DENIED';

void main() {
  final l10n = ISpectGeneratedLocalizationEn();
  late ISpectLogger logger;
  late ISpectViewController controller;

  setUp(() {
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    ISpect.initialize(logger);
    addTearDown(ISpect.dispose);
    logger.clearHistory();
    controller = ISpectViewController();
    addTearDown(controller.dispose);
    for (final (type, isError) in [
      (ISpectLogType.grpcRequest, false),
      (ISpectLogType.grpcError, true),
    ]) {
      logger.trace(
        category: grpcCategory,
        source: 'grpc',
        operation: 'Say',
        target: 'echo.Echo/Say',
        logKey: type.key,
        success: !isError,
        error: isError ? 'no access' : null,
        duration: isError ? const Duration(milliseconds: 100) : null,
        correlationId: 'a',
        meta: {
          'requestId': 'a',
          'kind': 'unary',
          if (isError) 'grpcStatus': _status else 'data': {'value': 'hello'},
        },
      );
    }
  });

  Future<void> pumpScreen(
    WidgetTester tester,
    Size size, {
    double textScale = 2,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const options = ISpectOptions();
    await tester.pumpWidget(
      ISpectScopeController(
        model: ISpectScopeModel(isISpectEnabled: true, options: options),
        child: MaterialApp(
          localizationsDelegates: ISpectLocalization.localizationDelegates,
          supportedLocales: ISpectLocalization.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: LogsScreen(options: options, controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final size in _sizes) {
    testWidgets('a gRPC card names its status at ${size.width}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpScreen(tester, size);

      expect(find.byType(NetworkTransactionCard), findsOneWidget);
      expect(find.text(_status), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('gRPC echo.Echo/Say - $_status')),
        findsOneWidget,
      );
      expect(find.byTooltip(l10n.copyAsCurl), findsNothing);
      expect(find.byTooltip(l10n.composerEditAndResend), findsNothing);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });

    testWidgets('a gRPC timeline row names its status at ${size.width}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpScreen(tester, size);

      await tester.tap(find.byTooltip(l10n.logsViewCurrent(l10n.logsViewList)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.logsViewTimeline));
      await tester.pumpAndSettle();

      expect(find.byType(NetworkTimelineRow), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('gRPC.*echo.Echo/Say.*$_status')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }

  for (final textScale in [1.0, 2.0]) {
    testWidgets('a selected gRPC row fits beside details at $textScale', (
      tester,
    ) async {
      await pumpScreen(tester, _sizes.last, textScale: textScale);

      await tester.tap(find.byType(NetworkTransactionCard));
      await tester.pumpAndSettle();
      expect(controller.activeData?.id, logger.history.last.id);
      controller.openLogDetail(logger.history.last);
      await tester.pumpAndSettle();

      expect(find.byType(LogDetailView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a gRPC row offers no cURL, replay or mock', (tester) async {
    await pumpScreen(tester, _sizes.last);

    await tester.longPress(find.byType(NetworkTransactionCard));
    await tester.pumpAndSettle();

    expect(find.text(l10n.copyAsCurl), findsNothing);
    expect(find.text(l10n.composerEditAndResend), findsNothing);
    expect(find.text(l10n.networkRuleMock), findsNothing);
  });
}
