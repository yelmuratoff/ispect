import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:material_ui/material_ui.dart';

/// Says why there is nothing to show and what to do about it.
class ISpectEmptyView extends StatelessWidget {
  const ISpectEmptyView({
    required this.icon,
    required this.title,
    this.badgeIcon,
    this.hint,
    this.action,
    this.isError = false,
    super.key,
  });

  final IconData icon;
  final IconData? badgeIcon;
  final String title;
  final String? hint;
  final Widget? action;

  /// Whether the content failed to load; the title is then announced.
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final scheme = context.appTheme.colorScheme;
    final onSurface = scheme.onSurface;
    final cardColor = context.ispectRowCardColor;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 56),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 80,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: cardColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: onSurface.withValues(alpha: 0.15)),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      icon,
                      size: 36,
                      color: isError
                          ? scheme.error
                          : onSurface.withValues(alpha: 0.4),
                    ),
                    if (badgeIcon != null)
                      PositionedDirectional(
                        end: 12,
                        bottom: 12,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: cardColor,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            badgeIcon,
                            size: 24,
                            color: onSurface.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Gap(16),
            Semantics(
              liveRegion: isError,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: context.appTheme.textTheme.titleMedium?.copyWith(
                  color: onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (hint case final hint?) ...[
              const Gap(6),
              Text(
                hint,
                style: context.appTheme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (action case final action?) ...[const Gap(12), action],
          ],
        ),
      ),
    );
  }
}
