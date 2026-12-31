import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/screen_size.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/floating_control.dart';
import 'package:material_ui/material_ui.dart';

/// Floating control that jumps between the errors in the log list.
class ErrorNavigator extends StatelessWidget {
  const ErrorNavigator({
    required this.position,
    required this.total,
    required this.onPrevious,
    required this.onNext,
    super.key,
  });

  static const double height = FloatingControl.height;

  /// Place of the focused error among [total], or null when none is focused.
  final int? position;
  final int total;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final isDesktop = context.screenSize.isDesktop;
    return FloatingControl(
      children: [
        FloatingControlButton(
          identifier: 'ispect-previous-error',
          icon: Icons.keyboard_arrow_up_rounded,
          label: l10n.previousError,
          shortcut: isDesktop ? 'Shift+E' : null,
          onTap: onPrevious,
        ),
        _ErrorPosition(position: position, total: total),
        FloatingControlButton(
          identifier: 'ispect-next-error',
          icon: Icons.keyboard_arrow_down_rounded,
          label: l10n.nextError,
          shortcut: isDesktop ? 'E' : null,
          onTap: onNext,
        ),
      ],
    );
  }
}

class _ErrorPosition extends StatelessWidget {
  const _ErrorPosition({required this.position, required this.total});

  final int? position;
  final int total;

  @override
  Widget build(BuildContext context) {
    const icon = Icon(
      Icons.error_outline_rounded,
      size: 16,
      color: JsonColors.statusError,
    );
    final position = this.position;
    if (position == null) return icon;
    return Semantics(
      container: true,
      liveRegion: true,
      excludeSemantics: true,
      label: context.ispectL10n.errorPosition(position, total),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const Gap(4),
          Text(
            '$position/$total',
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.5),
            style: TextStyle(
              color: context.appTheme.textColor,
              fontSize: ISpectFontSize.body,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
