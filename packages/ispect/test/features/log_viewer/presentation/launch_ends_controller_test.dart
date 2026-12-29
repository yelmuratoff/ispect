import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/features/log_viewer/presentation/launch_ends_controller.dart';

import '../../../helpers/fake_launch_end_source.dart';

const _launch = '01JAAAAAAAAAAAAAAAAAAAAAAA';

void main() {
  final newest = LaunchEnd(
    kind: LaunchEndKind.nativeCrash,
    endedAt: DateTime(2024, 3, 2, 10),
    launchId: _launch,
  );
  final older = LaunchEnd(
    kind: LaunchEndKind.killed,
    endedAt: DateTime(2024, 3, 2, 9),
    launchId: _launch,
  );
  final unmatched = LaunchEnd(
    kind: LaunchEndKind.crash,
    endedAt: DateTime(2024, 3, 2, 8),
  );

  test('options keep the source', () {
    final source = FakeLaunchEndSource();
    final options = ISpectOptions(launchEnds: source);

    expect(const ISpectOptions().launchEnds, isNull);
    expect(options.copyWith().launchEnds, same(source));
    expect(const ISpectOptions().copyWith(launchEnds: source), options);
    expect(options, isNot(const ISpectOptions()));
    expect(options.hashCode, ISpectOptions(launchEnds: source).hashCode);
  });

  group('LaunchEndsController', skip: !kISpectEnabled, () {
    late ISpectLogger logger;

    setUp(() {
      logger = ISpectLogger(
        options: ISpectLoggerOptions(useConsoleLogs: false),
      );
      ISpect.initialize(logger);
    });
    tearDown(ISpect.dispose);

    test('maps the newest end of each launch by its ID', () async {
      final controller = LaunchEndsController(
        FakeLaunchEndSource(ends: [newest, older, unmatched], last: newest),
      );
      addTearDown(controller.dispose);

      await controller.load();

      expect(controller.byLaunchId, {_launch: newest});
      expect(controller.lastLaunch, newest);
    });

    test('does nothing without a source', () async {
      final controller = LaunchEndsController(null);
      addTearDown(controller.dispose);

      await controller.load();
      await controller.clear();

      expect(controller.byLaunchId, isEmpty);
      expect(controller.lastLaunch, isNull);
    });

    test('forgets the ends when they are cleared', () async {
      final source = FakeLaunchEndSource(ends: [newest], last: newest);
      final controller = LaunchEndsController(source);
      addTearDown(controller.dispose);
      await controller.load();

      await controller.clear();

      expect(source.clearCalls, 1);
      expect(controller.byLaunchId, isEmpty);
      expect(controller.lastLaunch, isNull);
    });

    test('logs a source that throws', () async {
      final controller = LaunchEndsController(FakeLaunchEndSource(fails: true));
      addTearDown(controller.dispose);

      await controller.load();
      await controller.clear();

      expect(
        logger.history.map((log) => log.message),
        containsAll([
          'Failed to load how earlier launches ended',
          'Failed to forget how earlier launches ended',
        ]),
      );
    });

    test('drops an answer that arrives after dispose', () async {
      final gate = Completer<void>();
      final source = FakeLaunchEndSource(ends: [newest], last: newest)
        ..gate = gate;
      var changes = 0;
      final controller = LaunchEndsController(source)
        ..addListener(() => changes++);

      final load = controller.load();
      controller.dispose();
      gate.complete();
      await load;

      expect(changes, 0);
      expect(controller.lastLaunch, isNull);
    });
  });
}
