import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/settings/toggle_spec.dart';
import 'package:material_ui/material_ui.dart';

class SettingsTileGrid extends StatelessWidget {
  const SettingsTileGrid({
    required this.children,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    super.key,
  });

  static const double _gap = ISpectConstants.standardGap;

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final fitsTwo =
            constraints.maxWidth >=
            ISpectConstants.settingsTileMinWidth * 2 + _gap;
        final tileWidth = fitsTwo
            ? (constraints.maxWidth - _gap) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final child in children)
              SizedBox(width: tileWidth, child: child),
          ],
        );
      },
    ),
  );
}

class CompactToggleGrid extends StatelessWidget {
  const CompactToggleGrid({
    required this.tiles,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
    super.key,
  });

  final List<ToggleSpec> tiles;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => SettingsTileGrid(
    padding: padding,
    children: [for (final spec in tiles) CompactToggleRow(spec: spec)],
  );
}

class CompactToggleRow extends StatelessWidget {
  const CompactToggleRow({required this.spec, super.key});

  final ToggleSpec spec;

  @override
  Widget build(BuildContext context) {
    final textColor = context.appTheme.textColor;

    final disabled = !spec.canEdit;
    final enabled = spec.enabled;
    final onTap = disabled ? null : () => spec.onChanged(!enabled);

    return Opacity(
      opacity: disabled ? 0.45 : 1,
      child: Semantics(
        enabled: !disabled,
        toggled: enabled,
        label: spec.title,
        onTap: onTap,
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: context.ispectMinTargetSize),
          child: ISpectBorderedSurface(
            onTap: onTap,
            borderRadius: const BorderRadius.all(
              Radius.circular(ISpectConstants.largeBorderRadius),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(spec.icon, size: 16, color: context.ispectMutedColor),
                const Gap(10),
                Expanded(
                  child: Text(
                    spec.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: context.appTheme.textTheme.labelMedium?.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w500,
                      fontSize: ISpectFontSize.title,
                    ),
                  ),
                ),
                const Gap(8),
                IgnorePointer(
                  child: SizedBox(
                    height: 24,
                    child: FittedBox(
                      child: Switch(value: enabled, onChanged: (_) {}),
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
}
