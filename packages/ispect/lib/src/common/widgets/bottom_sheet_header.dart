import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/screen_size.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_icon_badge.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:material_ui/material_ui.dart';

/// Title block shared by bottom sheets and dialogs: optional icon badge,
/// title, optional subtitle.
class _HeaderTitleSection extends StatelessWidget {
  const _HeaderTitleSection({
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;

  /// Optional tint for the icon badge. Defaults to the theme's primary color.
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final textColor = context.appTheme.textColor;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          ISpectIconBadge(icon: icon!, color: iconColor),
          const Gap(12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: context.appTheme.textTheme.titleLarge?.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: context.appTheme.textTheme.bodySmall?.copyWith(
                    color: textColor.withValues(alpha: 0.7),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Reusable header widget for bottom sheets with icon, title, subtitle,
/// and close button.
class ISpectBottomSheetHeader extends StatelessWidget {
  const ISpectBottomSheetHeader({
    required this.title,
    super.key,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.onClose,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;

  /// Optional tint for the icon badge. Defaults to the theme's primary color.
  final Color? iconColor;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _HeaderTitleSection(
            title: title,
            subtitle: subtitle,
            icon: icon,
            iconColor: iconColor,
          ),
        ),
        IconButton(
          onPressed: onClose ?? () => Navigator.pop(context),
          tooltip: context.ispectL10n.close,
          style: IconButton.styleFrom(
            backgroundColor: context.appTheme.colorScheme.onSurface.withValues(
              alpha: 0.06,
            ),
            shape: ISpectSquircle.border(
              radius: ISpectConstants.standardBorderRadius,
            ),
          ),
          icon: Icon(
            Icons.close_rounded,
            color: context.appTheme.textColor.withValues(alpha: 0.7),
            size: 20,
          ),
        ),
      ],
    ),
  );
}

/// Dialog title row mirroring [ISpectBottomSheetHeader] without a close
/// button (dialogs surface dismissal through action buttons instead).
class ISpectDialogHeader extends StatelessWidget {
  const ISpectDialogHeader({
    required this.title,
    super.key,
    this.subtitle,
    this.icon,
    this.iconColor,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;

  /// Optional tint for the icon badge. Defaults to the theme's primary color.
  final Color? iconColor;

  @override
  Widget build(BuildContext context) => _HeaderTitleSection(
    title: title,
    subtitle: subtitle,
    icon: icon,
    iconColor: iconColor,
  );
}

/// A small drag indicator bar for bottom sheets.
class ISpectDragHandle extends StatelessWidget {
  const ISpectDragHandle({super.key});

  @override
  Widget build(BuildContext context) {
    // Drag handle only makes sense for phone bottom sheets, not dialogs.
    // Keep equivalent top spacing for dialogs.
    if (!context.screenSize.isPhone) return const SizedBox(height: 16);

    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.appTheme.colorScheme.onSurface.withValues(
              alpha: 0.2,
            ),
            borderRadius: const BorderRadius.all(Radius.circular(2)),
          ),
          child: const SizedBox(width: 36, height: 4),
        ),
      ),
    );
  }
}

/// The label of a group of content in a sheet or on a screen.
///
/// Pass [trailing] to add a right-aligned action (e.g. "Select all"); the
/// label then renders as a baseline-aligned [Row].
class ISpectSectionLabel extends StatelessWidget {
  const ISpectSectionLabel({
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 8),
    super.key,
  });

  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final label = Semantics(
      header: true,
      child: Text(
        title,
        style: context.appTheme.textTheme.titleSmall?.copyWith(
          color: context.appTheme.textColor.withValues(alpha: 0.7),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return Padding(
      padding: padding,
      child: trailing == null
          ? label
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: label),
                trailing!,
              ],
            ),
    );
  }
}

/// A styled action button for bottom sheets (icon + label chip).
class ISpectSheetActionButton extends StatelessWidget {
  const ISpectSheetActionButton({
    required this.icon,
    required this.label,
    this.onPressed,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onPressed == null ? 0.4 : 1.0,
    child: ISpectBorderedSurface(
      onTap: onPressed,
      semanticsLabel: label,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: context.ispectPrimaryColor),
          const Gap(8),
          Flexible(
            child: Text(
              label,
              style: context.appTheme.textTheme.labelMedium?.copyWith(
                color: context.appTheme.textColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
