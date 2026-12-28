import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

void main() {
  late ISpectLogger logger;

  setUp(() {
    ISpectRedaction.reset();
    logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    addTearDown(logger.dispose);
  });

  Object? metaOf(ISpectLogData log) => log.additionalData?[TraceKeys.meta];

  test('both keys are built-in info types of the user category', () {
    expect(ISpectLogType.userAction.key, 'user-action');
    expect(ISpectLogType.appLifecycle.key, 'app-lifecycle');
    for (final type in [
      ISpectLogType.userAction,
      ISpectLogType.appLifecycle,
    ]) {
      expect(ISpectLogType.builtIn, contains(type));
      expect(type.category, TraceCategoryIds.user);
      expect(type.level, LogLevel.info);
      expect(type.isError, isFalse);
    }
    expect(TraceCategoryIds.builtIn, contains(TraceCategoryIds.user));
  });

  test('a tap stores the widget, the identifier and the route', () {
    final time = DateTime(2026, 1, 1, 9, 41, 7);

    logger.userAction(
      widget: 'FilledButton',
      elementId: 'checkout_button',
      route: '/cart',
      time: time,
    );

    final log = logger.history.single;
    expect(log.key, 'user-action');
    expect(log.time, time);
    expect(log.message, 'Tapped FilledButton [checkout_button]');
    expect(log.additionalData?[TraceKeys.category], TraceCategoryIds.user);
    expect(metaOf(log), {
      'widget': 'FilledButton',
      'element-id': 'checkout_button',
      'route': '/cart',
      'gesture': 'tap',
      'enabled': true,
    });
  });

  test('a long press on a disabled widget says so', () {
    logger
      ..userAction(widget: 'ListTile', gesture: 'long-press')
      ..userAction(widget: 'ListTile', enabled: false);

    expect(logger.history.map((log) => log.message), [
      'Long-pressed ListTile',
      'Tapped ListTile (disabled)',
    ]);
  });

  test('an identifier a developer did not write is dropped', () {
    logger.userAction(widget: 'InkWell', elementId: 'user@example.com');

    final log = logger.history.single;
    expect(log.message, 'Tapped InkWell');
    expect(metaOf(log), isNot(contains('element-id')));
    expect('${log.toJson()}', isNot(contains('example.com')));
  });

  test('lifecycle changes have their own messages', () {
    AppLifecycleChange.values.forEach(logger.appLifecycle);

    expect(logger.history.map((log) => log.key).toSet(), {'app-lifecycle'});
    expect(logger.history.map((log) => log.message), [
      'App went to background',
      'App returned to foreground',
      'Memory pressure',
    ]);
  });

  test('safeElementId keeps only developer identifiers', () {
    expect(safeElementId('checkout_button'), 'checkout_button');
    expect(safeElementId('  tile_5 '), 'tile_5');
    expect(safeElementId('order_4111111111111111'), 'order_{id}');
    for (final raw in [
      null,
      '',
      'user@example.com',
      'Иван Петров',
      'Pay now',
      'a' * 65,
    ]) {
      expect(safeElementId(raw), isNull, reason: '$raw');
    }
  });
}
