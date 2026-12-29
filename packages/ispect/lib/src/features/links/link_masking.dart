import 'package:ispect/ispect.dart';

typedef MaskedLink = ({
  String text,
  List<({String name, String value})> parameters,
});

/// A link as it may be shown and logged.
MaskedLink maskLink(Uri link) {
  final masker = _LinkMasker();
  final text = masker.mask(link);
  return (text: text, parameters: List.unmodifiable(masker.parameters));
}

final class _LinkMasker {
  static final _assignment = RegExp('(?<![^/&;?#=])([^/&;?#=]+)=');
  static const _probe = 'value';

  final parameters = <({String name, String value})>[];

  String mask(Uri link) => [
    if (link.hasScheme) '${link.scheme}:',
    if (link.hasAuthority) '//${_host(link.host)}',
    if (link.hasPort) ':${link.port}',
    _path(link.path),
    if (link.hasQuery) '?${_pairs(link.query)}',
    if (link.hasFragment) '#${_fragment(link.fragment)}',
  ].join();

  String _host(String host) {
    final text = _encodedText(host);
    return host.contains(':') ? '[$text]' : text;
  }

  String _path(String path) => _pieces(path, Uri.decodeComponent);

  String _fragment(String fragment) => fragment.contains('=')
      ? _pieces(fragment, Uri.decodeQueryComponent)
      : _path(fragment);

  String _pieces(String source, String Function(String) decode) => source
      .split('&')
      .map((piece) {
        try {
          return _assignments(decode(piece));
        } on Object {
          return defaultPlaceholder;
        }
      })
      .join('&');

  /// A sensitive value runs to the end of [source], so that a token holding
  /// `/`, `=` or an encoded `&` does not leave its tail behind.
  String _assignments(String source, {bool record = true}) {
    final matches = _assignment.allMatches(source).toList();
    if (matches.isEmpty) return _text(source);
    final output = StringBuffer(
      _text(source.substring(0, matches.first.start)),
    );
    for (var index = 0; index < matches.length; index++) {
      final match = matches[index];
      final rawName = match.group(1)!;
      final isSensitive = _value(rawName, _probe) != _probe;
      final isLast = isSensitive || index == matches.length - 1;
      final nextStart = isLast ? source.length : matches[index + 1].start;
      final end = !isLast && nextStart > match.end ? nextStart - 1 : nextStart;
      final name = _text(rawName);
      final value = _value(rawName, source.substring(match.end, end));
      if (record) parameters.add((name: name, value: value));
      output
        ..write('$name=$value')
        ..write(source.substring(end, nextStart));
      if (isSensitive) break;
    }
    return output.toString();
  }

  String _pairs(String source) => source.split('&').map(_pair).join('&');

  String _pair(String pair) {
    final separator = pair.indexOf('=');
    if (separator < 0) return _text(_decoded(pair) ?? defaultPlaceholder);
    final decodedName = _decoded(pair.substring(0, separator));
    final decodedValue = _decoded(pair.substring(separator + 1));
    final name = _text(decodedName ?? defaultPlaceholder);
    final value = decodedName == null || decodedValue == null
        ? defaultPlaceholder
        : _value(decodedName, _assignments(decodedValue, record: false));
    parameters.add((name: name, value: value));
    return '$name=$value';
  }

  String? _decoded(String text) {
    try {
      return Uri.decodeQueryComponent(text);
    } on Object {
      return null;
    }
  }

  String _encodedText(String text) {
    try {
      return _text(Uri.decodeComponent(text));
    } on Object {
      return defaultPlaceholder;
    }
  }

  String _value(String name, String value) {
    if (!ISpectRedaction.enabled) return value;
    try {
      final masked = ISpectRedaction.resolveService().redact(
        value,
        keyName: name,
      );
      return masked is String ? _text(masked) : defaultPlaceholder;
    } on Object {
      return defaultPlaceholder;
    }
  }

  String _text(String text) {
    if (!ISpectRedaction.enabled) return text;
    try {
      final redacted = ISpectRedaction.resolveService().redactForExport(text);
      return redacted is String ? redacted : defaultPlaceholder;
    } on Object {
      return defaultPlaceholder;
    }
  }
}
