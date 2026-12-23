import 'package:flutter/services.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/screen_size.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:material_ui/material_ui.dart';

/// Floating control that jumps between the errors in the log list.
class ErrorNavigator extends StatelessWidget {
  const ErrorNavigator({
    required this.onPrevious,
    required this.onNext,
    super.key,
  });

  static const double height = kMinInteractiveDimension;

  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final isDesktop = context.screenSize.isDesktop;
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            top: 4,
            bottom: 4,
            child: Material(
              color: context.ispectRowCardColor,
              shape: ISpectSquircle.border(
                side: BorderSide(color: context.ispectSubtleBorderColor),
              ),
              elevation: 2,
              shadowColor: Colors.black26,
            ),
          ),
          Shortcuts(
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _JumpButton(
                  identifier: 'ispect-previous-error',
                  icon: Icons.keyboard_arrow_up_rounded,
                  label: l10n.previousError,
                  shortcut: isDesktop ? 'Shift+E' : null,
                  onTap: onPrevious,
                ),
                const Icon(
                  Icons.error_outline_rounded,
                  size: 16,
                  color: JsonColors.statusError,
                ),
                _JumpButton(
                  identifier: 'ispect-next-error',
                  icon: Icons.keyboard_arrow_down_rounded,
                  label: l10n.nextError,
                  shortcut: isDesktop ? 'E' : null,
                  onTap: onNext,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _JumpButton extends StatelessWidget {
  const _JumpButton({
    required this.identifier,
    required this.icon,
    required this.label,
    required this.shortcut,
    required this.onTap,
  });

  final String identifier;
  final IconData icon;
  final String label;
  final String? shortcut;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    identifier: identifier,
    button: true,
    label: label,
    onTap: onTap,
    child: Tooltip(
      message: shortcut == null ? label : '$label ($shortcut)',
      excludeFromSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkResponse(
          excludeFromSemantics: true,
          radius: 20,
          onTap: onTap,
          child: SizedBox.square(
            dimension: kMinInteractiveDimension,
            child: Icon(
              icon,
              size: 22,
              color: context.appTheme.colorScheme.onSurface.withValues(
                alpha: 0.7,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
