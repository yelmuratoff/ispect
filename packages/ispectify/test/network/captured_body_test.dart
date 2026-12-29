import 'dart:convert';
import 'dart:typed_data';

import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

void main() {
  Object? decode(String? contentType, List<int> bytes) => CapturedBody(
        contentType: contentType,
        length: bytes.length,
        bytes: Uint8List.fromList(bytes),
      ).decode(
        resourceLimits: DiagnosticResourceLimits.balanced,
        redactionActive: false,
      );

  test('a JSON body is decoded', () {
    expect(
      decode('application/json', utf8.encode('{"name":"Zoë"}')),
      {'name': 'Zoë'},
    );
    expect(
      decode('application/problem+json', utf8.encode('{"status":404}')),
      {'status': 404},
    );
  });

  test('a form body is split into fields', () {
    expect(
      decode('application/x-www-form-urlencoded', latin1.encode('a=1&b=x+y')),
      {'a': '1', 'b': 'x y'},
    );
  });

  test('an XML body is UTF-8 by default', () {
    expect(decode('application/xml', utf8.encode('<a>é</a>')), '<a>é</a>');
  });

  test('a text body is Latin-1 by default', () {
    expect(decode('text/plain', latin1.encode('café')), 'café');
  });

  test('the charset of the type wins', () {
    expect(
      decode('text/plain; charset="UTF-8"', utf8.encode('café')),
      'café',
    );
  });

  test('an unsupported charset gives the truncation marker', () {
    expect(
      decode('text/plain; charset=koi8-r', utf8.encode('text')),
      LogExportOutput.truncatedMarker,
    );
  });

  test('a type with odd case and spaces is read', () {
    const type = '  Application/JSON ; Charset = UTF-8 ';

    expect(CapturedBody.isReadable(type), isTrue);
    expect(decode(type, utf8.encode('{"a":1}')), {'a': 1});
  });

  test('a body without a type or of a binary type is not decoded', () {
    expect(CapturedBody.isReadable(null), isFalse);
    expect(CapturedBody.isReadable('image/png'), isFalse);
    expect(decode(null, utf8.encode('text')), isNull);
    expect(decode('image/png', utf8.encode('text')), isNull);
  });

  test('an overflowed body gives the truncation marker', () {
    const body = CapturedBody(
      contentType: 'text/plain',
      length: 1024,
      overflowed: true,
    );

    expect(
      body.decode(
        resourceLimits: DiagnosticResourceLimits.balanced,
        redactionActive: true,
      ),
      LogExportOutput.truncatedMarker,
    );
  });
}
