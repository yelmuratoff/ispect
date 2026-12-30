import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/log_card.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_badges.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_card.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_desktop_row.dart';
import 'package:ispectify/ispectify.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helpers/http_logs.dart';
import '../../../../../helpers/pump_ispect.dart';

// find.byTooltip reads the message of a semantics-excluded tooltip only from
// the framework Tooltip, so it never matches the material_ui Tooltip.
Finder _byTooltipMessage(String message) => find.byWidgetPredicate(
  (widget) => widget is Tooltip && widget.message == message,
);

final class _CountingRedactionService extends RedactionService {
  int structuredExportCalls = 0;

  @override
  Object? redactForExport(
    Object? data, {
    Set<String>? ignoredValues,
    Set<String>? ignoredKeys,
    DiagnosticResourceLimits resourceLimits = DiagnosticResourceLimits.balanced,
  }) {
    if (data is Map<Object?, Object?>) structuredExportCalls++;
    return super.redactForExport(
      data,
      ignoredValues: ignoredValues,
      ignoredKeys: ignoredKeys,
      resourceLimits: resourceLimits,
    );
  }
}

void main() {
  tearDown(ISpectRedaction.reset);

  Future<void> expectHoveredRowFits(
    WidgetTester tester,
    NetworkTransaction Function(String id) request,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.reset);
    final repeats = RepeatedRequests([
      for (var i = 0; i < 120; i++) request('$i'),
    ]);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(1190, 790));
    for (final (folded, scale) in const [
      (true, 1.0),
      (true, 2.0),
      (false, 1.0),
      (false, 2.0),
    ]) {
      for (var width = scale > 1 ? 520.0 : 440.0; width <= 1200; width += 20) {
        await tester.pumpWidget(
          appShell(
            ISpectThemeScope(
              child: MediaQuery(
                data: MediaQueryData(
                  size: const Size(1200, 800),
                  textScaler: TextScaler.linear(scale),
                ),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: width,
                    child: NetworkTransactionCard(
                      key: ValueKey((folded, scale, width)),
                      transaction: repeats.latest,
                      repeats: folded ? repeats : null,
                      onShowRepeats: () {},
                      onOpenRequestDetail: () {},
                      onOpenResponseDetail: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await mouse.moveTo(
          tester.getCenter(find.byType(NetworkTransactionDesktopRow)),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '$width at $scale, folded: $folded',
        );
        await mouse.moveTo(const Offset(1190, 790));
      }
    }
  }

  testWidgets('a hovered request fits every desktop width', (tester) async {
    await expectHoveredRowFits(tester, (id) {
      final [request, response] = httpLogs(id, durationMs: 9);
      return NetworkTransaction(
        requestId: id,
        request: request,
        response: response,
      );
    });
  });

  testWidgets('a hovered long gRPC status fits every desktop width', (
    tester,
  ) async {
    final logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    addTearDown(logger.dispose);
    await expectHoveredRowFits(tester, (id) {
      logger.clearHistory();
      for (final isError in [false, true]) {
        logger.trace(
          category: grpcCategory,
          source: 'grpc',
          operation: 'Say',
          target: 'echo.Echo/Say',
          logKey: isError
              ? ISpectLogType.grpcError.key
              : ISpectLogType.grpcRequest.key,
          success: !isError,
          error: isError ? 'exhausted' : null,
          duration: isError ? const Duration(milliseconds: 1500) : null,
          correlationId: id,
          meta: {
            'requestId': id,
            'kind': 'unary',
            if (isError) 'grpcStatus': 'RESOURCE_EXHAUSTED',
          },
        );
      }
      final [request, error] = logger.history;
      return NetworkTransaction(requestId: id, request: request, error: error);
    });
  });

  testWidgets('an ungrouped slow gRPC error stacks its status at 360', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    final logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    addTearDown(logger.dispose);
    logger.trace(
      category: grpcCategory,
      source: 'grpc',
      operation: 'Say',
      target: 'echo.Echo/Say',
      logKey: ISpectLogType.grpcError.key,
      success: false,
      error: 'exhausted',
      duration: const Duration(milliseconds: 1500),
      config: const ISpectTraceConfig(
        slowThreshold: Duration(milliseconds: 500),
      ),
      meta: {'grpcStatus': 'RESOURCE_EXHAUSTED'},
    );

    await tester.pumpWidget(
      appShell(
        ISpectThemeScope(
          child: SingleChildScrollView(
            child: LogCard(
              icon: Icons.error_outline,
              color: Colors.red,
              data: logger.history.single,
              index: 0,
              isExpanded: false,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('RESOURCE_EXHAUSTED')).dx,
      lessThan(120),
    );
  });

  for (final variant in [
    (width: 1200.0, textScale: 1.0),
    (width: 1200.0, textScale: 2.0),
    (width: 600.0, textScale: 1.0),
  ]) {
    testWidgets(
      'desktop hover keeps row height at ${variant.width}px and ${variant.textScale}x text',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1200, 800);
        addTearDown(tester.view.reset);
        String? openedDetail;
        final transaction = NetworkTransaction(
          requestId: 'request-1',
          request: ISpectLogData(
            'GET /users',
            key: ISpectLogType.httpRequest.key,
            additionalData: const {
              TraceKeys.operation: 'GET',
              TraceKeys.target: 'https://api.example.com/users',
            },
          ),
          response: ISpectLogData(
            'OK',
            key: ISpectLogType.httpResponse.key,
            additionalData: const {
              TraceKeys.meta: {
                NetworkJsonKeys.statusCode: 200,
                TraceKeys.durationMs: 301,
              },
            },
          ),
        );
        await tester.pumpWidget(
          appShell(
            ISpectThemeScope(
              child: MediaQuery(
                data: MediaQueryData(
                  size: const Size(1200, 800),
                  textScaler: TextScaler.linear(variant.textScale),
                ),
                child: SizedBox(
                  width: variant.width,
                  child: Column(
                    children: [
                      NetworkTransactionCard(
                        transaction: transaction,
                        onOpenRequestDetail: () => openedDetail = 'request',
                        onOpenResponseDetail: () => openedDetail = 'response',
                      ),
                      const SizedBox(key: Key('next-row'), height: 32),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final row = find.byType(NetworkTransactionDesktopRow);
        final initialHeight = tester.getSize(row).height;
        if (variant.textScale == 1) {
          expect(initialHeight, lessThan(kMinInteractiveDimension));
        }
        final nextRowPosition = tester.getTopLeft(
          find.byKey(const Key('next-row')),
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: const Offset(1100, 790));
        await mouse.moveTo(tester.getCenter(find.text('/users')));
        await tester.pumpAndSettle();

        expect(tester.getSize(row).height, initialHeight);
        expect(
          tester.getTopLeft(find.byKey(const Key('next-row'))),
          nextRowPosition,
        );
        expect(find.byType(DetailChip), findsNWidgets(2));
        for (final entry in {
          'Request': 'request',
          'Response': 'response',
        }.entries) {
          final action = find.byWidgetPredicate(
            (widget) => widget is DetailChip && widget.label == entry.key,
          );
          await mouse.moveTo(tester.getCenter(action));
          await mouse.down(tester.getCenter(action));
          await mouse.up();
          await tester.pumpAndSettle();
          expect(openedDetail, entry.value);
        }
        await mouse.moveTo(const Offset(1100, 790));
        await tester.pumpAndSettle();
        expect(find.byType(DetailChip), findsNothing);
        expect(tester.getSize(row).height, initialHeight);
        expect(
          tester.getTopLeft(find.byKey(const Key('next-row'))),
          nextRowPosition,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'mobile disclosure is accessible and keyboard operable at large text scale',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 800);
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      try {
        var detailOpened = false;
        final transaction = NetworkTransaction(
          requestId: 'request-1',
          request: ISpectLogData(
            'GET /users',
            key: ISpectLogType.httpRequest.key,
            additionalData: const {
              TraceKeys.category: TraceCategoryIds.network,
              TraceKeys.operation: 'GET',
              TraceKeys.target: 'https://api.example.com/users',
            },
          ),
        );
        await tester.pumpWidget(
          appShell(
            ISpectThemeScope(
              child: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 800),
                  textScaler: TextScaler.linear(2),
                ),
                child: NetworkTransactionCard(
                  transaction: transaction,
                  onOpenRequestDetail: () => detailOpened = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));

        final disclosure = _byTooltipMessage('Expand logs');
        expect(tester.getSize(disclosure), const Size(48, 48));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(_byTooltipMessage('Collapse logs'), findsOneWidget);
        expect(detailOpened, isFalse);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(_byTooltipMessage('Expand logs'), findsOneWidget);
        expect(detailOpened, isFalse);
      } finally {
        semantics.dispose();
      }
    },
  );

  for (final variant in <({String name, Size size})>[
    (name: 'mobile', size: const Size(400, 800)),
    (name: 'desktop', size: const Size(1200, 800)),
  ]) {
    for (final outcome in ['response', 'error', 'pending']) {
      testWidgets(
        '${variant.name} grouped $outcome opens Actions on long press',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = variant.size;
          addTearDown(tester.view.reset);
          var tapped = false;
          String? openedDetail;
          final transaction = NetworkTransaction(
            requestId: 'request-1',
            request: ISpectLogData(
              'GET /users',
              key: ISpectLogType.httpRequest.key,
              additionalData: const {
                TraceKeys.category: TraceCategoryIds.network,
                TraceKeys.operation: 'GET',
                TraceKeys.target: 'https://api.example.com/users',
              },
            ),
            response: outcome == 'response'
                ? ISpectLogData('OK', key: ISpectLogType.httpResponse.key)
                : null,
            error: outcome == 'error'
                ? ISpectLogData('Failed', key: ISpectLogType.httpError.key)
                : null,
          );
          await tester.pumpWidget(
            appShell(
              NetworkTransactionCard(
                transaction: transaction,
                onTap: () => tapped = true,
                onOpenRequestDetail: () => openedDetail = 'request',
                onOpenResponseDetail: outcome == 'pending'
                    ? null
                    : () => openedDetail = outcome,
              ),
            ),
          );
          await tester.longPress(find.text('/users'));
          await tester.pumpAndSettle();

          expect(find.byIcon(Icons.content_copy_rounded), findsOneWidget);
          expect(find.byIcon(Icons.share_rounded), findsOneWidget);
          expect(find.text('HTTP Request'), findsOneWidget);
          expect(tapped, isFalse);
          expect(openedDetail, isNull);
          expect(_byTooltipMessage('Collapse logs'), findsNothing);

          if (outcome != 'pending') {
            await tester.tap(find.byIcon(Icons.share_rounded));
            await tester.pumpAndSettle();
            expect(find.text('Request'), findsOneWidget);
            expect(find.text('Response'), findsOneWidget);
            Navigator.of(
              tester.element(find.byType(NetworkTransactionCard)),
            ).pop();
            await tester.pumpAndSettle();
            await tester.longPress(find.text('/users'));
            await tester.pumpAndSettle();
          }

          await tester.tap(find.byIcon(Icons.open_in_full_rounded));
          await tester.pumpAndSettle();
          expect(openedDetail, outcome == 'pending' ? 'request' : outcome);
          expect(find.byIcon(Icons.content_copy_rounded), findsNothing);
          expect(tapped, isFalse);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('${variant.name} grouped card shows a redacted query URL', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = variant.size;
      addTearDown(tester.view.reset);
      await tester.binding.setSurfaceSize(variant.size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final request = ISpectLogData(
        '→ GET https://api.example.com/users',
        key: ISpectLogType.httpRequest.key,
        additionalData: const {
          TraceKeys.category: TraceCategoryIds.network,
          TraceKeys.operation: 'GET',
          TraceKeys.target: 'https://api.example.com/users',
          TraceKeys.meta: {
            NetworkJsonKeys.requestData: {
              NetworkJsonKeys.method: 'GET',
              NetworkJsonKeys.queryParameters: {
                'page': 2,
                'token': defaultPlaceholder,
              },
            },
          },
        },
      );
      final transaction = NetworkTransaction(
        requestId: 'request-1',
        request: request,
      );

      await tester.pumpWidget(
        appShell(
          NetworkTransactionCard(transaction: transaction, compactUrl: false),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining(
          'https://api.example.com/users?page=2&token=$defaultPlaceholder',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('secret'), findsNothing);
    });

    testWidgets(
      '${variant.name} grouped card honours the relative time setting',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = variant.size;
        addTearDown(tester.view.reset);
        await tester.binding.setSurfaceSize(variant.size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final transaction = NetworkTransaction(
          requestId: 'request-1',
          request: ISpectLogData(
            '→ GET https://api.example.com/users',
            key: ISpectLogType.httpRequest.key,
            time: DateTime.now().subtract(const Duration(minutes: 12)),
            additionalData: const {
              TraceKeys.category: TraceCategoryIds.network,
              TraceKeys.operation: 'GET',
              TraceKeys.target: 'https://api.example.com/users',
            },
          ),
        );

        await tester.pumpWidget(
          appShell(NetworkTransactionCard(transaction: transaction)),
        );
        await tester.pumpAndSettle();
        expect(find.text('12 min ago'), findsNothing);

        await tester.pumpWidget(
          appShell(
            NetworkTransactionCard(
              transaction: transaction,
              useRelativeTime: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('12 min ago'), findsOneWidget);
      },
    );

    testWidgets('${variant.name} grouped card does not re-redact its payload', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = variant.size;
      addTearDown(tester.view.reset);
      await tester.binding.setSurfaceSize(variant.size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final redactor = _CountingRedactionService();
      ISpectRedaction.configure(service: redactor);
      final transaction = NetworkTransaction(
        requestId: 'request-1',
        request: ISpectLogData(
          '→ GET https://api.example.com/users',
          key: ISpectLogType.httpRequest.key,
          additionalData: const {
            TraceKeys.category: TraceCategoryIds.network,
            TraceKeys.operation: 'GET',
            TraceKeys.target: 'https://api.example.com/users',
            TraceKeys.meta: {
              NetworkJsonKeys.requestData: {
                NetworkJsonKeys.queryParameters: {'token': defaultPlaceholder},
                NetworkJsonKeys.headers: {'Authorization': defaultPlaceholder},
              },
            },
          },
        ),
      );

      await tester.pumpWidget(
        appShell(
          NetworkTransactionCard(transaction: transaction, compactUrl: false),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(InkWell).first);
      await tester.pumpAndSettle();

      expect(redactor.structuredExportCalls, 0);
    });

    testWidgets('${variant.name} grouped card uses a Material ripple on tap', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = variant.size;
      addTearDown(tester.view.reset);
      await tester.binding.setSurfaceSize(variant.size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var tapCount = 0;
      final transaction = NetworkTransaction(
        requestId: 'request-1',
        request: ISpectLogData(
          '→ GET https://api.example.com/users',
          key: ISpectLogType.httpRequest.key,
          additionalData: const {
            TraceKeys.category: TraceCategoryIds.network,
            TraceKeys.operation: 'GET',
            TraceKeys.target: 'https://api.example.com/users',
          },
        ),
      );

      await tester.pumpWidget(
        appShell(
          NetworkTransactionCard(
            transaction: transaction,
            onTap: () => tapCount++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byType(NetworkTransactionDesktopRow),
        variant.name == 'desktop' ? findsOneWidget : findsNothing,
      );
      final card = find.byType(NetworkTransactionCard);
      final ripple = find.ancestor(
        of: find.text('/users'),
        matching: find.byType(InkWell),
      );
      expect(ripple, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.byType(Material)),
        findsWidgets,
      );

      await tester.tap(ripple);
      await tester.pumpAndSettle();

      expect(tapCount, 1);
    });
  }

  testWidgets(
    'a grouped card shows its time with milliseconds like a log card',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(390, 800);
      addTearDown(tester.view.reset);
      final transaction = NetworkTransaction(
        requestId: 'request-1',
        request: ISpectLogData(
          'GET /todos/1',
          key: ISpectLogType.httpRequest.key,
          time: DateTime(2026, 11, 1, 11, 45, 0, 123),
          additionalData: const {
            TraceKeys.operation: 'GET',
            TraceKeys.target: 'https://api.example.com/todos/1',
          },
        ),
      );

      await tester.pumpWidget(
        appShell(
          ISpectThemeScope(
            child: NetworkTransactionCard(transaction: transaction),
          ),
        ),
      );

      expect(find.text('11:45:00.123'), findsOneWidget);
    },
  );

  for (final width in const [400.0, 1200.0]) {
    for (final (statusCode, outcome, status) in const [
      (200, 'response', '200'),
      (500, 'response', '500'),
      (null, 'error', 'Failed'),
      (null, 'pending', 'Pending'),
    ]) {
      testWidgets('a request at ${width.toInt()} px is announced as $status', (
        tester,
      ) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        final semantics = tester.ensureSemantics();
        const url = 'https://api.example.com/users';
        final logs = httpLogs('1', url: url, statusCode: statusCode ?? 200);
        final transaction = NetworkTransaction(
          requestId: 'request-1',
          request: logs.first,
          response: statusCode != null && statusCode < 400 ? logs.last : null,
          error: statusCode != null && statusCode >= 400
              ? logs.last
              : outcome == 'error'
              ? ISpectLogData('offline', key: ISpectLogType.httpError.key)
              : null,
        );

        await tester.pumpWidget(
          appShell(
            ISpectThemeScope(
              child: NetworkTransactionCard(transaction: transaction),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.bySemanticsLabel('GET $url - $status'), findsOneWidget);
        semantics.dispose();
      });
    }
  }

  testWidgets('a grouped card opens its actions from a menu button', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    final transaction = NetworkTransaction(
      requestId: 'request-1',
      request: ISpectLogData(
        'GET /todos/1',
        key: ISpectLogType.httpRequest.key,
        additionalData: const {
          TraceKeys.operation: 'GET',
          TraceKeys.target: 'https://api.example.com/todos/1',
        },
      ),
    );
    await tester.pumpWidget(
      appShell(
        ISpectThemeScope(
          child: NetworkTransactionCard(transaction: transaction),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();

    expect(find.text('HTTP Request'), findsOneWidget);
  });
}
