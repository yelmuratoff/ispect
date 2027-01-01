import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/extensions/datetime.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_nav_row.dart';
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
  Widget build(BuildContext context) => ISpectNavRow(
    identifier: 'ispect-launch-last',
    title: context.ispectL10n.lastLaunch,
    subtitle: LaunchEndSummary(end: end),
    isLoading: isOpening,
    onTap: onTap,
  );
}

/// The reason, the detail and the time of the end of a launch.
class LaunchEndSummary extends StatelessWidget {
  const LaunchEndSummary({required this.end, super.key});

  final LaunchEnd end;

  @override
  Widget build(BuildContext context) {
    final subtle = context.appTheme.textTheme.bodySmall?.copyWith(
      color: context.ispectMutedColor,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LaunchEndReason(kind: end.kind),
        if (end.detail case final detail?) Text(detail, style: subtle),
        Text(
          '${end.endedAt.toFormattedString()} ${end.endedAt.toTimeString()}',
          style: subtle,
        ),
      ],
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
