// ignore_for_file: inference_failure_on_function_return_type, avoid_positional_boolean_parameters

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/bottom_sheet_header.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/settings/compact_toggle_grid.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/settings/toggle_spec.dart';
import 'package:material_ui/material_ui.dart';

class ISpectFilterSheet extends StatelessWidget {
  const ISpectFilterSheet({
    required this.controller,
    required this.counts,
    required this.uniqTitles,
    required this.onToggleTitle,
    required this.onClearAllFilters,
    this.scrollController,
    super.key,
  });

  final ISpectViewController controller;
  final Map<String, int> counts;
  final List<String?> uniqTitles;
  final Function(String title, bool selected) onToggleTitle;
  final VoidCallback onClearAllFilters;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final iSpect = ISpect.read(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final canClearFilters = controller.hasClearableFilters;

        return ListView(
          controller: scrollController,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          children: [
            const ISpectDragHandle(),
            ISpectBottomSheetHeader(
              title: context.ispectL10n.filters,
              icon: Icons.tune_rounded,
            ),
            const Gap(12),

            // Search mode toggle
            _SearchModeSection(
              searchMode: controller.searchMode,
              onChanged: (mode) => controller.searchMode = mode,
            ),

            // Log type chips
            if (uniqTitles.isNotEmpty) ...[
              const Gap(4),
              ISpectSectionLabel(title: context.ispectL10n.logTypes),
              _LogTypeChipsWrap(
                counts: counts,
                uniqTitles: uniqTitles,
                selectedTitles: controller.filter.logTypeKeys,
                onToggle: onToggleTitle,
                theme: iSpect.theme,
              ),
            ],

            if (canClearFilters)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      onClearAllFilters();
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                    label: Text(context.ispectL10n.clearAllFilters),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.appTheme.colorScheme.error,
                      side: BorderSide(
                        color: context.appTheme.colorScheme.error.withValues(
                          alpha: 0.3,
                        ),
                      ),
                      shape: ISpectSquircle.border(),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ),
            _DisplaySection(controller: controller),
            const Gap(16),
          ],
        );
      },
    );
  }
}

class _DisplaySection extends StatelessWidget {
  const _DisplaySection({required this.controller});

  final ISpectViewController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final canGroupRepeats =
        controller.sortColumn == LogSortColumn.time &&
        ISpect.read(context).options.logBuilder == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ISpectSectionLabel(title: l10n.settingsDisplay),
        CompactToggleGrid(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          tiles: [
            ToggleSpec(
              title: l10n.reverseLogs,
              icon: Icons.swap_vert_rounded,
              enabled: controller.isLogOrderReversed,
              onChanged: (_) => controller.toggleLogOrder(),
            ),
            ToggleSpec(
              title: l10n.groupHttpLogs,
              icon: Icons.merge_type_rounded,
              enabled: controller.groupHttpLogs,
              onChanged: (_) => controller.toggleGroupHttpLogs(),
            ),
            ToggleSpec(
              title: l10n.groupRepeatedLogs,
              icon: Icons.repeat_rounded,
              enabled: controller.groupRepeatedLogs,
              canEdit: canGroupRepeats,
              onChanged: (_) => controller.toggleGroupRepeatedLogs(),
            ),
            ToggleSpec(
              title: l10n.expandLogs,
              icon: Icons.unfold_more_rounded,
              enabled: controller.expandedLogs,
              onChanged: (_) => controller.toggleExpandedLogs(),
            ),
            ToggleSpec(
              title: l10n.relativeTime,
              icon: Icons.schedule_rounded,
              enabled: controller.useRelativeTime,
              onChanged: (_) => controller.toggleTimestampFormat(),
            ),
            ToggleSpec(
              title: l10n.compactUrls,
              icon: Icons.link_off_rounded,
              enabled: controller.compactNetworkUrls,
              onChanged: (_) => controller.toggleCompactNetworkUrls(),
            ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Search mode segmented control
// ---------------------------------------------------------------------------

class _SearchModeSection extends StatelessWidget {
  const _SearchModeSection({required this.searchMode, required this.onChanged});

  final SearchMode searchMode;
  final ValueChanged<SearchMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final primaryColor = context.ispectPrimaryColor;
    final borderColor = context.ispectFaintBorderColor;
    final isLargeText = MediaQuery.textScalerOf(context).scale(10) > 13;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ISpectSectionLabel(title: context.ispectL10n.searchMode),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<SearchMode>(
              direction: isLargeText ? Axis.vertical : Axis.horizontal,
              segments: [
                ButtonSegment<SearchMode>(
                  value: SearchMode.highlight,
                  icon: Icon(
                    Icons.manage_search_rounded,
                    size: 18,
                    color: searchMode == SearchMode.highlight
                        ? primaryColor
                        : null,
                  ),
                  label: Text(context.ispectL10n.searchModeHighlight),
                ),
                ButtonSegment<SearchMode>(
                  value: SearchMode.filter,
                  icon: Icon(
                    Icons.filter_list_rounded,
                    size: 18,
                    color: searchMode == SearchMode.filter
                        ? primaryColor
                        : null,
                  ),
                  label: Text(context.ispectL10n.searchModeFilter),
                ),
              ],
              selected: {searchMode},
              onSelectionChanged: (selected) => onChanged(selected.first),
              style: SegmentedButton.styleFrom(
                side: BorderSide(color: borderColor),
                shape: ISpectSquircle.border(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Log type chips (Wrap layout inside bottom sheet)
// ---------------------------------------------------------------------------

class _LogTypeChipsWrap extends StatelessWidget {
  const _LogTypeChipsWrap({
    required this.counts,
    required this.uniqTitles,
    required this.selectedTitles,
    required this.onToggle,
    required this.theme,
  });

  final Map<String, int> counts;
  final List<String?> uniqTitles;
  final Set<String> selectedTitles;
  final Function(String title, bool selected) onToggle;
  final ISpectTheme theme;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: List.generate(uniqTitles.length, (index) {
        final title = uniqTitles[index];
        final count = counts[title] ?? 0;
        final typeColor =
            theme.getTypeColor(context, key: title) ?? Colors.grey;
        final typeIcon = theme.getTypeIcon(context, key: title);

        return _LogTypeChip(
          key: ValueKey('log-type-chip-$title'),
          title: theme.getTypeTitle(context, key: title) ?? title ?? '',
          count: count,
          isSelected: selectedTitles.contains(title),
          typeColor: typeColor,
          typeIcon: typeIcon,
          onSelected: (selected) => onToggle(title ?? '', selected),
        );
      }),
    ),
  );
}

class _LogTypeChip extends StatelessWidget {
  const _LogTypeChip({
    required this.title,
    required this.count,
    required this.isSelected,
    required this.typeColor,
    required this.typeIcon,
    required this.onSelected,
    super.key,
  });

  final String title;
  final int count;
  final bool isSelected;
  final Color typeColor;
  final IconData typeIcon;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final cardColor = context.ispectRowCardColor;
    final borderColor = context.ispectFaintBorderColor;

    return Semantics(
      toggled: isSelected,
      label: '$title ($count)',
      excludeSemantics: true,
      onTap: () => onSelected(!isSelected),
      child: GestureDetector(
        excludeFromSemantics: true,
        onTap: () => onSelected(!isSelected),
        child: AnimatedContainer(
          duration: ISpectMotion.short,
          curve: ISpectMotion.standardCurve,
          decoration: ISpectSquircle.decoration(
            color: isSelected ? typeColor.withValues(alpha: 0.1) : cardColor,
            radius: ISpectConstants.largeBorderRadius,
            side: BorderSide(
              color: isSelected
                  ? typeColor.withValues(alpha: 0.4)
                  : borderColor,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(typeIcon, size: 14, color: typeColor),
              const Gap(6),
              Flexible(
                child: Text(
                  '$count  $title',
                  style: TextStyle(
                    fontSize: ISpectFontSize.title,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected
                        ? typeColor
                        : context.appTheme.textTheme.bodyMedium?.color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
