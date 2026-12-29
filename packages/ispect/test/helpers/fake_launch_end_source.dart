import 'dart:async';

import 'package:ispect/ispect.dart';

final class FakeLaunchEndSource implements LaunchEndSource {
  FakeLaunchEndSource({this.ends = const [], this.last, this.fails = false});

  List<LaunchEnd> ends;
  LaunchEnd? last;
  bool fails;
  Completer<void>? gate;
  int loadCalls = 0;
  int lastLaunchCalls = 0;
  int clearCalls = 0;

  @override
  Future<List<LaunchEnd>> load() async {
    loadCalls++;
    if (fails) throw StateError('journal unreadable');
    await gate?.future;
    return ends;
  }

  @override
  Future<LaunchEnd?> lastLaunch() async {
    lastLaunchCalls++;
    return last;
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    if (fails) throw StateError('journal locked');
    ends = const [];
    last = null;
  }
}
