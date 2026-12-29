import 'dart:collection';
import 'dart:convert';

import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

final class _CountingList extends ListBase<ISpectLogData> {
  _CountingList(this._logs);

  final List<ISpectLogData> _logs;
  int reads = 0;

  @override
  int get length => _logs.length;

  @override
  set length(int value) => throw UnsupportedError('read only');

  @override
  ISpectLogData operator [](int index) {
    reads++;
    return _logs[index];
  }

  @override
  void operator []=(int index, ISpectLogData value) =>
      throw UnsupportedError('read only');
}

void main() {
  final start = DateTime(2026, 1, 1, 9, 41, 7);

  setUp(ISpectRedaction.reset);

  DateTime at(int seconds) => start.add(Duration(seconds: seconds));

  ISpectLogData route(String message, {int second = 0}) => ISpectLogData(
        message,
        key: ISpectLogType.route.key,
        time: at(second),
      );

  ISpectLogData network(
    String key, {
    String method = 'POST',
    String url = 'https://api.example.com/orders?user=7#top',
    int? status,
    bool success = true,
    Map<String, Object?>? rule,
  }) =>
      ISpectLogData(
        'network',
        key: key,
        time: start,
        additionalData: <String, dynamic>{
          TraceKeys.category: TraceCategoryIds.network,
          TraceKeys.operation: method,
          TraceKeys.target: url,
          TraceKeys.success: success,
          TraceKeys.meta: <String, dynamic>{
            if (status != null) NetworkJsonKeys.statusCode: status,
            if (rule != null) NetworkJsonKeys.networkRule: rule,
          },
        },
      );

  List<String> textsOf(List<ISpectLogData> logs) =>
      [for (final step in SessionSteps.of(logs)) step.text];

  test('route entries become opened and returned steps', () {
    final steps = SessionSteps.of([
      route('Push | /home → /cart (Page)'),
      route('Replace | /cart → /pay (Page)', second: 1),
      route('Pop | /pay → /home (Page)', second: 2),
      route('Push | /home → Unknown (Page)', second: 3),
      route('Remove | /home → /cart (Page)', second: 4),
      route('something else', second: 5),
    ]);

    expect(steps.map((step) => step.text), [
      'Opened /cart',
      'Opened /pay',
      'Returned to /home',
    ]);
    expect(steps.first.kind, SessionStepKind.navigation);
    expect(steps.first.isFailure, isFalse);
  });

  test('routeEntryOf reads the destination', () {
    expect(
      routeEntryOf(route('Pop | /pay → /home (Modal)')),
      (to: '/home', opened: false),
    );
    expect(
      routeEntryOf(route('Push | /home → Unknown (Page)')),
      (to: null, opened: true),
    );
    expect(routeEntryOf(route('Remove | /a → /b (Page)')), isNull);
    expect(routeEntryOf(ISpectLogData('Push | /a → /b')), isNull);
  });

  test('actions and lifecycle changes keep their messages', () {
    final steps = SessionSteps.of([
      ISpectLogData('Tapped InkWell', key: 'user-action', time: at(0)),
      ISpectLogData('Memory pressure', key: 'app-lifecycle', time: at(1)),
    ]);

    expect(steps.map((step) => (step.kind, step.text)), [
      (SessionStepKind.action, 'Tapped InkWell'),
      (SessionStepKind.lifecycle, 'Memory pressure'),
    ]);
  });

  test('a bad end of a launch is a failed lifecycle step', () {
    final log = ISpectLogData(
      'Last launch crashed',
      key: ISpectLogType.launchEnd.key,
      time: at(0),
    );

    final step = SessionSteps.of([log]).single;

    expect(log.isError, isFalse);
    expect(step.kind, SessionStepKind.lifecycle);
    expect(step.text, 'Last launch crashed');
    expect(step.isFailure, isTrue);
  });

  test('changes made by ISpect become steps in order', () {
    final steps = SessionSteps.of([
      ISpectLogData('Tapped InkWell', key: 'user-action', time: at(1)),
      ISpectLogData(
        'ISpect network rule on: Offline',
        key: ISpectLogType.appChange.key,
        time: at(0),
      ),
    ]);

    expect(steps.map((step) => (step.kind, step.text)), [
      (SessionStepKind.change, 'ISpect network rule on: Offline'),
      (SessionStepKind.action, 'Tapped InkWell'),
    ]);
    expect(steps.first.isFailure, isFalse);
    expect(
      SessionStep.tryParse(steps.first.toJson())?.kind,
      SessionStepKind.change,
    );
  });

  test('failed requests show the method, path and status', () {
    final steps = SessionSteps.of([
      network('http-error', status: 500, success: false),
      network('http-error', success: false),
      network('http-response', method: 'GET', status: 404),
      network('http-response', status: 200),
      network('http-request'),
    ]);

    expect(steps.map((step) => step.text), [
      'POST /orders failed (500)',
      'POST /orders failed',
      'GET /orders failed (404)',
    ]);
    expect(steps.every((step) => step.isFailure), isTrue);
    expect(steps.first.kind, SessionStepKind.request);
  });

  test('a failure caused by a rule names it', () {
    final log = network(
      'http-error',
      success: false,
      rule: {'id': '1', 'name': 'Offline', 'action': 'offline'},
    );

    expect(
      textsOf([log]),
      ['POST /orders failed (caused by ISpect rule "Offline")'],
    );
  });

  test('other errors show the exception type or the first line', () {
    final logs = [
      ISpectLogData(
        'ignored',
        logLevel: LogLevel.error,
        exception: const FormatException('bad'),
        time: at(0),
      ),
      ISpectLogData(
        'Payment broke\nsecond line',
        logLevel: LogLevel.error,
        time: at(1),
      ),
      ISpectLogData('word ' * 60, logLevel: LogLevel.error, time: at(2)),
      ISpectLogData('all good', time: at(3)),
    ];

    expect(textsOf(logs), ['FormatException', 'Payment broke', 'word ' * 40]);
  });

  test('traced errors name the type, or the operation and target', () {
    final logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    addTearDown(logger.dispose);
    logger
      ..blocError(
        source: 'bloc',
        target: 'CartBloc',
        error: 'FormatException: bad',
      )
      ..trace(
        category: stateCategory,
        source: 'bloc',
        operation: 'load',
        target: 'CartBloc',
        error: const FormatException('bad'),
      )
      ..blocError(source: 'bloc', target: 'CartBloc', error: 'out of stock')
      ..blocError(
        source: 'bloc',
        target: 'CartBloc',
        error: 'Error loading cart',
      );
    final parsed = [
      for (final line in const LineSplitter().convert(
        LogExporter.toJsonLines(logger.history),
      ))
        ISpectLogDataJsonUtils.fromJson(
          jsonDecode(line) as Map<String, dynamic>,
        ),
    ];
    const expected = [
      'FormatException',
      'FormatException',
      'error CartBloc failed',
      'error CartBloc failed',
    ];

    expect(textsOf(logger.history), expected);
    expect(textsOf(parsed), expected);
  });

  test('every text is redacted and on one line', () {
    final logs = [
      ISpectLogData('failed with password=hunter2', logLevel: LogLevel.error),
      ISpectLogData('Tapped\nInkWell', key: 'user-action'),
    ];

    final texts = textsOf(logs);

    expect(texts.join(), isNot(contains('hunter2')));
    expect(texts.where((text) => text.contains('\n')), isEmpty);
  });

  test('a clock that moves back is sorted, equal times keep their order', () {
    ISpectLogData action(String text, int second) =>
        ISpectLogData(text, key: 'user-action', time: at(second));

    expect(
      textsOf([action('c', 5), action('a', 1), action('b', 1)]),
      ['a', 'b', 'c'],
    );
  });

  test('a history that starts in the middle gives what is left', () {
    final logs = [
      network('http-response', status: 200),
      route('Pop | /pay → /home (Page)'),
    ];

    expect(textsOf(logs), ['Returned to /home']);
  });

  test('a parsed session gives the same steps as the live one', () {
    final logger = ISpectLogger(
      options: ISpectLoggerOptions(useConsoleLogs: false),
    );
    addTearDown(logger.dispose);
    logger
      ..route('Push | /home → /cart (Page)')
      ..userAction(widget: 'FilledButton', elementId: 'pay')
      ..handle(exception: const FormatException('bad'))
      ..logData(network('http-error', status: 500, success: false));

    final parsed = [
      for (final line in const LineSplitter().convert(
        LogExporter.toJsonLines(logger.history),
      ))
        ISpectLogDataJsonUtils.fromJson(
          jsonDecode(line) as Map<String, dynamic>,
        ),
    ];

    List<Object?> json(List<ISpectLogData> logs) =>
        [for (final step in SessionSteps.of(logs)) step.toJson()];

    expect(json(logger.history), hasLength(4));
    expect(json(parsed), json(logger.history));
  });

  test('a step survives a JSON round trip and rejects anything else', () {
    final step = SessionStep(
      logId: 'id',
      time: start,
      kind: SessionStepKind.request,
      text: 'say "hi" 👋',
      isFailure: true,
    );
    final parsed = SessionStep.tryParse(jsonDecode(jsonEncode(step.toJson())));

    expect(parsed?.toJson(), step.toJson());
    expect(SessionStep.tryParse(null), isNull);
    expect(SessionStep.tryParse({...step.toJson(), 'kind': 'other'}), isNull);
    expect(SessionStep.tryParse({...step.toJson(), 'time': 'soon'}), isNull);
  });

  test('Markdown is a numbered list with control characters escaped', () {
    SessionStep step(String text) => SessionStep(
          logId: 'id',
          time: start,
          kind: SessionStepKind.action,
          text: text,
        );

    expect(
      SessionSteps.toMarkdown([step('Opened /cart'), step('*a* [b]\nc')]),
      '1. 09:41:07 Opened /cart\n'
      r'2. 09:41:07 \*a\* \[b\] c',
    );
  });

  test('each entry is read once, whatever the size of the history', () {
    int readsFor(int count) {
      final logs = _CountingList([
        for (var i = 0; i < count; i++)
          ISpectLogData('Tapped InkWell', key: 'user-action', time: at(i)),
      ]);
      expect(SessionSteps.of(logs), hasLength(count));
      return logs.reads;
    }

    expect(readsFor(1000), 1000);
    expect(readsFor(10000), 10000);
  });
}
