// ignore_for_file: implementation_imports

import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/utils/resource_limits.dart';
import 'package:ispect/src/features/replay/screen_recorder.dart';
import 'package:ispect/src/features/screen_capture/screen_capture.dart';
import 'package:material_ui/material_ui.dart';

const _scrollOffset = Offset(0, -1200);
const _scrollDuration = Duration(milliseconds: 1500);
const _rounds = 2;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets(
    'profiles a scrolling list with screen recording off and on',
    (tester) async {
      expect(
        kISpectEnabled,
        isTrue,
        reason: 'Run with --dart-define=ISPECT_ENABLED=true',
      );

      final hostKey = GlobalKey();
      final recordTimes = <Duration>[];
      late final ScreenRecorder recorder;
      recorder = ScreenRecorder(
        capture: _TimedCapture(
          root: () {
            if (!recorder.canRecord) return null;
            final renderObject = hostKey.currentContext?.findRenderObject();
            return renderObject is RenderBox ? renderObject : null;
          },
          onCapture: (recordTime) {
            if (recorder.isStarted) recordTimes.add(recordTime);
          },
        ),
        isHostVisible: () => true,
        maxBytes: ISpectResourceLimits.current.maxExportDocumentBytes ~/ 8,
      );
      addTearDown(recorder.stop);

      await tester.pumpWidget(_ScrollingApp(hostKey: hostKey));
      await tester.pumpAndSettle();
      await _warmUp(tester);

      final results = <String, Object>{};
      for (var round = 1; round <= _rounds; round++) {
        for (final isRecording in [false, true]) {
          final name =
              'screen-recording-${isRecording ? 'on' : 'off'}-round-$round';
          await _resetScroll(tester);
          recordTimes.clear();
          binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
          if (isRecording) recorder.start();

          final timings = <FrameTiming>[];
          void collect(List<FrameTiming> batch) => timings.addAll(batch);
          binding.addTimingsCallback(collect);
          await binding.watchPerformance(
            () async {
              await _exerciseScroll(tester);
              await _exerciseScroll(tester);
            },
            reportKey: name,
          );
          binding.removeTimingsCallback(collect);

          if (isRecording) {
            expect(recordTimes, isNotEmpty);
            expect(recorder.framesBetween(null, DateTime.now()), isNotEmpty);
          }
          recorder.stop();

          results[name] = <String, Object>{
            'total-span-p90-us': _percentile(
              [for (final timing in timings) timing.totalSpan],
              0.9,
            ),
            'record-time-us': [
              for (final time in recordTimes) time.inMicroseconds,
            ],
            'record-time-median-us': _percentile(recordTimes, 0.5),
            'record-time-worst-us': _percentile(recordTimes, 1),
          };
        }
      }

      final reportData = binding.reportData ?? <String, dynamic>{};
      reportData['screen-recording'] = results;
      binding.reportData = reportData;
    },
    skip: kDebugMode,
  );
}

int _percentile(List<Duration> values, double fraction) {
  if (values.isEmpty) return 0;
  final sorted = [...values]..sort();
  return sorted[((sorted.length - 1) * fraction).round()].inMicroseconds;
}

Future<void> _warmUp(WidgetTester tester) async {
  await _exerciseScroll(tester);
  await _resetScroll(tester);
}

Future<void> _resetScroll(WidgetTester tester) async {
  tester.state<ScrollableState>(find.byType(Scrollable)).position.jumpTo(0);
  await tester.pumpAndSettle();
}

Future<void> _exerciseScroll(WidgetTester tester) async {
  final list = find.byType(ListView);
  expect(list, findsOneWidget);

  await tester.timedDrag(list, _scrollOffset, _scrollDuration);
  await tester.timedDrag(list, -_scrollOffset, _scrollDuration);
}

class _TimedCapture extends ScreenCapture {
  _TimedCapture({required super.root, required this.onCapture});

  final ValueChanged<Duration> onCapture;

  @override
  Future<CapturedScreen?> take({
    required double pixelRatio,
    required int maxBytes,
    bool requestFrame = true,
  }) async {
    final captured = await super.take(
      pixelRatio: pixelRatio,
      maxBytes: maxBytes,
      requestFrame: requestFrame,
    );
    if (captured != null) onCapture(captured.recordTime);
    return captured;
  }
}

class _ScrollingApp extends StatelessWidget {
  const _ScrollingApp({required this.hostKey});

  final GlobalKey hostKey;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: RepaintBoundary(
        key: hostKey,
        child: Scaffold(
          appBar: AppBar(title: const Text('Screen recording benchmark')),
          body: ListView.builder(
            itemCount: 200,
            itemBuilder: (context, index) => Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text('Order $index'),
                subtitle: Text('Created for customer $index, awaiting payment'),
                trailing: const Icon(Icons.chevron_right),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
