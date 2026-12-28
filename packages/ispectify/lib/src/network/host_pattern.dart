bool fitsHostPattern(String pattern, String host) {
  final expected = pattern.toLowerCase();
  final actual = host.toLowerCase();
  if (!expected.startsWith('*.')) return actual == expected;
  final suffix = expected.substring(1);
  return actual.length > suffix.length && actual.endsWith(suffix);
}
