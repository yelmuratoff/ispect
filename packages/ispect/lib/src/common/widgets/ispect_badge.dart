import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:material_ui/material_ui.dart';

/// A short fact on a tint of its color, such as a method, a status or a
/// duration.
class ISpectBadge extends StatelessWidget {
  const ISpectBadge({
    required this.label,
    required Color this.color,
    this.icon,
    this.semanticsLabel,
    super.key,
  });

  /// A badge without a meaning of its own color.
  const ISpectBadge.neutral({
    required this.label,
    this.icon,
    this.semanticsLabel,
    super.key,
  }) : color = null;

  static const _padding = EdgeInsets.symmetric(horizontal: 6, vertical: 2);

  final String label;

  /// The color that the badge stands for, or null for a neutral badge.
  final Color? color;

  /// Replaces [label], which stays in a tooltip and the semantics.
  final IconData? icon;

  /// What a screen reader says instead of [label].
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final color = this.color;
    final foreground = color == null
        ? context.ispectMutedColor
        : JsonColors.statusTextColorFor(color, context.appTheme.brightness);
    final icon = this.icon;
    final badge = DecoratedBox(
      decoration: ISpectSquircle.decoration(
        color: color == null
            ? context.ispectSubtleBorderColor
            : color.withValues(alpha: ISpectConstants.badgeTintOpacity),
        radius: ISpectConstants.smallBorderRadius,
      ),
      child: Padding(
        padding: _padding,
        child: icon == null
            ? Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.ispectMetaStyle.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              )
            : Tooltip(
                message: label,
                excludeFromSemantics: true,
                child: Icon(
                  icon,
                  size: ISpectConstants.badgeIconSize,
                  color: foreground,
                ),
              ),
      ),
    );
    if (semanticsLabel == null && icon == null) return badge;
    return Semantics(
      container: true,
      label: semanticsLabel ?? label,
      excludeSemantics: true,
      child: badge,
    );
  }
}
