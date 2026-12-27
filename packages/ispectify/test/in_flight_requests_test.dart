import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

void main() {
  final uri = Uri.parse('https://example.com/users?page=1');
  var now = Duration.zero;

  setUp(() {
    now = Duration.zero;
    InFlightRequests.debugElapsed = () => now;
  });

  tearDown(() {
    for (var index = 0; index <= 256; index++) {
      InFlightRequests.end('$index');
    }
    InFlightRequests.debugElapsed = null;
  });

  test('a request is known from begin to end', () {
    InFlightRequests.begin('1', 'get', uri);

    expect(InFlightRequests.contains('GET', uri), isTrue);
    expect(InFlightRequests.contains('POST', uri), isFalse);
    expect(
      InFlightRequests.contains('GET', uri.replace(query: 'page=2')),
      isFalse,
    );

    InFlightRequests.end('1');

    expect(InFlightRequests.contains('GET', uri), isFalse);
  });

  test('a fragment does not tell requests apart', () {
    InFlightRequests.begin('1', 'GET', uri.replace(fragment: 'top'));

    expect(InFlightRequests.contains('GET', uri), isTrue);
  });

  test('each request is claimed once, oldest first', () {
    InFlightRequests.begin('1', 'GET', uri);
    InFlightRequests.begin('2', 'GET', uri);

    expect(InFlightRequests.claim('POST', uri), isNull);
    expect(InFlightRequests.claim('get', uri), '1');
    expect(InFlightRequests.claim('GET', uri), '2');
    expect(InFlightRequests.claim('GET', uri), isNull);
    expect(InFlightRequests.contains('GET', uri), isTrue);
  });

  test('the oldest request leaves after 256', () {
    for (var index = 0; index <= 256; index++) {
      InFlightRequests.begin('$index', 'GET', uri.resolve('/$index'));
    }

    expect(InFlightRequests.contains('GET', uri.resolve('/0')), isFalse);
    expect(InFlightRequests.contains('GET', uri.resolve('/1')), isTrue);
    expect(InFlightRequests.contains('GET', uri.resolve('/256')), isTrue);
  });

  test('a request expires after five minutes', () {
    InFlightRequests.begin('1', 'GET', uri);

    now = const Duration(minutes: 4, seconds: 59);
    expect(InFlightRequests.contains('GET', uri), isTrue);

    now = const Duration(minutes: 5);
    expect(InFlightRequests.contains('GET', uri), isFalse);
  });
}
