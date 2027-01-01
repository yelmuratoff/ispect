/// Bug reports of ISpect as Jira issues.
///
/// ```dart
/// final jira = ISpectJiraReports(
///   client: Client(),
///   baseUrl: Uri.parse('https://jira.example.com'),
///   projectKey: 'SHOP',
///   authHeaders: () async => {'Authorization': 'Bearer ${await userToken()}'},
/// );
///
/// ISpectOptions(onSendReport: jira.send);
/// ```
///
/// The description is written from the report in Jira wiki markup, and the
/// session file is attached to the issue. Jira Cloud takes a tester's own API
/// token as `Basic` authorization.
///
/// Do not ship a service token in the app, since anyone with the build can read
/// it. Point `baseUrl` at your own backend, which adds the token, or use the
/// token of the tester who signed in.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart';
import 'package:ispect/ispect.dart';

/// Creates a Jira issue for a bug report.
final class ISpectJiraReports {
  const ISpectJiraReports({
    required this.client,
    required this.baseUrl,
    required this.projectKey,
    required this.authHeaders,
    this.issueType = 'Bug',
  });

  static const _maxSteps = 30;
  static final _lineBreaks = RegExp(r'\r\n|[\r\n\u2028\u2029]');
  static final _markup = RegExp(
    r'[{}\[\]()*_+^~|!?#:\\-]|(?<=^\s*(?:h[1-6]|bq))\.',
    multiLine: true,
  );

  final Client client;

  /// The address of Jira, or of a backend that forwards to it.
  final Uri baseUrl;

  final String projectKey;

  final String issueType;

  /// Read before every report, so that a fresh token can be given.
  final FutureOr<Map<String, String>> Function() authHeaders;

  /// Returns the key of the new issue, with a note when the session file could
  /// not be attached. That is not a failure, since sending the report again
  /// would create a second issue.
  Future<String?> send(ISpectReportRequest request) async {
    final headers = await authHeaders();
    final response = await client.post(
      _endpoint(const ['issue']),
      headers: {...headers, 'Content-Type': 'application/json'},
      body: jsonEncode({
        'fields': {
          'project': {'key': projectKey},
          'issuetype': {'name': issueType},
          'summary': request.title,
          'description': _description(request),
        },
      }),
    );
    _check(response);
    final key =
        (jsonDecode(response.body) as Map<String, Object?>)['key']! as String;
    try {
      await _attach(key, request, headers);
    } on Exception {
      return '$key (the session file was not attached)';
    }
    return key;
  }

  Future<void> _attach(
    String key,
    ISpectReportRequest request,
    Map<String, String> headers,
  ) async {
    final upload =
        MultipartRequest('POST', _endpoint(['issue', key, 'attachments']))
          ..headers.addAll({...headers, 'X-Atlassian-Token': 'no-check'})
          ..files.add(
            MultipartFile.fromString(
              'file',
              request.sessionJson,
              filename: request.fileName,
            ),
          );
    _check(await Response.fromStream(await client.send(upload)));
  }

  Uri _endpoint(List<String> path) => baseUrl.replace(
    pathSegments: [
      ...baseUrl.pathSegments.where((segment) => segment.isNotEmpty),
      'rest',
      'api',
      '2',
      ...path,
    ],
  );

  static void _check(Response response) {
    if (response.statusCode ~/ 100 != 2) {
      throw ClientException(
        'Jira answered ${response.statusCode}',
        response.request?.url,
      );
    }
  }

  static String _description(ISpectReportRequest request) {
    final report = request.report;
    final steps = report.steps.sublist(
      math.max(0, report.steps.length - _maxSteps),
    );
    final earlier = report.steps.length - steps.length;
    final sections = {
      'Error': [
        if (report.about case final about?) _escape(about.text),
        if (report.errorCode case final code?) 'Error code: $code',
      ],
      'What went wrong': [_escape(report.whatHappened)],
      'Expected': [_escape(report.expected)],
      'Details': [
        for (final field in report.fields)
          '* ${_escapeLine('${field.label}: ${field.value}')}',
      ],
      'Steps': [
        if (earlier > 0) 'Earlier steps in the file: $earlier',
        for (final step in steps) '# ${_escapeLine(step.text)}',
      ],
      'Failed requests': [
        for (final failure in request.failedRequests)
          '* ${_escapeLine(_failureLine(failure))}',
      ],
      'Changed with ISpect': [
        for (final change in report.activeChanges) '* ${_escapeLine(change)}',
      ],
      'Reported at': [_escape(report.createdAt.toIso8601String())],
    };
    return [
      for (final MapEntry(:key, :value) in sections.entries)
        if (value.join().trim().isNotEmpty) 'h3. $key\n${value.join('\n')}',
    ].join('\n\n');
  }

  static String _failureLine(ISpectFailedRequest failure) => [
    failure.method,
    failure.url,
    failure.status ?? 'no answer',
    if (failure.count > 1) '${failure.count} times',
  ].join(' ');

  static String _escape(String text) => text.replaceAllMapped(
    _markup,
    (match) => match[0] == r'\' ? '&#92;' : '\\${match[0]}',
  );

  static String _escapeLine(String text) =>
      _escape(text.replaceAll(_lineBreaks, ' '));
}
