import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:material_ui/material_ui.dart';

/// The gRPC status name that [log] reports, or null.
String? grpcStatusOf(ISpectLogData log) {
  if (!log.isGrpc) return null;
  return switch (log.traceMeta?['grpcStatus']) {
    final String status => status,
    _ => null,
  };
}

/// The action of the ISpect network rule that changed the call behind [log].
String? networkRuleActionOf(ISpectLogData log) {
  final meta = captureISpectLogDataForEgress(
    log,
  ).additionalData?[TraceKeys.meta];
  final rule = meta is Map ? meta[NetworkJsonKeys.networkRule] : null;
  final action = rule is Map ? rule['action'] : null;
  return action is String ? action : null;
}

/// Keeps [child] and the badge of [action] on one line, with the badge as an
/// icon when the line is too narrow for its words.
class NetworkRuleRowSlot extends StatelessWidget {
  const NetworkRuleRowSlot({
    required this.action,
    required this.child,
    super.key,
  });

  final String? action;
  final Widget child;

  static const _fullBadgeMinLineWidth = 240.0;
  static const _maxBadgeWidth = 160.0;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    if (action == null) return child;
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          Expanded(child: child),
          const Gap(6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxBadgeWidth),
            child: NetworkRuleBadge(
              action: action,
              compact: constraints.maxWidth < _fullBadgeMinLineWidth,
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps [child] and the gRPC [status] on one line, with the status cut short
/// when the line has no room for its full name.
class GrpcStatusRowSlot extends StatelessWidget {
  const GrpcStatusRowSlot({
    required this.status,
    required this.color,
    required this.child,
    super.key,
  });

  final String? status;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final status = this.status;
    if (status == null) return child;
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          Expanded(child: child),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: StatusBadge(text: status, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Says in words that ISpect mocked, failed or delayed a call.
class NetworkRuleBadge extends StatelessWidget {
  const NetworkRuleBadge({
    required this.action,
    this.compact = false,
    super.key,
  });

  final String action;

  /// Shows an icon instead of the words, which stay in the tooltip and the
  /// semantics label.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final label = switch (action) {
      'respond' => context.ispectL10n.mockedByIspect,
      'fail' => context.ispectL10n.failedByIspect,
      _ => context.ispectL10n.delayedByIspect,
    };
    final color = JsonColors.statusTextColorFor(
      JsonColors.statusWarning,
      context.appTheme.brightness,
    );
    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ISpectSquircle.decoration(
          color: JsonColors.statusWarning.withValues(alpha: 0.16),
          radius: ISpectConstants.smallBorderRadius,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          child: compact
              ? Tooltip(
                  message: label,
                  excludeFromSemantics: true,
                  child: Icon(Icons.bolt_rounded, size: 14, color: color),
                )
              : Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ),
    );
  }
}

class MethodBadge extends StatelessWidget {
  const MethodBadge({required this.method, required this.color, super.key});

  final String method;

  /// Fallback color for unknown methods (e.g. the `HTTP` placeholder).
  final Color color;

  @override
  Widget build(BuildContext context) {
    final badgeColor =
        JsonColors.methodColorFor(method, Theme.of(context).brightness) ??
        color;
    return DecoratedBox(
      decoration: ISpectSquircle.decoration(
        color: badgeColor.withValues(alpha: 0.12),
        radius: ISpectConstants.smallBorderRadius,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        child: Text(
          method,
          style: TextStyle(
            color: badgeColor,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({required this.text, required this.color, super.key});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ISpectSquircle.decoration(
      color: color.withValues(alpha: 0.12),
      radius: ISpectConstants.mediumBorderRadius,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: JsonColors.statusTextColorFor(
            color,
            context.appTheme.brightness,
          ),
          fontSize: 11,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ),
  );
}

class DesktopStatusBadge extends StatelessWidget {
  const DesktopStatusBadge({required this.statusCode, super.key});

  final int statusCode;

  @override
  Widget build(BuildContext context) {
    final (color, _) = JsonColors.statusCodeColors(statusCode);
    return Semantics(
      container: true,
      label: context.ispectL10n.httpStatus(statusCode),
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ISpectSquircle.decoration(
          color: color.withValues(alpha: 0.12),
          radius: ISpectConstants.smallBorderRadius,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          child: Text(
            '$statusCode',
            style: TextStyle(
              color: JsonColors.statusTextColorFor(
                color,
                context.appTheme.brightness,
              ),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class DurationBadge extends StatelessWidget {
  const DurationBadge({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ISpectSquircle.decoration(
      color: context.appTheme.textColor.withValues(alpha: 0.06),
      radius: ISpectConstants.smallBorderRadius,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      child: Text(
        text,
        style: TextStyle(
          color: context.appTheme.textColor.withValues(alpha: 0.7),
          fontSize: 11,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ),
  );
}

class PendingBadge extends StatelessWidget {
  const PendingBadge({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ISpectSquircle.decoration(
      color: JsonColors.statusWarning.withValues(alpha: 0.12),
      radius: ISpectConstants.smallBorderRadius,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      child: Text(
        label,
        style: TextStyle(
          color: JsonColors.statusTextColorFor(
            JsonColors.statusWarning,
            context.appTheme.brightness,
          ),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

class DetailChip extends StatelessWidget {
  const DetailChip({
    required this.label,
    required this.color,
    required this.onTap,
    this.icon = Icons.open_in_new_rounded,
    this.iconOnly = false,
    this.dense = false,
    this.selected,
    super.key,
  });

  final String label;
  final Color color;
  final VoidCallback? onTap;
  final IconData icon;
  final bool iconOnly;
  final bool dense;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final feedbackInset =
        (context.ispectMinTargetSize - ISpectConstants.actionControlHeight) / 2;
    final content = Padding(
      padding: iconOnly
          ? const EdgeInsets.all(4)
          : const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (!iconOnly) ...[
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Gap(4),
          ],
          Icon(
            icon,
            size: iconOnly ? 14 : 12,
            color: color.withValues(alpha: 0.85),
          ),
        ],
      ),
    );

    final chip = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Ink(
        decoration: ISpectSquircle.decoration(
          color: color.withValues(alpha: 0.08),
          radius: ISpectConstants.mediumBorderRadius,
        ),
        child: dense
            ? ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: ISpectConstants.iconButtonDimension,
                ),
                child: content,
              )
            : iconOnly
            ? content
            : SizedBox(
                height: ISpectConstants.actionControlHeight,
                child: content,
              ),
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          excludeFromSemantics: true,
          customBorder: ISpectSquircle.insetBorder(
            radius: ISpectConstants.mediumBorderRadius,
            insets: iconOnly || dense
                ? EdgeInsets.zero
                : EdgeInsets.symmetric(vertical: feedbackInset),
          ),
          onTap: onTap,
          child: iconOnly
              ? Tooltip(message: label, child: chip)
              : dense
              ? chip
              : ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: context.ispectMinTargetSize,
                  ),
                  child: Center(widthFactor: 1, child: chip),
                ),
        ),
      ),
    );
  }
}

class SmallActionIcon extends StatelessWidget {
  const SmallActionIcon({
    required this.icon,
    required this.color,
    required this.onPressed,
    this.tooltip,
    super.key,
  });

  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip ?? '',
    onTap: onPressed,
    child: Tooltip(
      message: tooltip ?? '',
      excludeFromSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          excludeFromSemantics: true,
          customBorder: ISpectSquircle.border(
            radius: ISpectConstants.smallBorderRadius,
          ),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.all(4.5),
            child: Icon(icon, size: 15, color: color.withValues(alpha: 0.6)),
          ),
        ),
      ),
    ),
  );
}
