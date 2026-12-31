import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/floating_control.dart';
import 'package:material_ui/material_ui.dart';

/// Indicator shown when new logs arrive while user is scrolled away.
class NewLogsIndicator extends StatelessWidget {
  const NewLogsIndicator({
    required this.onTap,
    this.pointUp = false,
    super.key,
  });

  /// Least height of the tap target around the button.
  static const double height = kMinInteractiveDimension;

  final VoidCallback onTap;
  final bool pointUp;

  @override
  Widget build(BuildContext context) {
    final primary = context.ispectPrimaryColor;

    return Center(
      child: Semantics(
        container: true,
        identifier: 'ispect-new-logs',
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: height),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Material(
                color: primary,
                shape: ISpectSquircle.border(
                  radius: ISpectConstants.snackbarBorderRadius,
                ),
                elevation: 4,
                shadowColor: Colors.black26,
                child: InkWell(
                  customBorder: ISpectSquircle.border(
                    radius: ISpectConstants.snackbarBorderRadius,
                  ),
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          pointUp
                              ? Icons.arrow_upward_rounded
                              : Icons.arrow_downward_rounded,
                          size: 14,
                          color: context.appTheme.colorScheme.onPrimary,
                        ),
                        const Gap(6),
                        Flexible(
                          child: Text(
                            context.ispectL10n.newLogs,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: ISpectFontSize.body,
                              fontWeight: FontWeight.w600,
                              color: context.appTheme.colorScheme.onPrimary,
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
        ),
      ),
    );
  }
}

/// FAB for scrolling to top or bottom of the logs list.
class ScrollToEdgeFab extends StatelessWidget {
  const ScrollToEdgeFab({
    required this.onPressed,
    required this.isAtBottom,
    super.key,
  });

  final VoidCallback onPressed;
  final bool isAtBottom;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    return FloatingControl(
      children: [
        FloatingControlButton(
          identifier: 'ispect-scroll-to-edge',
          icon: isAtBottom
              ? Icons.keyboard_arrow_up_rounded
              : Icons.keyboard_arrow_down_rounded,
          label: isAtBottom ? l10n.scrollToTop : l10n.scrollToBottom,
          onTap: onPressed,
        ),
      ],
    );
  }
}
