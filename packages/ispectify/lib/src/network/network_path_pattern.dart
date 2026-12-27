/// Groups and matches URL paths.
abstract final class NetworkPathPattern {
  /// Finds the ids and numbers that don't tell two paths or texts apart.
  static final RegExp idToken = RegExp(
    r'(?<![\w-])(?:'
    '[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}'
    '|0x[0-9a-f]+'
    r'|(?=[a-f]*\d)[0-9a-f]{8,}'
    r'|(?=(?:[a-z_-]*\d){3})[a-z0-9_-]{16,}'
    r')(?![\w-])'
    r'|\d+',
    caseSensitive: false,
  );

  static final _prefixedId = RegExp(r'^[A-Za-z]+[-_]\d[\d-]*$');
  static final _queryStart = RegExp('[?#]');

  /// Returns [path] with every id segment replaced by `{id}`.
  static String normalize(String path) => [
        for (final segment in path.split('/'))
          if (_isId(segment)) '{id}' else segment,
      ].join('/');

  /// Whether [path] fits [pattern], compared segment by segment.
  ///
  /// `{name}` stands for one non-empty segment, `*` for any run of characters
  /// inside a segment and a final `**` for the rest of the path. Trailing
  /// slashes and the query of [path] are ignored.
  static bool matches(String pattern, String path) {
    final expected = _segments(pattern);
    final actual = _segments(path.split(_queryStart).first);
    final isOpenEnded = expected.last == '**';
    if (isOpenEnded) expected.removeLast();
    if (isOpenEnded
        ? actual.length < expected.length
        : actual.length != expected.length) {
      return false;
    }
    for (var i = 0; i < expected.length; i++) {
      if (!_matchesSegment(expected[i], actual[i])) return false;
    }
    return true;
  }

  static bool _isId(String segment) =>
      idToken.matchAsPrefix(segment)?.end == segment.length ||
      _prefixedId.hasMatch(segment);

  static List<String> _segments(String path) {
    var end = path.length;
    while (end > 0 && path[end - 1] == '/') {
      end--;
    }
    return path.substring(0, end).split('/');
  }

  static bool _matchesSegment(String pattern, String segment) {
    if (pattern.startsWith('{') && pattern.endsWith('}')) {
      return segment.isNotEmpty;
    }
    var p = 0;
    var s = 0;
    var star = -1;
    var resume = 0;
    while (s < segment.length) {
      if (p < pattern.length && pattern[p] == '*') {
        star = p++;
        resume = s;
      } else if (p < pattern.length && pattern[p] == segment[s]) {
        p++;
        s++;
      } else if (star >= 0) {
        p = star + 1;
        s = ++resume;
      } else {
        return false;
      }
    }
    while (p < pattern.length && pattern[p] == '*') {
      p++;
    }
    return p == pattern.length;
  }
}
