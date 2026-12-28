import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:ispectify/ispectify.dart' show kISpectEnabled;

/// Controls what ISpect screenshots and replays show of [child]. It changes
/// nothing on the live screen.
///
/// By default the whole region is covered. With [masked] set to false, text,
/// images and custom painting below are shown as they are; use it for static
/// content only. Text fields, platform views, textures and a masked
/// [ISpectMask] further down stay covered. Inside a covered region,
/// `masked: false` shows nothing.
///
/// Returns [child] unchanged when ISpect is disabled.
final class ISpectMask extends StatelessWidget {
  const ISpectMask({required this.child, this.masked = true, super.key});

  final Widget child;
  final bool masked;

  @override
  Widget build(BuildContext context) =>
      kISpectEnabled ? _MaskRegion(masked: masked, child: child) : child;
}

final class _MaskRegion extends SingleChildRenderObjectWidget {
  const _MaskRegion({required this.masked, required Widget super.child});

  final bool masked;

  @override
  RenderISpectMask createRenderObject(BuildContext context) =>
      RenderISpectMask(masked: masked);

  @override
  void updateRenderObject(BuildContext context, RenderISpectMask renderObject) {
    renderObject.masked = masked;
  }
}

/// Marks a region for the masked capture and paints like a plain proxy.
final class RenderISpectMask extends RenderProxyBox {
  RenderISpectMask({required this.masked});

  bool masked;
}
