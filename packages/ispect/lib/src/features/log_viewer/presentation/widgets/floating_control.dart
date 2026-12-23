import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:material_ui/material_ui.dart';

/// Raised surface for controls that float over the log list.
class FloatingControl extends StatelessWidget {
  const FloatingControl({required this.children, super.key});

  static const double height = kMinInteractiveDimension;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Material(
              color: context.ispectRowCardColor,
              shape: ISpectSquircle.border(
                side: BorderSide(color: context.ispectSubtleBorderColor),
              ),
              elevation: 2,
              shadowColor: Colors.black26,
            ),
          ),
        ),
        Row(mainAxisSize: MainAxisSize.min, children: children),
      ],
    ),
  );
}

/// Icon button that fills the touch target of a [FloatingControl].
class FloatingControlButton extends StatelessWidget {
  const FloatingControlButton({
    required this.identifier,
    required this.icon,
    required this.label,
    required this.onTap,
    this.shortcut,
    super.key,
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
