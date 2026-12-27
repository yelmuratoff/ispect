import 'package:ispectify/ispectify.dart';
import 'package:meta/meta.dart';

/// Requests a client adapter is already recording, so a lower capture layer
/// does not record them a second time.
///
/// It holds at most 256 requests, the oldest leaving first, and forgets one
/// after five minutes.
abstract final class InFlightRequests {
  static const _capacity = 256;
  static const _lifetime = Duration(minutes: 5);
  static final Stopwatch _clock = Stopwatch()..start();
  static final Map<String, _InFlightRequest> _requests = {};

  /// Replaces the monotonic clock in tests.
  @visibleForTesting
  static Duration Function()? debugElapsed;

  static Duration get _now => debugElapsed?.call() ?? _clock.elapsed;

  /// Registers the request [id] until [end] is called with it.
  static void begin(String id, String method, Uri uri) {
    if (!kISpectEnabled) return;
    _requests.remove(id);
    while (_requests.length >= _capacity) {
      _requests.remove(_requests.keys.first);
    }
    _requests[id] = (
      method: method.toUpperCase(),
      uri: uri.removeFragment(),
      startedAt: _now,
      claimed: false,
    );
  }

  /// Returns the id of the oldest request with this [method] and [uri] that no
  /// earlier call returned, or `null` when there is none.
  ///
  /// A lower capture layer calls [end] with it when the transport finishes, for
  /// adapters that are not told about a failure.
  static String? claim(String method, Uri uri) {
    if (!kISpectEnabled || _requests.isEmpty) return null;
    for (final MapEntry(key: id, value: request) in _matching(method, uri)) {
      if (request.claimed) continue;
      _requests[id] = (
        method: request.method,
        uri: request.uri,
        startedAt: request.startedAt,
        claimed: true,
      );
      return id;
    }
    return null;
  }

  /// Forgets the request [id].
  static void end(String id) {
    if (!kISpectEnabled) return;
    _requests.remove(id);
  }

  /// Whether a request with this [method] and [uri] is registered.
  static bool contains(String method, Uri uri) {
    if (!kISpectEnabled || _requests.isEmpty) return false;
    return _matching(method, uri).isNotEmpty;
  }

  static List<MapEntry<String, _InFlightRequest>> _matching(
    String method,
    Uri uri,
  ) {
    final expired = _now - _lifetime;
    _requests.removeWhere((_, request) => request.startedAt <= expired);
    final wantedMethod = method.toUpperCase();
    final wantedUri = uri.removeFragment();
    return [
      for (final entry in _requests.entries)
        if (entry.value.method == wantedMethod && entry.value.uri == wantedUri)
          entry,
    ];
  }
}

typedef _InFlightRequest = ({
  String method,
  Uri uri,
  Duration startedAt,
  bool claimed,
});
