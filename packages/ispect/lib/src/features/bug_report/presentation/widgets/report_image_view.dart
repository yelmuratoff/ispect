import 'dart:async';

import 'package:flutter/services.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/ispect_app_bar_title.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/common/widgets/ispect_theme_scope.dart';
import 'package:material_ui/material_ui.dart';

const double _kMaxPreviewHeight = 240;

/// Opens [provider] full screen with zoom until the user goes back.
Future<void> openReportImage(
  BuildContext context, {
  required ImageProvider provider,
  required String title,
}) {
  final model = ISpect.read(context);
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ISpectScopeController(
        model: model,
        child: _ReportImageScreen(provider: provider, title: title),
      ),
      settings: const RouteSettings(name: 'ISpect Report Image'),
    ),
  );
}

/// A picture of a report that opens full screen with zoom.
class ReportImageView extends StatefulWidget {
  const ReportImageView({
    required this.image,
    required this.semanticsLabel,
    super.key,
  });

  final ISpectReportImage image;
  final String semanticsLabel;

  @override
  State<ReportImageView> createState() => _ReportImageViewState();
}

class _ReportImageViewState extends State<ReportImageView> {
  late MemoryImage _provider = MemoryImage(widget.image.png);

  @override
  void didUpdateWidget(ReportImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.image, widget.image)) return;
    unawaited(_provider.evict());
    _provider = MemoryImage(widget.image.png);
  }

  @override
  void dispose() {
    unawaited(_provider.evict());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: kMinInteractiveDimension,
        minHeight: kMinInteractiveDimension,
        maxHeight: _kMaxPreviewHeight,
      ),
      child: AspectRatio(
        aspectRatio: widget.image.width / widget.image.height,
        child: MergeSemantics(
          child: Semantics(
            identifier: 'ispect-report-image-open',
            button: true,
            image: true,
            label: widget.semanticsLabel,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: ISpectSquircle.decoration(
                side: BorderSide(
                  color: context.appTheme.colorScheme.outlineVariant,
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipPath.shape(
                    shape: ISpectSquircle.border(),
                    child: _ReportImage(provider: _provider),
                  ),
                  Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      customBorder: ISpectSquircle.border(),
                      onTap: () => unawaited(
                        openReportImage(
                          context,
                          provider: _provider,
                          title: widget.semanticsLabel,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ReportImage extends StatelessWidget {
  const _ReportImage({required this.provider});

  final ImageProvider provider;

  @override
  Widget build(BuildContext context) => Image(
    image: provider,
    fit: BoxFit.contain,
    gaplessPlayback: true,
    excludeFromSemantics: true,
    errorBuilder: (context, _, __) => Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(8),
        child: Text(
          context.ispectL10n.reportImageInvalid,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.appTheme.textColor),
        ),
      ),
    ),
  );
}

class _ReportImageScreen extends StatefulWidget {
  const _ReportImageScreen({required this.provider, required this.title});

  final ImageProvider provider;
  final String title;

  @override
  State<_ReportImageScreen> createState() => _ReportImageScreenState();
}

class _ReportImageScreenState extends State<_ReportImageScreen> {
  static const _maxScale = 8.0;
  static const _zoomStep = 1.5;
  static const _panStep = 48.0;

  final _transform = TransformationController();
  Size _viewport = Size.zero;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _move({double zoom = 1, Offset pan = Offset.zero}) {
    final matrix = _transform.value;
    final scale = matrix.getMaxScaleOnAxis();
    final translation = matrix.getTranslation();
    final next = (scale * zoom).clamp(1.0, _maxScale);
    final center = _viewport.center(Offset.zero);
    final offset = Offset(translation.x, translation.y);
    final moved = center - (center - offset) * (next / scale) + pan;
    _transform.value = Matrix4.identity()
      ..setEntry(0, 0, next)
      ..setEntry(1, 1, next)
      ..setEntry(0, 3, moved.dx.clamp(_viewport.width * (1 - next), 0.0))
      ..setEntry(1, 3, moved.dy.clamp(_viewport.height * (1 - next), 0.0));
  }

  @override
  Widget build(BuildContext context) => ISpectThemeScope(
    child: Builder(
      builder: (context) {
        final l10n = context.ispectL10n;
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                _move(pan: const Offset(_panStep, 0)),
            const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                _move(pan: const Offset(-_panStep, 0)),
            const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                _move(pan: const Offset(0, _panStep)),
            const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                _move(pan: const Offset(0, -_panStep)),
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                unawaited(Navigator.of(context).maybePop()),
          },
          child: Focus(
            autofocus: true,
            child: Scaffold(
              backgroundColor: context.ispectThemeBackground,
              appBar: ISpectFlatAppBar(
                title: ISpectAppBarTitle(child: Text(widget.title)),
                leading: const ISpectAppBarBackButton(),
                actions: [
                  Semantics(
                    identifier: 'ispect-report-image-zoom-out',
                    child: ISpectAppBarIconButton(
                      icon: Icons.zoom_out_rounded,
                      tooltip: l10n.reportImageZoomOut,
                      onPressed: () => _move(zoom: 1 / _zoomStep),
                    ),
                  ),
                  Semantics(
                    identifier: 'ispect-report-image-zoom-in',
                    child: ISpectAppBarIconButton(
                      icon: Icons.zoom_in_rounded,
                      tooltip: l10n.reportImageZoomIn,
                      onPressed: () => _move(zoom: _zoomStep),
                    ),
                  ),
                ],
              ),
              body: SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _viewport = constraints.biggest;
                    return Semantics(
                      image: true,
                      label: widget.title,
                      child: InteractiveViewer(
                        transformationController: _transform,
                        maxScale: _maxScale,
                        child: SizedBox.expand(
                          child: _ReportImage(provider: widget.provider),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
