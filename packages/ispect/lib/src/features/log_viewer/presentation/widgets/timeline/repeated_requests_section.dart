import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/repeated_requests_service.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_badge.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:material_ui/material_ui.dart';

const _visibleLimit = 3;

/// The frequent calls above the timeline rows.
class RepeatedRequestsSection extends StatefulWidget {
  const RepeatedRequestsSection({
    required this.findings,
    required this.selected,
    required this.onSelect,
    required this.onShowAll,
    super.key,
  });

  final List<RepeatedRequestFinding> findings;

  /// The finding that the timeline is narrowed to, if any.
  final RepeatedRequestFinding? selected;
  final ValueChanged<RepeatedRequestFinding> onSelect;
  final VoidCallback onShowAll;

  @override
  State<RepeatedRequestsSection> createState() =>
      _RepeatedRequestsSectionState();
}

class _RepeatedRequestsSectionState extends State<RepeatedRequestsSection> {
  bool _isExpanded = false;

  void _toggle() => setState(() => _isExpanded = !_isExpanded);

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final textColor = context.appTheme.textColor;
    final findings = widget.findings;
    final selected = widget.selected;
    final isCollapsible = findings.length > _visibleLimit;
    final title = Text(
      '${l10n.frequentCalls} · ${findings.length}',
      style: context.ispectGroupTitleStyle,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ISpectConstants.rowHorizontalPadding,
        vertical: ISpectConstants.rowVerticalPadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (selected != null) ...[
            _FindingTile(finding: selected),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: widget.onShowAll,
                style: TextButton.styleFrom(
                  minimumSize: context.ispectMinButtonSize,
                ),
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  size: ISpectConstants.rowIconSize,
                ),
                label: Text(l10n.frequentCallsShowAll),
              ),
            ),
          ] else ...[
            if (isCollapsible)
              Semantics(
                container: true,
                button: true,
                expanded: _isExpanded,
                child: InkWell(
                  onTap: _toggle,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: context.ispectMinTargetSize,
                    ),
                    child: Row(
                      children: [
                        Expanded(child: title),
                        Icon(
                          _isExpanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          color: textColor,
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              Semantics(header: true, child: title),
            if (!isCollapsible || _isExpanded)
              for (final finding in findings)
                _FindingTile(
                  finding: finding,
                  onTap: () => widget.onSelect(finding),
                ),
          ],
        ],
      ),
    );
  }
}

class _FindingTile extends StatelessWidget {
  const _FindingTile({required this.finding, this.onTap});

  final RepeatedRequestFinding finding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final title = [finding.path, ?finding.operation].join(' · ');
    final details = [
      l10n.frequentCallsCount(finding.count, l10n.durationLabel(finding.span)),
      if (finding.screen case final screen?) l10n.frequentCallsScreen(screen),
      if (finding.host.isNotEmpty) finding.host,
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Semantics(
        container: true,
        button: onTap != null,
        selected: onTap == null,
        label: [finding.method, title, ...details].join(', '),
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: context.ispectCardColor,
          shape: ISpectSquircle.border(
            radius: ISpectConstants.standardBorderRadius,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: context.ispectMinTargetSize,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ISpectConstants.rowGap,
                  vertical: ISpectConstants.rowVerticalPadding,
                ),
                child: Row(
                  children: [
                    ISpectBadge(
                      label: finding.method,
                      color:
                          JsonColors.methodColorFor(
                            finding.method,
                            context.appTheme.brightness,
                          ) ??
                          context.ispectMutedColor,
                    ),
                    const Gap(ISpectConstants.rowGap),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.ispectRowTitleStyle,
                          ),
                          Text(
                            details.join(' · '),
                            style: context.ispectMetaStyle,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
