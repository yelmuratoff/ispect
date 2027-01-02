/// Bug reports of ISpect as GitLab issues.
///
/// ```dart
/// final gitlab = ISpectGitLabReports(
///   client: Client(),
///   baseUrl: Uri.parse('https://gitlab.example.com'),
///   projectId: 'mobile/shop',
///   authHeaders: () async => {'Authorization': 'Bearer ${await userToken()}'},
/// );
///
/// ISpectOptions(onSendReport: gitlab.send);
/// ```
///
/// The session file is uploaded to the project and linked from the issue. The
/// issue carries the ID of the report, so a report that is sent again returns
/// the issue that exists already.
///
/// Do not ship a service token in the app, since anyone with the build can read
/// it. Point `baseUrl` at your own backend, which adds the token, or use the
/// token of the tester who signed in.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart';
import 'package:ispect/ispect.dart';

/// Creates a GitLab issue for a bug report.
final class ISpectGitLabReports {
  const ISpectGitLabReports({
    required this.client,
    required this.baseUrl,
    required this.projectId,
    required this.authHeaders,
  });

  final Client client;

  /// The address of GitLab, or of a backend that forwards to it.
  final Uri baseUrl;

  /// The number of the project, or its path such as `group/project`.
  final String projectId;

  /// Read before every report, so that a fresh token can be given.
  final FutureOr<Map<String, String>> Function() authHeaders;

  static final _quickAction = RegExp(r'^(\s*)/', multiLine: true);

  /// Returns the address of the new issue, or of the one that an earlier attempt
  /// created.
  ///
  /// GitLab runs a line such as `/close` as a command, so these are escaped.
  Future<String?> send(ISpectReportRequest request) async {
    final headers = await authHeaders();
    final existing = await _find(request.id, headers);
    if (existing != null) return existing;
    final upload = MultipartRequest('POST', _endpoint('uploads'))
      ..headers.addAll(headers)
      ..files.add(
        MultipartFile.fromString(
          'file',
          request.sessionJson,
          filename: request.fileName,
        ),
      );
    final file = _decode(await Response.fromStream(await client.send(upload)));
    final text = request.markdown.replaceAllMapped(
      _quickAction,
      (match) => '${match[1]}\\/',
    );
    final issue = _decode(
      await client.post(
        _endpoint('issues'),
        headers: {...headers, 'Content-Type': 'application/json'},
        body: jsonEncode({
          'title': request.title,
          'description':
              '$text\n\n${file['markdown']}\n\nReport ID: ${request.id}',
        }),
      ),
    );
    return issue['web_url'] as String?;
  }

  /// Returns null when the search fails, so that the report is still sent.
  Future<String?> _find(String id, Map<String, String> headers) async {
    try {
      final response = await client.get(
        _endpoint('issues').replace(queryParameters: {'search': id}),
        headers: headers,
      );
      _check(response);
      for (final issue in jsonDecode(response.body) as List<Object?>) {
        if (issue case {
          'description': final String description,
          'web_url': final String url,
        } when description.contains(id)) {
          return url;
        }
      }
    } on Object {
      return null;
    }
    return null;
  }

  Uri _endpoint(String path) => baseUrl.replace(
    pathSegments: [
      ...baseUrl.pathSegments.where((segment) => segment.isNotEmpty),
      'api',
      'v4',
      'projects',
      projectId,
      path,
    ],
  );

  static Map<String, Object?> _decode(Response response) {
    _check(response);
    return jsonDecode(response.body) as Map<String, Object?>;
  }

  static void _check(Response response) {
    if (response.statusCode ~/ 100 != 2) {
      throw ClientException(
        'GitLab answered ${response.statusCode}',
        response.request?.url,
      );
    }
  }
}
