import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/ispect_flat_app_bar.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:material_ui/material_ui.dart';

class ISpectFilterButton extends StatelessWidget {
  const ISpectFilterButton({
    required this.hasActiveState,
    required this.onPressed,
    this.activeFilterCount = 0,
    super.key,
  });

  final bool hasActiveState;

  /// Number of explicitly-selected filters (e.g. log type chips).
  final int activeFilterCount;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final primaryColor = context.ispectPrimaryColor;
    final hasCount = activeFilterCount > 0;
    final label = context.ispectL10n.filters;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: label,
          onPressed: onPressed,
          color: hasActiveState ? primaryColor : null,
          style: ispectToolbarButtonStyle(context).copyWith(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            backgroundColor: WidgetStatePropertyAll(
              hasActiveState
                  ? primaryColor.withValues(alpha: 0.12)
                  : context.ispectCardColor,
            ),
            side: WidgetStatePropertyAll(
              BorderSide(color: context.ispectSubtleBorderColor),
            ),
          ),
          icon: Icon(Icons.tune_rounded, semanticLabel: label),
        ),
        if (hasCount)
          Positioned(
            top: -2,
            right: -2,
            child: IgnorePointer(
              child: _FilterCountBadge(
                label: activeFilterCount > 9 ? '9+' : '$activeFilterCount',
                color: primaryColor,
              ),
            ),
          )
        else if (hasActiveState)
          Positioned(
            top: 6,
            right: 6,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: primaryColor,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox(width: 6, height: 6),
              ),
            ),
          ),
      ],
    );
  }
}

class _FilterCountBadge extends StatelessWidget {
  const _FilterCountBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final onColor =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return Container(
      constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.all(Radius.circular(7)),
        border: Border.all(
          color: context.appTheme.scaffoldBackgroundColor,
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: onColor,
          fontSize: ISpectFontSize.counter,
          fontWeight: FontWeight.w700,
          height: 1.1,
        ),
      ),
    );
  }
}
