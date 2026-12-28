/// Times [action] three times and returns the fastest run, so a pause of a
/// loaded machine does not count as slow code.
Duration fastestRun(void Function() action) {
  Duration time() {
    final stopwatch = Stopwatch()..start();
    action();
    return stopwatch.elapsed;
  }

  return [time(), time(), time()].reduce((a, b) => a < b ? a : b);
}
