import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

void main() {
  group('graphqlOperationName', () {
    test('reads operationName of a map or JSON body', () {
      expect(graphqlOperationName({'operationName': 'Cart'}), 'Cart');
      expect(graphqlOperationName('{"operationName":"Cart"}'), 'Cart');
    });

    test('reads the name from the query', () {
      expect(
        graphqlOperationName({'query': 'query Cart { items }'}),
        'Cart',
      );
      expect(
        graphqlOperationName({'query': '# query Old\nmutation Add { add }'}),
        'Add',
      );
    });

    test('returns null without a named operation', () {
      expect(graphqlOperationName({'query': '{ me }'}), isNull);
      expect(
        graphqlOperationName({'query': '{ search { query text } }'}),
        isNull,
      );
      expect(graphqlOperationName('{"query":'), isNull);
      expect(graphqlOperationName(null), isNull);
    });

    test('returns the first name of a batch', () {
      expect(
        graphqlOperationName([
          {'query': '{ me }'},
          {'query': 'subscription Feed { feed }'},
          {'operationName': 'Cart'},
        ]),
        'Feed',
      );
    });
  });
}
