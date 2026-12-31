import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:material_ui/material_ui.dart';

/// A card in a list that opens another screen, with a chevron at its end.
class ISpectNavRow extends StatelessWidget {
  const ISpectNavRow({
    required this.title,
    required this.onTap,
    this.icon,
    this.subtitle,
    this.isLoading = false,
    this.identifier,
    super.key,
  });

  final String title;

  /// `null` when there is nothing to open; the chevron is then absent.
  final VoidCallback? onTap;
  final IconData? icon;
  final Widget? subtitle;

  /// Whether the row shows progress in place of the chevron.
  final bool isLoading;

  /// A stable handle for UI automation, never announced.
  final String? identifier;

  @override
  Widget build(BuildContext context) => ISpectBorderedSurface(
    backgroundColor: context.ispectCardColor,
    padding: EdgeInsets.zero,
    child: Material(
      type: MaterialType.transparency,
      child: Semantics(
        identifier: identifier,
        button: onTap != null,
        child: ListTile(
          contentPadding: const EdgeInsetsDirectional.only(start: 16, end: 12),
          leading: icon == null ? null : Icon(icon),
          title: Text(title),
          subtitle: subtitle,
          trailing: isLoading
              ? SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: context.ispectL10n.loading,
                  ),
                )
              : onTap == null
              ? null
              : const ISpectChevron(),
          onTap: onTap,
        ),
      ),
    ),
  );
}

/// The arrow of a row that opens something.
class ISpectChevron extends StatelessWidget {
  const ISpectChevron({super.key});

  @override
  Widget build(BuildContext context) => Icon(
    Icons.chevron_right_rounded,
    size: 20,
    color: context.appTheme.textColor.withValues(alpha: 0.7),
  );
}
