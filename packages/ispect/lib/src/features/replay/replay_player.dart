import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/report_image_view.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/steps/step_tile.dart';
import 'package:ispect/src/features/replay/replay_controller.dart';
import 'package:ispect_list/ispect_list.dart';
import 'package:material_ui/material_ui.dart';

/// The width from which the player stands beside the steps.
const double replayWideWidth = 840;

/// The widest content of a screen that shows a replay.
const double replayContentMaxWidth = 1200;

const double _kPinnedMinScreenHeight = 480;
const double _kPinnedHeightShare = 0.45;
const double _kUnpinnedMinHeight = 240;
const Duration _kScrollHold = Duration(seconds: 3);

typedef ReplayFrameDecoder = Future<ui.Image> Function(Uint8List png);

Future<ui.Image> decodeReplayFrame(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

/// The picture of the current frame with the controls of the replay.
class ReplayPlayer extends StatefulWidget {
  const ReplayPlayer({
    required this.controller,
    this.autofocus = false,
    this.decode = decodeReplayFrame,
    super.key,
  });

  final ReplayController controller;
  final bool autofocus;
  final ReplayFrameDecoder decode;

  @override
  State<ReplayPlayer> createState() => _ReplayPlayerState();
}

class _ReplayPlayerState extends State<ReplayPlayer> {
  final _focus = FocusNode(debugLabel: 'ISpect replay');
  ui.Image? _image;
  ISpectReplayFrame? _requested;
  bool _isDecoding = false;
  bool _hasFailed = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_decodeCurrent);
    _focus.addListener(_onFocusChanged);
    unawaited(_decodeCurrent());
  }

  @override
  void didUpdateWidget(ReplayPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller)) return;
    oldWidget.controller.removeListener(_decodeCurrent);
    widget.controller.addListener(_decodeCurrent);
    unawaited(_decodeCurrent());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.of(context)?.isCurrent ?? true) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.pause();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_decodeCurrent);
    _focus.dispose();
    _image?.dispose();
    super.dispose();
  }

  void _onFocusChanged() => setState(() {});

  Future<void> _decodeCurrent() async {
    if (_isDecoding) return;
    _isDecoding = true;
    while (mounted) {
      final frame = widget.controller.frame;
      if (frame == null || identical(frame, _requested)) break;
      _requested = frame;
      ui.Image? image;
      try {
        image = await widget.decode(frame.image.png);
      } on Object {
        image = null;
      }
      if (!mounted) {
        image?.dispose();
        return;
      }
      final previous = _image;
      setState(() {
        _hasFailed = image == null;
        _image = image ?? previous;
      });
      if (image != null) previous?.dispose();
    }
    _isDecoding = false;
  }

  void _toggle() {
    final controller = widget.controller;
    controller.isPlaying ? controller.pause() : controller.play();
  }

  static String _time(DateTime time) => [
    time.hour,
    time.minute,
    time.second,
  ].map((part) => part.toString().padLeft(2, '0')).join(':');

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.space): _toggle},
    child: Focus(
      focusNode: _focus,
      autofocus: widget.autofocus,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Column(
          children: [
            Expanded(child: _buildPicture(context)),
            ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => _buildControls(context),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _enlarge(BuildContext context) async {
    final frame = widget.controller.frame;
    if (frame == null) return;
    widget.controller.pause();
    final provider = MemoryImage(frame.image.png);
    await openReportImage(
      context,
      provider: provider,
      title: context.ispectL10n.replayTitle,
    );
    unawaited(provider.evict());
  }

  Widget _buildPicture(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: _buildFrame(context)),
      if (_image != null)
        PositionedDirectional(
          top: 8,
          end: 8,
          child: Semantics(
            identifier: 'ispect-replay-enlarge',
            child: IconButton.filledTonal(
              icon: const Icon(Icons.zoom_out_map_rounded),
              tooltip: context.ispectL10n.replayEnlarge,
              onPressed: () => unawaited(_enlarge(context)),
            ),
          ),
        ),
    ],
  );

  Widget _buildFrame(BuildContext context) {
    final l10n = context.ispectL10n;
    final scheme = context.appTheme.colorScheme;
    final hasFocus = _focus.hasPrimaryFocus;
    return Semantics(
      identifier: 'ispect-replay-picture',
      container: true,
      image: true,
      label: l10n.replayTitle,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _focus.requestFocus,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: ISpectSquircle.decoration(
            side: BorderSide(
              color: hasFocus ? scheme.primary : scheme.outlineVariant,
              width: hasFocus ? 2 : 1,
            ),
          ),
          child: SizedBox.expand(
            child: _image == null && _hasFailed
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        l10n.reportImageInvalid,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.appTheme.textColor),
                      ),
                    ),
                  )
                : RawImage(image: _image, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }

  Widget _buildControls(BuildContext context) {
    final l10n = context.ispectL10n;
    final color = context.appTheme.textColor;
    final controller = widget.controller;
    final frames = controller.frames;
    final count = frames.length;
    final last = math.max(0, count - 1);
    final shown = controller.frame;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MergeSemantics(
          child: Semantics(
            identifier: 'ispect-replay-slider',
            child: Slider(
              value: controller.frameIndex.toDouble(),
              max: last.toDouble(),
              divisions: last == 0 ? null : last,
              semanticFormatterCallback: (value) {
                final index = value.round();
                return l10n.replayFrameValue(
                  _time(frames[index].time),
                  index + 1,
                  count,
                );
              },
              onChanged: controller.canPlay
                  ? (value) => controller.seekToFrame(value.round())
                  : null,
            ),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _button(
              identifier: 'ispect-replay-previous-step',
              icon: Icons.skip_previous_rounded,
              tooltip: l10n.replayPreviousStep,
              onPressed: controller.hasPreviousStep
                  ? controller.previousStep
                  : null,
            ),
            _button(
              identifier: 'ispect-replay-play',
              icon: controller.isPlaying
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
              tooltip: controller.isPlaying
                  ? l10n.replayPause
                  : l10n.replayPlay,
              onPressed: controller.canPlay ? _toggle : null,
            ),
            _button(
              identifier: 'ispect-replay-next-step',
              icon: Icons.skip_next_rounded,
              tooltip: l10n.replayNextStep,
              onPressed: controller.hasNextStep ? controller.nextStep : null,
            ),
            if (shown != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  _time(shown.time),
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    color: color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _button({
    required String identifier,
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) => Semantics(
    identifier: identifier,
    child: IconButton(
      style: IconButton.styleFrom(
        minimumSize: Size.square(context.ispectMinTargetSize),
        tapTargetSize: context.ispectTapTargetSize,
        visualDensity: VisualDensity.standard,
        foregroundColor: context.appTheme.textColor,
      ),
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon),
    ),
  );
}

/// A replay next to its steps.
class ReplayLayout extends StatefulWidget {
  const ReplayLayout({
    required this.frames,
    required this.steps,
    this.header = const [],
    this.onOpenStep,
    this.autofocus = false,
    this.startAt,
    super.key,
  });

  final List<ISpectReplayFrame> frames;
  final List<SessionStep> steps;

  /// Slivers shown above the steps.
  final List<Widget> header;

  /// What a tap on a step does, or null when it does nothing.
  final VoidCallback? Function(SessionStep step)? onOpenStep;

  final bool autofocus;

  /// The moment shown first, or null for the beginning.
  final DateTime? startAt;

  @override
  State<ReplayLayout> createState() => _ReplayLayoutState();
}

class _ReplayLayoutState extends State<ReplayLayout> {
  final _scroll = ScrollController();
  final _list = ListController();
  final _playerKey = GlobalKey();
  late ReplayController _controller = _createController();
  Timer? _scrollHold;
  int? _followedStep;
  bool _wasPlaying = false;
  bool _isPlayerScrolled = false;

  bool get _hasFrames => widget.frames.isNotEmpty;

  ReplayController _createController() =>
      ReplayController(frames: widget.frames, steps: widget.steps)
        ..addListener(_followStep);

  @override
  void initState() {
    super.initState();
    final startAt = widget.startAt;
    if (startAt == null) return;
    _controller.seekToTime(startAt);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToStep(_controller.stepIndex);
    });
  }

  @override
  void didUpdateWidget(ReplayLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.frames, widget.frames) &&
        identical(oldWidget.steps, widget.steps)) {
      return;
    }
    _controller.dispose();
    _controller = _createController();
    _followedStep = null;
    _wasPlaying = false;
  }

  @override
  void dispose() {
    _scrollHold?.cancel();
    _controller.dispose();
    _scroll.dispose();
    _list.dispose();
    super.dispose();
  }

  void _followStep() {
    final step = _controller.stepIndex;
    final isPlaying = _controller.isPlaying;
    final hasStarted = isPlaying && !_wasPlaying;
    final follows = isPlaying || _wasPlaying;
    _wasPlaying = isPlaying;
    if (step == _followedStep && !hasStarted) return;
    _followedStep = step;
    if (!follows || (_scrollHold?.isActive ?? false)) return;
    _scrollToStep(step);
  }

  void _scrollToStep(int? step) {
    if (step == null || _isPlayerScrolled) return;
    if (!_list.isAttached || !_scroll.hasClients) return;
    _list.jumpToItem(index: step, scrollController: _scroll, alignment: 0.5);
  }

  void _showMoment(int index) {
    _controller.seekToStep(index);
    if (_isPlayerScrolled && _scroll.hasClients) _scroll.jumpTo(0);
  }

  bool _onScroll(ScrollNotification notification) {
    final isByPerson = switch (notification) {
      UserScrollNotification(:final direction) =>
        direction != ScrollDirection.idle,
      ScrollUpdateNotification(:final dragDetails) => dragDetails != null,
      _ => false,
    };
    if (isByPerson) {
      _scrollHold?.cancel();
      _scrollHold = Timer(_kScrollHold, () {});
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final isWide = constraints.maxWidth >= replayWideWidth;
      final isPinned =
          MediaQuery.sizeOf(context).height >= _kPinnedMinScreenHeight;
      _isPlayerScrolled = !isWide && !isPinned && _hasFrames;
      if (!_hasFrames) return _buildSteps();
      final player = ReplayPlayer(
        key: _playerKey,
        controller: _controller,
        autofocus: widget.autofocus,
      );

      if (isWide) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: player),
            Expanded(child: _buildSteps()),
          ],
        );
      }
      if (isPinned) {
        return Column(
          children: [
            SizedBox(
              height: constraints.maxHeight * _kPinnedHeightShare,
              child: player,
            ),
            Expanded(child: _buildSteps()),
          ],
        );
      }
      return _buildSteps(
        leading: SliverToBoxAdapter(
          child: SizedBox(
            height: math.max(constraints.maxHeight, _kUnpinnedMinHeight),
            child: player,
          ),
        ),
      );
    },
  );

  Widget _buildSteps({Widget? leading}) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            ?leading,
            ...widget.header,
            SuperSliverList.builder(
              listController: _list,
              itemCount: widget.steps.length,
              itemBuilder: (context, index) {
                final step = widget.steps[index];
                return ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) => StepTile(
                    number: index + 1,
                    step: step,
                    isSelected: _controller.stepIndex == index,
                    onTap: widget.onOpenStep?.call(step),
                    onShowMoment: _hasFrames ? () => _showMoment(index) : null,
                  ),
                );
              },
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
          ],
        ),
      );
}

/// The replay of a draft on its own screen. Place it below an
/// [ISpectScopeController].
///
/// With [canPickFrame], the screen offers to take the shown frame and pops with
/// its [ISpectReportImage].
class ReplayScreen extends StatefulWidget {
  const ReplayScreen({
    required this.frames,
    required this.steps,
    this.canPickFrame = false,
    this.startAt,
    super.key,
  });

  final List<ISpectReplayFrame> frames;
  final List<SessionStep> steps;
  final bool canPickFrame;

  /// The moment shown first, or null for the beginning.
  final DateTime? startAt;

  @override
  State<ReplayScreen> createState() => _ReplayScreenState();
}

class _ReplayScreenState extends State<ReplayScreen> {
  final _layout = GlobalKey<_ReplayLayoutState>();

  void _pickFrame() {
    final frame = _layout.currentState?._controller.frame;
    if (frame != null) Navigator.of(context).pop(frame.image);
  }

  @override
  Widget build(BuildContext context) => ISpectThemeScope(
    child: Builder(
      builder: (context) => Scaffold(
        backgroundColor: context.ispectThemeBackground,
        appBar: ISpectFlatAppBar(
          title: ISpectAppBarTitle(child: Text(context.ispectL10n.replayTitle)),
          leading: const ISpectAppBarBackButton(),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: replayContentMaxWidth,
              ),
              child: Column(
                children: [
                  Expanded(
                    child: ReplayLayout(
                      key: _layout,
                      frames: widget.frames,
                      steps: widget.steps,
                      autofocus: true,
                      startAt: widget.startAt,
                    ),
                  ),
                  if (widget.canPickFrame) _UseFrameButton(onTap: _pickFrame),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _UseFrameButton extends StatelessWidget {
  const _UseFrameButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Semantics(
      identifier: 'ispect-replay-use-frame',
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: Size.fromHeight(context.ispectMinButtonSize.height),
        ),
        onPressed: onTap,
        icon: const Icon(Icons.check_rounded),
        label: Text(context.ispectL10n.bugReportUseFrame),
      ),
    ),
  );
}
