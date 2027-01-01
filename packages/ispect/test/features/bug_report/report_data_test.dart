import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/localization/generated/ispect_localizations_en.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/services/bug_report_markdown.dart';
import 'package:ispect/src/features/bug_report/services/report_error_code.dart';
import 'package:ispect/src/features/bug_report/services/report_failed_requests.dart';

void main() {
  final now = DateTime(2026, 3, 4, 12);

  ISpectLogData failure({
    String message = 'Failed',
    Object? exception,
    String? stackTrace,
  }) => ISpectLogData(
    message,
    time: now,
    key: ISpectLogType.error.key,
    logLevel: LogLevel.error,
    exception: exception,
    stackTrace: stackTrace == null ? null : StackTrace.fromString(stackTrace),
  );

  List<ISpectLogData> call(
    String id, {
    int status = 500,
    int minutesAgo = 1,
    String? url,
    Map<String, String> headers = const {},
    String? body,
  }) {
    final time = now.subtract(Duration(minutes: minutesAgo));
    Map<String, dynamic> data(Map<String, dynamic> meta) => {
      TraceKeys.category: TraceCategoryIds.network,
      TraceKeys.operation: 'POST',
      TraceKeys.target: url ?? 'https://api.test/orders/$id',
      TraceKeys.meta: {'requestId': id, ...meta},
    };
    return [
      ISpectLogData(
        'request $id',
        time: time,
        key: ISpectLogType.httpRequest.key,
        additionalData: data({
          NetworkJsonKeys.requestData: <String, dynamic>{
            NetworkJsonKeys.method: 'POST',
            NetworkJsonKeys.url: url ?? 'https://api.test/orders/$id',
            NetworkJsonKeys.headers: headers,
            NetworkJsonKeys.data: ?body,
          },
        }),
      ),
      ISpectLogData(
        'answer $id',
        time: time.add(const Duration(milliseconds: 250)),
        key: status < 400
            ? ISpectLogType.httpResponse.key
            : ISpectLogType.httpError.key,
        logLevel: status < 400 ? LogLevel.info : LogLevel.error,
        additionalData: data({NetworkJsonKeys.statusCode: status}),
      ),
    ];
  }

  group('reportErrorCode', () {
    const trace =
        '#0      Cart.total (package:shop/cart.dart:10:5)\n'
        '#1      State.build (package:flutter/src/widgets/framework.dart:5:1)\n'
        '#2      Checkout.pay (package:shop/checkout.dart:42:7)';

    test('is the same when only line numbers and text differ', () {
      final code = reportErrorCode(
        failure(exception: StateError('7 left'), stackTrace: trace),
      );

      expect(code, matches(RegExp(r'^[0-9a-f]{8}$')));
      expect(
        reportErrorCode(
          failure(
            exception: StateError('9 left'),
            stackTrace: trace
                .replaceAll('10:5', '12:9')
                .replaceAll('42:7', '50:1'),
          ),
        ),
        code,
      );
    });

    test('differs by the place in the app and by the type', () {
      final code = reportErrorCode(
        failure(exception: StateError('x'), stackTrace: trace),
      );

      expect(
        reportErrorCode(
          failure(
            exception: StateError('x'),
            stackTrace: trace.replaceAll('Checkout.pay', 'Checkout.cancel'),
          ),
        ),
        isNot(code),
      );
      expect(
        reportErrorCode(
          failure(exception: const FormatException('x'), stackTrace: trace),
        ),
        isNot(code),
      );
    });

    test('takes the path of a request without its ids', () {
      final code = reportErrorCode(call('41').last);

      expect(code, isNotNull);
      expect(reportErrorCode(call('42').last), code);
      expect(reportErrorCode(call('42', status: 404).last), isNot(code));
    });

    test('is absent for a log that is not a failure', () {
      expect(
        reportErrorCode(ISpectLogData('ok', key: ISpectLogType.info.key)),
        isNull,
      );
    });

    test('is a fixed function of the failure', () {
      expect(reportErrorCode(failure(message: 'Out of stock')), '5c6b1d92');
    });
  });

  group('reportFailedRequests', () {
    Future<List<ISpectFailedRequest>> failed(
      List<ISpectLogData> logs, {
      List<ISpectLogData>? source,
    }) => reportFailedRequests(logs, source: source ?? logs);

    test('lists only failures, newest first', () async {
      final requests = await failed([
        ...call('1', url: 'https://api.test/a', minutesAgo: 3),
        ...call('2', url: 'https://api.test/b', status: 200, minutesAgo: 2),
        ...call('3', url: 'https://api.test/c', status: 404),
      ]);

      expect(
        [for (final request in requests) (request.url, request.status)],
        [('https://api.test/c', '404'), ('https://api.test/a', '500')],
      );
      expect(requests.first.method, 'POST');
      expect(requests.first.duration, const Duration(milliseconds: 250));
    });

    test('joins the same failure and keeps the latest time', () async {
      final request = (await failed([
        ...call('1', minutesAgo: 3),
        ...call('2', minutesAgo: 2),
        ...call('3'),
      ])).single;

      expect(request.count, 3);
      expect(request.time, now.subtract(const Duration(minutes: 1)));
    });

    test('lists at most five', () async {
      final requests = await failed([
        for (var number = 1; number <= 7; number++)
          ...call(
            '$number',
            url: 'https://api.test/${'x' * number}',
            minutesAgo: 10 - number,
          ),
      ]);

      expect(requests, hasLength(5));
      expect(requests.first.url, endsWith('/xxxxxxx'));
    });

    test('finds a request that started before the window', () async {
      final logs = call('1');

      final request = (await failed([logs.last], source: logs)).single;

      expect(request.curl, contains('https://api.test/orders/1'));
    });

    test('masks the address, the headers and the body', () async {
      const secret = 'hunter2secret';
      final request = (await failed(
        call(
          '1',
          url: 'https://api.test/login?token=$secret',
          headers: {'Authorization': 'Bearer $secret'},
          body: '{"password":"$secret"}',
        ),
      )).single;

      expect(request.curl, contains('curl'));
      expect('${request.url} ${request.curl}', isNot(contains(secret)));
    });

    test('leaves out a cURL command that is too long', () async {
      final request = (await failed(call('1', body: 'word ' * 1000))).single;

      expect(request.curl, isNull);
    });
  });

  group('the ticket', () {
    String markdown({
      List<ISpectReportFieldValue> fields = const [],
      String? errorCode,
      List<ISpectFailedRequest> failedRequests = const [],
    }) => bugReportMarkdown(
      ISpectBugReport(
        whatHappened: 'It broke',
        expected: '',
        createdAt: now,
        about: SessionStep(
          logId: '1',
          time: now,
          kind: SessionStepKind.error,
          text: 'StateError',
          isFailure: true,
        ),
        errorCode: errorCode,
        fields: fields,
      ),
      metadata: const {},
      l10n: ISpectGeneratedLocalizationEn(),
      failedRequests: failedRequests,
    );

    test('has the code, the details and the failed requests', () {
      final text = markdown(
        errorCode: '0a1b2c3d',
        fields: const [
          ISpectReportFieldValue(
            id: 'severity',
            label: 'Severity',
            value: '<b>Major',
          ),
        ],
        failedRequests: [
          ISpectFailedRequest(
            method: 'GET',
            url: 'https://api.test/a',
            time: now,
            status: '500',
            duration: const Duration(milliseconds: 250),
            count: 2,
            curl: "curl -d '```'",
          ),
        ],
      );

      expect(text, contains('0a1b2c3d'));
      expect(text, contains('### Details\n\n- Severity: \\<b\\>Major'));
      expect(text, contains('### Failed requests\n\n2026-03-04 12:00:00 GET'));
      expect(text, contains('500, 250 ms, ×2'));
      expect(text, contains("````sh\ncurl -d '```'\n````"));
    });

    test('has no empty sections', () {
      expect(markdown(), isNot(contains('Details')));
      expect(markdown(), isNot(contains('Failed requests')));
    });
  });

  group('the fields of a report', () {
    const service = LogsJsonService();

    Future<Map<String, Object?>> document(
      List<ISpectReportFieldValue> fields,
    ) async =>
        jsonDecode(
              await service.exportToJson(
                const [],
                report: ISpectBugReport(
                  whatHappened: 'Broken',
                  expected: '',
                  createdAt: now,
                  errorCode: '0a1b2c3d',
                  fields: fields,
                ),
              ),
            )
            as Map<String, Object?>;

    test('come back from the file', () async {
      final report = service.getReportFromJson(
        jsonEncode(
          await document(const [
            ISpectReportFieldValue(
              id: 'severity',
              label: 'Severity',
              value: 'Major',
            ),
          ]),
        ),
      )!;

      expect(report.errorCode, '0a1b2c3d');
      expect(report.fields.single.id, 'severity');
      expect(report.fields.single.label, 'Severity');
      expect(report.fields.single.value, 'Major');
    });

    test('are masked by their id and by their text', () async {
      final json = jsonEncode(
        await document(const [
          ISpectReportFieldValue(id: 'token', label: 'Token', value: 'abc-123'),
          ISpectReportFieldValue(
            id: 'note',
            label: 'Note',
            value: 'password=hunter2secret',
          ),
        ]),
      );

      expect(json, isNot(contains('abc-123')));
      expect(json, isNot(contains('hunter2secret')));
    });

    test('are left out when the file is broken', () async {
      final json = await document(const []);
      (json['report']! as Map<String, Object?>)
        ..['errorCode'] = '<script>'
        ..['fields'] = [
          5,
          {'id': 'a'},
          {'id': 'b', 'label': 'B', 'value': 'x' * 900},
        ];

      final report = service.getReportFromJson(jsonEncode(json))!;

      expect(report.errorCode, isNull);
      expect(report.fields.single.id, 'b');
      expect(
        report.fields.single.value.length,
        lessThanOrEqualTo(ISpectBugReport.maxLineLength + 1),
      );
    });
  });

  group('BugReportController', skip: !kISpectEnabled, () {
    const severity = ISpectReportChoice(
      id: 'severity',
      label: 'Severity',
      options: ['Major', 'Minor'],
      isRequired: true,
    );
    const ticket = ISpectReportText(id: 'ticket', label: 'Ticket');
    const tester = ISpectReportText(
      id: 'tester',
      label: 'Your name',
      keepsValue: true,
    );
    late ISpectLogger logger;
    late BugReportController controller;
    late List<ISpectReportRequest> sent;

    Future<String?> onSendReport(ISpectReportRequest request) async {
      sent.add(request);
      return null;
    }

    setUp(() {
      logger = ISpectLogger(
        options: ISpectLoggerOptions(useConsoleLogs: false),
      );
      ISpect.initialize(logger);
      logger.clearHistory();
      sent = [];
      controller = BugReportController(clock: () => now);
    });

    tearDown(() async {
      controller.dispose();
      await ISpect.dispose();
    });

    test('does not send without a required value', () async {
      controller
        ..open(customFields: [severity, ticket])
        ..whatHappened = 'Broken';

      expect(
        await controller.send(onSendReport: onSendReport),
        BugReportOutcome.missingField,
      );
      expect(controller.isMissing(severity), isTrue);
      expect(controller.isMissing(ticket), isFalse);
      expect(
        (await controller.copyText()).outcome,
        BugReportOutcome.missingField,
      );

      controller.setFieldValue(severity, 'Major');

      expect(controller.isMissing(severity), isFalse);
      expect(
        await controller.send(onSendReport: onSendReport),
        BugReportOutcome.sent,
      );
      expect(sent.single.report.fields.single.value, 'Major');
      expect(sent.single.markdown, contains('- Severity: Major'));
    });

    test('keeps only the values that are meant to stay', () async {
      controller
        ..open(customFields: [severity, ticket, tester])
        ..whatHappened = 'Broken'
        ..setFieldValue(severity, 'Major')
        ..setFieldValue(ticket, 'SHOP-1')
        ..setFieldValue(tester, 'Aru');

      await controller.send(onSendReport: onSendReport);
      controller.open(customFields: [severity, ticket, tester]);

      expect(controller.fieldValue(severity), isEmpty);
      expect(controller.fieldValue(ticket), isEmpty);
      expect(controller.fieldValue(tester), 'Aru');
    });

    test('keeps every value when sending fails', () async {
      controller
        ..open(customFields: [ticket])
        ..whatHappened = 'Broken'
        ..setFieldValue(ticket, 'SHOP-1');

      await controller.send(onSendReport: (_) async => throw StateError('no'));

      expect(controller.fieldValue(ticket), 'SHOP-1');
    });

    test('shows an id once and at most 20 fields', () {
      controller.open(
        customFields: [
          ticket,
          ticket,
          for (var number = 0; number < 30; number++)
            ISpectReportText(id: '$number', label: '$number'),
        ],
      );

      expect(controller.customFields, hasLength(20));
      expect(
        controller.customFields.where((field) => field.id == 'ticket'),
        hasLength(1),
      );
    });

    test('forgets a choice that the app no longer offers', () {
      controller
        ..open(customFields: [severity])
        ..setFieldValue(severity, 'Major')
        ..open(
          customFields: const [
            ISpectReportChoice(
              id: 'severity',
              label: 'Severity',
              options: ['High'],
            ),
          ],
        );

      expect(controller.fieldValue(controller.customFields.single), isEmpty);
    });

    test('sends the code and the failed requests of an error', () async {
      final logs = call('1');
      for (final log in logs) {
        logger.logData(log);
      }
      controller
        ..open(about: logs.last)
        ..whatHappened = 'Broken';

      await controller.send(onSendReport: onSendReport);

      expect(sent.single.report.errorCode, reportErrorCode(logs.last));
      expect(sent.single.failedRequests.single.status, '500');
      expect(sent.single.markdown, contains('### Failed requests'));
      expect(controller.errorCode, isNull);
    });
  });
}
