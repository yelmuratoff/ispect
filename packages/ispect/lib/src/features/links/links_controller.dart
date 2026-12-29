import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/links/link_masking.dart';

/// A link opened during this launch.
final class RecentLink {
  const RecentLink({required this.link, required this.masked});

  final Uri link;
  final MaskedLink masked;
}

/// Opens links through the app and remembers the last ones.
final class LinksController extends ChangeNotifier {
  static const _maxRecent = 20;

  final List<RecentLink> _recent = [];
  FutureOr<void> Function(Uri link)? _onOpenLink;
  bool _disposed = false;

  FutureOr<void> Function(Uri link)? get onOpenLink => _onOpenLink;

  set onOpenLink(FutureOr<void> Function(Uri link)? value) {
    if (!kISpectEnabled) return;
    _onOpenLink = value;
  }

  /// Newest first.
  List<RecentLink> get recent => List.unmodifiable(_recent);

  /// Null when [text] is neither a full link nor a path that starts with `/`.
  static Uri? parse(String text) {
    final trimmed = text.trim();
    final link = Uri.tryParse(trimmed);
    if (link == null) return null;
    return link.hasScheme || trimmed.startsWith('/') ? link : null;
  }

  /// Completes with false when the app could not open [link].
  Future<bool> open(Uri link) async {
    final open = _onOpenLink;
    if (!kISpectEnabled || open == null) return true;
    final masked = maskLink(link);
    _recent
      ..removeWhere((recent) => recent.link == link)
      ..insert(0, RecentLink(link: link, masked: masked));
    if (_recent.length > _maxRecent) _recent.removeLast();
    _notify();
    ISpect.loggerIfInitialized?.appChange(
      'ISpect opened link ${masked.text}',
      source: AppChangeSource.link,
    );
    try {
      await open(link);
      return true;
    } on Object catch (error, stackTrace) {
      ISpect.loggerIfInitialized?.handle(
        exception: StateError(
          'ISpect could not open a link (${error.runtimeType})',
        ),
        stackTrace: stackTrace,
      );
      return false;
    }
  }

  void clear() {
    _recent.clear();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
