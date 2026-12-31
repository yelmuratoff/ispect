import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:material_ui/material_ui.dart';

/// A squircle, subtly bordered container used as the visual shell for tiles,
/// chips, hint rows, and action cards across ISpect.
///
/// Keeps the continuous-corner radius, neutral 0.08 alpha border, and optional
/// ripple in one place so every tile-like surface reads as one design system.
class ISpectBorderedSurface extends StatelessWidget {
  const ISpectBorderedSurface({
    required this.child,
    this.onTap,
    this.onLongPress,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 1,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    this.borderRadius = const BorderRadius.all(
      Radius.circular(ISpectConstants.cardBorderRadius),
    ),
    this.semanticsLabel,
    this.semanticsIdentifier,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Surface color. Defaults to [BuildContext.ispectCardColor] for tappable
  /// tiles and stays transparent when the tile is non-interactive (passes
  /// through whatever sits behind).
  final Color? backgroundColor;

  /// Border tint. Defaults to [BuildContext.ispectSubtleBorderColor].
  final Color? borderColor;

  /// Border width. Defaults to 1; bump it (e.g. 1.2) to emphasise a selected
  /// or active state.
  final double borderWidth;

  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;

  /// What a screen reader announces for the tap region instead of [child].
  final String? semanticsLabel;

  /// A stable handle for UI automation, never announced.
  final String? semanticsIdentifier;

  bool get _isInteractive => onTap != null || onLongPress != null;

  @override
  Widget build(BuildContext context) {
    final resolvedBg =
        backgroundColor ??
        (_isInteractive ? context.ispectCardColor : Colors.transparent);
    final resolvedBorder = borderColor ?? context.ispectSubtleBorderColor;

    final shape = ISpectSquircle.borderOf(borderRadius);

    final shell = DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape.copyWith(
          side: BorderSide(color: resolvedBorder, width: borderWidth),
        ),
      ),
      child: Padding(padding: padding, child: child),
    );

    if (!_isInteractive) {
      return Material(color: resolvedBg, shape: shape, child: shell);
    }

    final inkWell = InkWell(
      excludeFromSemantics: semanticsLabel != null,
      onTap: onTap,
      onLongPress: onLongPress,
      customBorder: shape,
      child: semanticsLabel == null ? shell : ExcludeSemantics(child: shell),
    );

    return Material(
      color: resolvedBg,
      shape: shape,
      child: semanticsLabel == null && semanticsIdentifier == null
          ? inkWell
          : Semantics(
              container: true,
              button: true,
              identifier: semanticsIdentifier,
              label: semanticsLabel,
              onTap: onTap,
              onLongPress: onLongPress,
              child: inkWell,
            ),
    );
  }
}
