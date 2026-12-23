import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/error_summary_service.dart';

import '../../helpers/http_logs.dart';

const _loadCart = '#0      CartApi.load (package:app/cart/cart_api.dart:42:7)';
const _openCart =
    '#1      CartScreen.open (package:app/cart/cart_screen.dart:18:3)';
const _openOrders =
    '#1      OrdersScreen.open (package:app/orders/orders_screen.dart:9:3)';

void main() {
  final start = DateTime(2026, 1, 1, 12);
  late ErrorSummaryService service;

  setUp(() => service = ErrorSummaryService());

  ISpectLogData failure(
    String text, {
    List<String>? stack,
    int seconds = 0,
    String? id,
  }) => ISpectLogException(
    _Failure(text),
    id: id,
    stackTrace: stack == null
        ? null
        : StackTrace.fromString('${stack.join('\n')}\n'),
    time: start.add(Duration(seconds: seconds)),
  );

  ISpectLogData message(
    String text, {
    LogLevel level = LogLevel.error,
    int seconds = 0,
  }) => ISpectLogData(
    text,
    key: level == LogLevel.error
        ? ISpectLogType.error.key
        : ISpectLogType.info.key,
    logLevel: level,
    time: start.add(Duration(seconds: seconds)),
  );

  Iterable<int> counts(List<ISpectLogData> logs) =>
      service.summarize(logs).map((group) => group.count);

  group('exceptions', () {
    test('with one type and place are one error whatever the text says', () {
      final groups = service.summarize([
        failure('StateError: no item 7', stack: [_loadCart, _openCart]),
        failure('StateError: cart is empty', stack: [_loadCart, _openCart]),
      ]);

      expect(groups.single.count, 2);
      expect(groups.single.location, 'CartApi.load · cart_api.dart:42');
    });

    test('of different types in one place are different errors', () {
      expect(
        counts([
          failure('StateError: x', stack: [_loadCart]),
          failure('FormatException: x', stack: [_loadCart]),
        ]),
        [1, 1],
      );
    });

    test('reached from different screens are different errors', () {
      expect(
        counts([
          failure('StateError: x', stack: [_loadCart, _openCart]),
          failure('StateError: x', stack: [_loadCart, _openOrders]),
        ]),
        [1, 1],
      );
    });

    test('point at the app code rather than the SDK code that threw', () {
      final groups = service.summarize([
        failure(
          'RangeError (length): Invalid value',
          stack: [
            '#0      List.[] (dart:core-patch/growable_array.dart:264:36)',
            '#1      State.build (package:flutter/src/widgets/framework.dart:1:1)',
            _loadCart,
          ],
        ),
      ]);

      expect(groups.single.location, 'CartApi.load · cart_api.dart:42');
    });

    test('that never left the SDK are grouped by its frames', () {
      const layout =
          '#0      RenderFlex.layout (package:flutter/src/rendering/flex.dart:9:1)';
      const paint =
          '#0      RenderFlex.paint (package:flutter/src/rendering/flex.dart:99:1)';

      expect(
        counts([
          failure('Overflow: 12 px', stack: [layout]),
          failure('Overflow: 40 px', stack: [layout]),
          failure('Overflow: 40 px', stack: [paint]),
        ]),
        [2, 1],
      );
    });

    test('from an obfuscated build ignore the load address', () {
      String frame(String abs) =>
          '    #00 abs $abs virt 00000000001b2c3d _kDartIsolateSnapshotInstructions+0x1b4';

      expect(
        counts([
          failure('a: x', stack: ['*** ***', frame('0000007b1c2d3e4f')]),
          failure('a: x', stack: ['*** ***', frame('0000006a9f8e7d6c')]),
        ]),
        [2],
      );
    });

    test('from a web build are grouped by their frames', () {
      expect(
        counts([
          failure('a: x', stack: ['package:app/cart.dart 42:7  load']),
          failure('a: y', stack: ['package:app/cart.dart 42:7  load']),
          failure('a: y', stack: ['package:app/cart.dart 50:7  save']),
        ]),
        [2, 1],
      );
    });
  });

  group('errors without a stack', () {
    test('that differ only in ids and numbers are one error', () {
      expect(
        counts([
          message('Order 4821 failed for 3f2504e0-4f89-41d3-9a0c-0305e82c3301'),
          message('Order 77 failed for 9b2e61aa-0c1d-4c3f-8f11-7d2f0c5a1b22'),
          message('Upload a1b2c3d4 failed'),
          message('Upload 9f8e7d6c failed'),
        ]),
        [2, 2],
      );
    });

    test('with different wording are different errors', () {
      expect(counts([message('No network'), message('No access')]), [1, 1]);
    });
  });

  group('failed traces', () {
    List<ErrorGroup> summarize(List<({String target, Object error})> failures) {
      final logger = ISpectLogger(
        options: ISpectLoggerOptions(useConsoleLogs: false),
      );
      for (final (:target, :error) in failures) {
        logger.trace(
          category: dbCategory,
          source: 'sqlite',
          operation: 'insert',
          target: target,
          success: false,
          error: error,
        );
      }
      expect(logger.history, hasLength(failures.length));
      return service.summarize(logger.history);
    }

    test('are told apart by what failed and named after it', () {
      final groups = summarize([
        (target: 'users', error: const _Failure('disk is full')),
        (target: 'users', error: StateError('database is locked')),
        (target: 'users', error: 'no such table'),
      ]);

      expect(
        groups.map((group) => group.title),
        unorderedEquals([
          'disk is full',
          'Bad state: database is locked',
          'no such table',
        ]),
      );
      expect(groups.map((group) => group.location).toSet(), {'insert users'});
    });

    test('with one text are one error per operation, whatever its ids', () {
      ({String target, Object error}) timeout(String target) =>
          (target: target, error: const _Failure('timeout'));

      expect(
        summarize([
          timeout('orders/4821'),
          timeout('orders/77'),
          timeout('users'),
        ]).map((group) => group.count),
        [2, 1],
      );
    });

    test('thrown in one place are told apart by their type', () {
      ISpectLogData trace(String error) => ISpectLogData(
        'insert users',
        key: ISpectLogType.dbError.key,
        logLevel: LogLevel.error,
        stackTrace: StackTrace.fromString('$_loadCart\n'),
        additionalData: {
          TraceKeys.category: dbCategory.id,
          TraceKeys.error: error,
        },
      );

      final groups = service.summarize([
        trace('FormatException: a'),
        trace('FormatException: b'),
        trace('Bad state: c'),
      ]);

      expect(groups.map((group) => group.count), [2, 1]);
      expect(groups.first.title, 'FormatException: b');
      expect(groups.first.location, 'CartApi.load · cart_api.dart:42');
    });
  });

  group('failed requests', () {
    List<ISpectLogData> request(
      String id,
      String path, {
      String method = 'GET',
      int statusCode = 500,
    }) => httpLogs(
      id,
      method: method,
      url: 'https://api.example.com$path',
      statusCode: statusCode,
    );

    test('to one endpoint count once each and drop ids and queries', () {
      final groups = service.summarize([
        ...request('1', '/v1/orders/4821?page=1'),
        ...request('2', '/v1/orders/77?page=2'),
        ...request('3', '/v1/orders/INV-2024-001'),
        ...request('4', '/v1/orders/3f2504e0-4f89-41d3-9a0c-0305e82c3301'),
      ]);

      expect(groups.single.count, 4);
      expect(groups.single.title, 'GET /v1/orders/{id}');
      expect(groups.single.location, '500 · api.example.com');
      expect(groups.single.latest.request?.id, startsWith('REQUEST-'));
    });

    test('differ by method, path, version and status', () {
      expect(
        counts([
          ...request('1', '/v1/orders'),
          ...request('2', '/v2/orders'),
          ...request('3', '/v1/cart'),
          ...request('4', '/v1/orders', method: 'POST'),
          ...request('5', '/v1/orders', statusCode: 404),
        ]),
        [1, 1, 1, 1, 1],
      );
    });

    test('are found when the log has no correlation id', () {
      final log = ISpectLogData(
        'GET https://api.example.com/v1/orders/5',
        key: ISpectLogType.httpError.key,
        logLevel: LogLevel.error,
        additionalData: const {
          'method': 'GET',
          'url': 'https://api.example.com/v1/orders/5',
          'statusCode': 503,
        },
      );

      final group = service.summarize([log]).single;

      expect(group.title, 'GET /v1/orders/{id}');
      expect(group.location, '503 · api.example.com');
      expect(group.latest.request, isNull);
    });

    test('leave successful ones out', () {
      expect(service.summarize(request('1', '/v1', statusCode: 200)), isEmpty);
    });
  });

  test('logs that are not errors are left out', () {
    expect(service.summarize([message('Hi', level: LogLevel.info)]), isEmpty);
  });

  test('occurrences run from the oldest to the latest in any log order', () {
    final group = service.summarize([
      failure('a: second', stack: [_loadCart], seconds: 5, id: 'b'),
      failure('a: third', stack: [_loadCart], seconds: 9, id: 'c'),
      failure('a: first', stack: [_loadCart], seconds: 1, id: 'a'),
    ]).single;

    expect(group.occurrences.map((o) => o.log.id), ['a', 'b', 'c']);
    expect(group.first.time, start.add(const Duration(seconds: 1)));
    expect(group.title, 'a: third');
  });

  test('the most frequent error leads, then the most recent one', () {
    final groups = service.summarize([
      message('rare old', seconds: 1),
      message('frequent', seconds: 2),
      message('frequent', seconds: 3),
      message('rare new', seconds: 4),
    ]);

    expect(groups.map((g) => g.title), ['frequent', 'rare new', 'rare old']);
  });

  test('an imported session gives the same errors as the live one', () {
    final live = [
      failure('StateError: 1', stack: [_loadCart]),
      failure('StateError: 2', stack: [_loadCart]),
      failure('FormatException: 2', stack: [_loadCart]),
    ];
    final imported = [
      for (final log in live) ISpectLogDataJsonUtils.fromJson(log.toJson()),
    ];

    expect(
      ErrorSummaryService().summarize(imported).map((g) => (g.id, g.count)),
      service.summarize(live).map((g) => (g.id, g.count)),
    );
  });
}

final class _Failure implements Exception {
  const _Failure(this.text);

  final String text;

  @override
  String toString() => text;
}
