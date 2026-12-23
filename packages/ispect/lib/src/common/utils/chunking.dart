import 'dart:math';

typedef ChunkHandler<T> = void Function(Iterable<T> chunk);

/// Utilities for consistent chunked/batched processing across the codebase.
class Chunking {
  /// Yields copies of fixed-size chunks. The last chunk may be smaller.
  static Iterable<Iterable<T>> chunks<T>(List<T> list, int size) sync* {
    if (size <= 0) {
      throw ArgumentError.value(size, 'size', 'must be positive');
    }
    for (var i = 0; i < list.length; i += size) {
      yield list.sublist(i, min(i + size, list.length));
    }
  }

  /// Cooperatively yields to the event loop every [everyChunks] iterations.
  static Future<void> yieldEvery(int processedChunks, int everyChunks) async {
    if (everyChunks <= 0) return;
    if (processedChunks % everyChunks == 0) {
      await Future<void>.delayed(Duration.zero);
    }
  }
}

final class EventLoopSlice {
  static const _limit = Duration(milliseconds: 4);

  final Stopwatch _elapsed = Stopwatch()..start();

  bool get isSpent => _elapsed.elapsed >= _limit;

  Future<void> renew() async {
    await Future<void>.delayed(Duration.zero);
    _elapsed.reset();
  }
}
