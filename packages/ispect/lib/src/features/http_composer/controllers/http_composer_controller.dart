import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:ispect/src/common/utils/json_input_preflight.dart';
import 'package:ispect/src/core/res/ispect_callbacks.dart';
import 'package:ispectify/ispectify.dart';

/// Body encoding selected in the composer.
enum ComposerBodyKind { none, json, text, formUrlEncoded, multipart }

/// Why [HttpComposerController.buildReplayRequest] or [send] could not proceed.
///
/// The view maps these to localized messages so the logic layer carries no UI
/// text.
enum ComposerValidation { urlRequired, urlInvalid, jsonInvalid, noClient }

/// A mutable key/value row backing a header, query, or form field editor.
final class ComposerKeyValue {
  ComposerKeyValue({this.key = '', this.value = ''});

  String key;
  String value;
}

/// A file attached to a multipart body and the form field it is sent as.
final class ComposerFile {
  ComposerFile({required this.field, required this.file});

  String field;
  final ComposerPickedFile file;
}

/// Holds the editable state of the HTTP composer and assembles it into a
/// [NetworkReplayRequest] for sending.
///
/// All request-building logic lives here rather than in the screen: the view
/// only renders state and forwards edits. Senders and the file picker are
/// injected so the controller stays testable without touching `ISpect`.
final class HttpComposerController extends ChangeNotifier {
  HttpComposerController({
    required List<NetworkRequestSender> senders,
    ISpectComposerFilePicker? filePicker,
    NetworkReplayRequest? seed,
    Set<String> withheldHeaders = const {},
    this.bodyWithheld = false,
    this.resourceLimits = DiagnosticResourceLimits.balanced,
  }) : _senders = senders,
       _filePicker = filePicker,
       withheldHeaderNames = List.unmodifiable(
         withheldHeaders.toList()..sort(),
       ) {
    resourceLimits.validate();
    if (senders.isNotEmpty) _selectedSenderId = senders.first.id;
    if (seed != null) {
      _applySeed(seed);
    } else {
      _prefillBaseUrl();
    }
  }

  final List<NetworkRequestSender> _senders;
  final ISpectComposerFilePicker? _filePicker;
  final DiagnosticResourceLimits resourceLimits;

  /// Names of the headers left out of the seed because their logged value
  /// was redacted, sorted.
  final List<String> withheldHeaderNames;

  /// Whether the logged body was redacted and so left out of the seed.
  final bool bodyWithheld;

  bool get hasWithheldValues => bodyWithheld || withheldHeaderNames.isNotEmpty;

  String _method = 'GET';
  String _url = '';
  String _prefilledUrl = '';
  final List<ComposerKeyValue> _headers = [];
  final List<ComposerKeyValue> _queryParams = [];
  ComposerBodyKind _bodyKind = ComposerBodyKind.none;
  String _bodyText = '';
  final List<ComposerKeyValue> _formFields = [];
  final List<ComposerKeyValue> _multipartFields = [];
  final List<ComposerFile> _multipartFiles = [];

  String? _selectedSenderId;
  bool _isSending = false;
  NetworkReplayResult? _result;
  Map<String, dynamic>? _resultJsonData;
  String _resultText = '';
  ComposerValidation? _validationError;
  bool _disposed = false;

  List<NetworkRequestSender> get senders => List.unmodifiable(_senders);
  String? get selectedSenderId => _selectedSenderId;
  String get method => _method;
  String get url => _url;
  List<ComposerKeyValue> get headers => List.unmodifiable(_headers);
  List<ComposerKeyValue> get queryParams => List.unmodifiable(_queryParams);
  ComposerBodyKind get bodyKind => _bodyKind;
  String get bodyText => _bodyText;
  List<ComposerKeyValue> get formFields => List.unmodifiable(_formFields);
  List<ComposerKeyValue> get multipartFields =>
      List.unmodifiable(_multipartFields);
  List<ComposerFile> get multipartFiles => List.unmodifiable(_multipartFiles);
  bool get isSending => _isSending;
  NetworkReplayResult? get result => _result;

  /// The [result] body shaped for the JSON viewer, or `null` when the body is
  /// not a JSON object/array or the send failed without a status.
  Map<String, dynamic>? get resultJsonData => _resultJsonData;

  /// The bounded, pretty-printed [result] body (or transport error when the
  /// send failed without a status); empty when there is no result.
  String get resultText => _resultText;

  ComposerValidation? get validationError => _validationError;

  /// Whether file attachment is available (a picker was supplied by the host).
  bool get canAttachFiles => _filePicker != null;

  static const presetMethods = [
    'GET',
    'POST',
    'PUT',
    'PATCH',
    'DELETE',
    'HEAD',
    'OPTIONS',
    'QUERY',
  ];

  /// The methods the picker lists: the presets, plus the current method when
  /// the user typed one of their own.
  List<String> get methodChoices => presetMethods.contains(_method)
      ? presetMethods
      : [...presetMethods, _method];

  /// [input] trimmed and uppercased, or `null` when it is not a single HTTP
  /// method token (RFC 9110, section 5.6.2).
  static String? normalizeMethod(String input) {
    final method = input.trim().toUpperCase();
    return _methodToken.hasMatch(method) ? method : null;
  }

  static final _methodToken = RegExp(r"^[!#$%&'*+\-.^_`|~0-9A-Z]+$");

  void setMethod(String value) {
    _method = value;
    notifyListeners();
  }

  void setUrl(String value) {
    _url = value;
    _validationError = null;
    notifyListeners();
  }

  /// Selects the client to send through.
  ///
  /// A URL that is empty or still the base URL the composer filled in is
  /// replaced with the new client's base URL; a URL the user edited is kept.
  void selectSender(String id) {
    _selectedSenderId = id;
    _validationError = null;
    final url = _url.trim();
    if (url.isEmpty || url == _prefilledUrl) _prefillBaseUrl();
    notifyListeners();
  }

  void _prefillBaseUrl() {
    _url = _baseUrlOf(_resolveSender()) ?? '';
    _prefilledUrl = _url;
  }

  static String? _baseUrlOf(NetworkRequestSender? sender) {
    final url = switch (sender) {
      final NetworkBaseUrlProvider provider => provider.baseUrl?.toString(),
      _ => null,
    };
    if (url == null || !ISpectRedaction.enabled) return url;
    final carriesSecret =
        ISpectRedaction.resolveService().redactUrl(url) != url;
    return carriesSecret ? null : url;
  }

  void setBodyKind(ComposerBodyKind kind) {
    _bodyKind = kind;
    _validationError = null;
    notifyListeners();
  }

  void setBodyText(String value) {
    _bodyText = value;
    _validationError = null;
    notifyListeners();
  }

  void addHeader() => _addRow(_headers);
  void removeHeaderAt(int index) => _removeRow(_headers, index);
  void addQueryParam() => _addRow(_queryParams);
  void removeQueryParamAt(int index) => _removeRow(_queryParams, index);
  void addFormField() => _addRow(_formFields);
  void removeFormFieldAt(int index) => _removeRow(_formFields, index);
  void addMultipartField() => _addRow(_multipartFields);
  void removeMultipartFieldAt(int index) => _removeRow(_multipartFields, index);

  void updateHeader(int index, {String? key, String? value}) =>
      _updateRow(_headers, index, key: key, value: value);
  void updateQueryParam(int index, {String? key, String? value}) =>
      _updateRow(_queryParams, index, key: key, value: value);
  void updateFormField(int index, {String? key, String? value}) =>
      _updateRow(_formFields, index, key: key, value: value);
  void updateMultipartField(int index, {String? key, String? value}) =>
      _updateRow(_multipartFields, index, key: key, value: value);

  void removeFileAt(int index) {
    _multipartFiles.removeAt(index);
    notifyListeners();
  }

  void updateFileField(int index, String field) {
    _multipartFiles[index].field = field;
    notifyListeners();
  }

  /// Picks a file through the host-supplied picker and attaches it to [field],
  /// numbered when another file already uses that name.
  ///
  /// No-op when no picker was injected or the user cancels.
  Future<void> attachFile(String field) async {
    final picker = _filePicker;
    if (picker == null) return;
    final picked = await picker();
    if (picked == null || _disposed) return;
    _multipartFiles.add(ComposerFile(field: _freeField(field), file: picked));
    notifyListeners();
  }

  String _freeField(String field) {
    final taken = {for (final file in _multipartFiles) file.field};
    var name = field;
    for (var i = 2; taken.contains(name); i++) {
      name = '$field$i';
    }
    return name;
  }

  static bool _isHttpScheme(Uri uri) =>
      uri.isScheme('http') || uri.isScheme('https');

  /// Assembles the current state into a [NetworkReplayRequest].
  ///
  /// Returns `null` when the URL is missing/invalid or a JSON body fails to
  /// parse. Updates [validationError] and notifies listeners when it changes.
  NetworkReplayRequest? buildReplayRequest() {
    final previousError = _validationError;
    final request = _buildRequest();
    if (_validationError != previousError) notifyListeners();
    return request;
  }

  NetworkReplayRequest? _buildRequest() {
    _validationError = null;

    final trimmedUrl = _url.trim();
    if (trimmedUrl.isEmpty) {
      _validationError = ComposerValidation.urlRequired;
      return null;
    }
    final parsed = Uri.tryParse(trimmedUrl);
    if (parsed == null || !_isHttpScheme(parsed)) {
      _validationError = ComposerValidation.urlInvalid;
      return null;
    }

    final NetworkReplayBody? body;
    switch (_bodyKind) {
      case ComposerBodyKind.none:
        body = null;
      case ComposerBodyKind.json:
        if (_bodyText.trim().isEmpty) {
          body = null;
        } else {
          try {
            body = JsonReplayBody(JsonInputPreflight.decode(_bodyText));
          } on FormatException {
            _validationError = ComposerValidation.jsonInvalid;
            return null;
          }
        }
      case ComposerBodyKind.text:
        body = _bodyText.isEmpty ? null : TextReplayBody(_bodyText);
      case ComposerBodyKind.formUrlEncoded:
        body = FormUrlEncodedReplayBody(_toMap(_formFields));
      case ComposerBodyKind.multipart:
        body = MultipartReplayBody(
          fields: _multipartFields
              .where((row) => row.key.isNotEmpty)
              .map((row) => MultipartReplayField(row.key, row.value))
              .toList(),
          files: [
            for (final ComposerFile(:field, :file) in _multipartFiles)
              MultipartReplayFile(field: field, file: file),
          ],
        );
    }

    return NetworkReplayRequest(
      method: _method,
      uri: _mergeQuery(parsed),
      headers: _toMap(_headers),
      body: body,
    );
  }

  /// Builds the request and sends it through the selected client.
  ///
  /// Captured silently into [result]; transport failures arrive as a result
  /// with a non-null `error`, so the view renders both the same way.
  Future<void> send() async {
    final sender = _resolveSender();
    if (sender == null) {
      _validationError = ComposerValidation.noClient;
      notifyListeners();
      return;
    }
    final request = _buildRequest();
    if (request == null) {
      notifyListeners();
      return;
    }

    _isSending = true;
    _setResult(null);
    notifyListeners();

    try {
      _setResult(
        (await sender.send(
          request,
        )).safeSnapshot(resourceLimits: resourceLimits),
      );
    } catch (error) {
      _setResult(
        NetworkReplayResult(
          error: error,
        ).safeSnapshot(resourceLimits: resourceLimits),
      );
    } finally {
      _isSending = false;
      if (!_disposed) notifyListeners();
    }
  }

  NetworkRequestSender? _resolveSender() {
    if (_senders.isEmpty) return null;
    return _senders.firstWhereOrNull((s) => s.id == _selectedSenderId) ??
        _senders.first;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Uri _mergeQuery(Uri uri) {
    final rows = _queryParams.where((row) => row.key.isNotEmpty);
    if (rows.isEmpty) return uri;
    final rowValues = <String, List<String>>{};
    for (final row in rows) {
      (rowValues[row.key] ??= <String>[]).add(row.value);
    }
    final merged = <String, List<String>>{
      ...uri.queryParametersAll,
      ...rowValues,
    };
    return uri.replace(queryParameters: merged);
  }

  Uri _withoutQuery(Uri uri) => Uri(
    scheme: uri.scheme,
    userInfo: uri.userInfo.isEmpty ? null : uri.userInfo,
    host: uri.host.isEmpty ? null : uri.host,
    port: uri.hasPort ? uri.port : null,
    path: uri.path,
    fragment: uri.hasFragment ? uri.fragment : null,
  );

  Map<String, String> _toMap(List<ComposerKeyValue> rows) {
    final map = <String, String>{};
    for (final row in rows) {
      if (row.key.isNotEmpty) map[row.key] = row.value;
    }
    return map;
  }

  void _addRow(List<ComposerKeyValue> rows) {
    rows.add(ComposerKeyValue());
    notifyListeners();
  }

  void _removeRow(List<ComposerKeyValue> rows, int index) {
    rows.removeAt(index);
    notifyListeners();
  }

  void _updateRow(
    List<ComposerKeyValue> rows,
    int index, {
    String? key,
    String? value,
  }) {
    final row = rows[index];
    if (key != null) row.key = key;
    if (value != null) row.value = value;
    notifyListeners();
  }

  void _setResult(NetworkReplayResult? result) {
    _result = result;
    _resultJsonData = result == null ? null : _jsonViewerData(result);
    _resultText = switch (result) {
      null => '',
      NetworkReplayResult(isError: true, statusCode: null, :final error) =>
        _pretty(error),
      NetworkReplayResult(:final body) => _pretty(body),
    };
  }

  Map<String, dynamic>? _jsonViewerData(NetworkReplayResult result) {
    if (result.isError && result.statusCode == null) return null;
    final body = LogExportOutput.boundJsonValue(
      result.body,
      resourceLimits: resourceLimits,
    );
    if (body is Map<String, Object?>) return Map<String, dynamic>.from(body);
    if (body is List<Object?>) return <String, dynamic>{'content': body};
    return null;
  }

  String _pretty(Object? value) {
    final bounded = LogExportOutput.boundJsonValue(
      value,
      resourceLimits: resourceLimits,
    );
    if (bounded == null) return '';
    final String rendered;
    if (bounded is Map<String, Object?> || bounded is List<Object?>) {
      try {
        rendered = const JsonEncoder.withIndent('  ').convert(bounded);
      } catch (_) {
        return JsonValueNormalizer.unprintableValue;
      }
    } else {
      rendered = switch (bounded) {
        final String value => value,
        final num value => value.toString(),
        final bool value => value.toString(),
        _ => JsonValueNormalizer.unprintableValue,
      };
    }
    return LogExportOutput.truncateUtf8(
      rendered,
      maxBytes: resourceLimits.maxUiDiagnosticBytes,
    );
  }

  /// Reconstructs a request to pre-fill the composer from a captured network
  /// [log], or `null` when the log carries no reconstructable request.
  ///
  /// Redacted header/body values are dropped by the parser so they are not
  /// resent; the registered client's interceptors re-add them at send time.
  static NetworkReplayRequest? seedFromLog(ISpectLogData log) =>
      replayFromLog(log)?.request;

  /// Like [seedFromLog], and also names the header and body values that were
  /// redacted in [log] and therefore left out of the request.
  static ParsedReplayRequest? replayFromLog(ISpectLogData log) {
    final map = log.capturedNetworkRequest;
    if (map == null) return null;
    final captured = captureISpectLogDataForEgress(log);
    return NetworkReplayRequestParser.fromRequestMap(
      map,
      resourceLimits: captured.resourceLimits,
    );
  }

  void _applySeed(NetworkReplayRequest seed) {
    _method = seed.method;
    final uri = seed.uri;
    if (uri.hasQuery) {
      for (final MapEntry(:key, value: values)
          in uri.queryParametersAll.entries) {
        for (final value in values) {
          _queryParams.add(ComposerKeyValue(key: key, value: value));
        }
      }
      _url = _withoutQuery(uri).toString();
    } else {
      _url = uri.toString();
    }
    for (final entry in seed.headers.entries) {
      _headers.add(ComposerKeyValue(key: entry.key, value: entry.value));
    }
    switch (seed.body) {
      case null:
        _bodyKind = ComposerBodyKind.none;
      case JsonReplayBody(:final value):
        _bodyKind = ComposerBodyKind.json;
        _bodyText = const JsonEncoder.withIndent('  ').convert(value);
      case TextReplayBody(:final text):
        _bodyKind = ComposerBodyKind.text;
        _bodyText = text;
      case FormUrlEncodedReplayBody(:final fields):
        _bodyKind = ComposerBodyKind.formUrlEncoded;
        for (final entry in fields.entries) {
          _formFields.add(ComposerKeyValue(key: entry.key, value: entry.value));
        }
      case MultipartReplayBody(:final fields, :final files):
        _bodyKind = ComposerBodyKind.multipart;
        for (final field in fields) {
          _multipartFields.add(
            ComposerKeyValue(key: field.name, value: field.value),
          );
        }
        for (final MultipartReplayFile(:field, :file) in files) {
          _multipartFiles.add(ComposerFile(field: field, file: file));
        }
    }
  }
}
