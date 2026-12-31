/// Limits how long a loop holds the event loop before it lets frames and input
/// through.
final class EventLoopSlice {
  static const _limit = Duration(milliseconds: 4);

  final Stopwatch _elapsed = Stopwatch()..start();

  bool get isSpent => _elapsed.elapsed >= _limit;

  Future<void> renew() async {
    await Future<void>.delayed(Duration.zero);
    _elapsed.reset();
  }
}
