import 'package:ispectify/ispectify.dart';
import 'package:test/test.dart';

void main() {
  group('NetworkPathPattern.normalize', () {
    test('replaces id segments', () {
      expect(NetworkPathPattern.normalize('/users/42'), '/users/{id}');
      expect(
        NetworkPathPattern.normalize(
          '/carts/123e4567-e89b-12d3-a456-426614174000/items',
        ),
        '/carts/{id}/items',
      );
      expect(NetworkPathPattern.normalize('/orders/ord_12'), '/orders/{id}');
    });

    test('keeps words that contain digits', () {
      expect(NetworkPathPattern.normalize('/v2/users'), '/v2/users');
    });
  });

  group('NetworkPathPattern.matches', () {
    test('matches a placeholder against one segment', () {
      expect(NetworkPathPattern.matches('/users/{id}', '/users/42'), isTrue);
      expect(
        NetworkPathPattern.matches('/users/{id}', '/users/42/orders'),
        isFalse,
      );
      expect(NetworkPathPattern.matches('/a/{id}/b', '/a//b'), isFalse);
    });

    test('matches the rest with a final double star', () {
      expect(NetworkPathPattern.matches('/files/**', '/files/a/b'), isTrue);
      expect(NetworkPathPattern.matches('/files/**', '/other/a'), isFalse);
    });

    test('matches a star inside a segment', () {
      expect(NetworkPathPattern.matches('/img-*.png', '/img-1.png'), isTrue);
      expect(NetworkPathPattern.matches('/img-*.png', '/img-1.jpg'), isFalse);
    });

    test('ignores a trailing slash and the query', () {
      expect(NetworkPathPattern.matches('/users/', '/users'), isTrue);
      expect(NetworkPathPattern.matches('/users', '/users/?page=2'), isTrue);
    });

    test('does not backtrack catastrophically', () {
      final pattern = '/${'*' * 200}b';

      expect(NetworkPathPattern.matches(pattern, '/${'a' * 5000}'), isFalse);
    });
  });
}
