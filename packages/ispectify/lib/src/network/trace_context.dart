import 'dart:math';

import 'package:ispectify/ispectify.dart';
import 'package:ispectify/src/network/host_pattern.dart';

/// Names the hosts that may receive a `traceparent` header.
final class TraceContextPolicy {
  const TraceContextPolicy({this.hosts = const []});

  /// Host names, compared ignoring case. `*.example.com` fits subdomains only.
  final List<String> hosts;

  /// Whether a request to [uri] may carry trace context.
  ///
  /// Requires `https`, or `http` to a loopback host. Always false without
  /// `ISPECT_ENABLED`.
  bool allows(Uri uri) =>
      kISpectEnabled &&
      (uri.isScheme('https') ||
          uri.isScheme('http') && _isLoopback(uri.host)) &&
      hosts.any((pattern) => fitsHostPattern(pattern, uri.host));

  static final RegExp _loopbackIPv4 = RegExp(r'^127(\.\d{1,3}){3}$');

  static bool _isLoopback(String host) =>
      host == 'localhost' || host == '::1' || _loopbackIPv4.hasMatch(host);
}

final Random _secureRandom = Random.secure();

/// Returns a new W3C Trace Context `traceparent` value with the sampled flag.
String generateTraceparent([Random? random]) {
  final source = random ?? _secureRandom;
  return '00-${_traceHex(source, 32)}-${_traceHex(source, 16)}-01';
}

String _traceHex(Random random, int length) {
  final hex = [
    for (var i = 0; i < length; i++) random.nextInt(16).toRadixString(16),
  ].join();
  return hex.contains(RegExp('[^0]')) ? hex : '${hex.substring(1)}1';
}
