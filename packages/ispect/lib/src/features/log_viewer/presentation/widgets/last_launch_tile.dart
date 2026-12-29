import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/extensions/datetime.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:material_ui/material_ui.dart';

/// Says why the launch before this one ended.
class LastLaunchTile extends StatelessWidget {
  const LastLaunchTile({
    required this.end,
    required this.isOpening,
    required this.onTap,
    super.key,
  });

  final LaunchEnd end;
  final bool isOpening;

  /// `null` when there are no logs to open.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final subtle = theme.textTheme.bodySmall?.copyWith(
      color: theme.textColor.withValues(alpha: 0.6),
    );
    return Semantics(
      identifier: 'ispect-launch-last',
      child: ListTile(
        dense: true,
        title: Text(
          context.ispectL10n.lastLaunch,
          style: theme.textTheme.titleSmall,
        ),
        subtitle: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LaunchEndReason(kind: end.kind),
            if (end.detail case final detail?) Text(detail, style: subtle),
            Text(
              '${end.endedAt.toFormattedString()} '
              '${end.endedAt.toTimeString()}',
              style: subtle,
            ),
          ],
        ),
        trailing: isOpening
            ? SizedBox.square(
                dimension: 14,
                child: CircularProgressIndicator.adaptive(
                  strokeWidth: 2,
                  semanticsLabel: context.ispectL10n.loading,
                ),
              )
            : onTap == null
            ? null
            : const Icon(Icons.arrow_forward_ios_rounded, size: 14),
        onTap: onTap,
      ),
    );
  }
}

/// The reason a launch ended, as an icon with text.
class LaunchEndReason extends StatelessWidget {
  const LaunchEndReason({required this.kind, super.key});

  final LaunchEndKind kind;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final l10n = context.ispectL10n;
    final color = theme.colorScheme.error;
    final label = switch (kind) {
      LaunchEndKind.notResponding => l10n.launchEndNotResponding,
      LaunchEndKind.watchdog => l10n.launchEndWatchdog,
      LaunchEndKind.crash => l10n.launchEndCrash,
      LaunchEndKind.nativeCrash => l10n.launchEndNativeCrash,
      LaunchEndKind.lowMemory => l10n.launchEndLowMemory,
      LaunchEndKind.killed => l10n.launchEndKilled,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.warning_amber_rounded, size: 14, color: color),
        const Gap(4),
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
