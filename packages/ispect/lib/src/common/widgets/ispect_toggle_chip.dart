import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:material_ui/material_ui.dart';

/// A log type that a tap turns on or off.
class ISpectToggleChip extends StatelessWidget {
  const ISpectToggleChip({
    required this.icon,
    required this.color,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.semanticsLabel,
    super.key,
  });

  final IconData icon;
  final Color color;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  /// What a screen reader says instead of [label].
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: isSelected,
    label: semanticsLabel ?? label,
    excludeSemantics: true,
    onTap: onTap,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        customBorder: ISpectSquircle.border(
          radius: ISpectConstants.largeBorderRadius,
        ),
        child: AnimatedContainer(
          duration: context.ispectMotion(ISpectMotion.quick),
          curve: ISpectMotion.standardCurve,
          decoration: ISpectSquircle.decoration(
            color: isSelected
                ? color.withValues(alpha: ISpectConstants.badgeTintOpacity)
                : context.ispectRowCardColor,
            radius: ISpectConstants.largeBorderRadius,
            side: BorderSide(
              color: isSelected
                  ? color.withValues(alpha: 0.4)
                  : context.ispectSubtleBorderColor,
            ),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: ISpectConstants.rowGap,
            vertical: ISpectConstants.rowVerticalPadding,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: ISpectConstants.badgeIconSize, color: color),
              const Gap(ISpectConstants.standardGap),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: ISpectFontSize.title,
                    fontWeight: FontWeight.w500,
                    color: isSelected
                        ? context.appTheme.textColor
                        : context.ispectMutedColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
