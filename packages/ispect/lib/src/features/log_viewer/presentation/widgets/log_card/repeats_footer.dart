import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispectify/ispectify.dart';
import 'package:material_ui/material_ui.dart';

/// Shows when a run of repeats started and ended, with a way to list them all.
class RepeatsFooter extends StatelessWidget {
  const RepeatsFooter({
    required this.first,
    required this.latest,
    required this.count,
    required this.onShowRepeats,
    super.key,
  });

  final ISpectLogData first;
  final ISpectLogData latest;
  final int count;
  final VoidCallback? onShowRepeats;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(
          '${first.timeWithin(first, latest)} – '
          '${latest.timeWithin(first, latest)}',
          style: TextStyle(
            color: context.ispectMutedColor,
            fontSize: ISpectFontSize.meta,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Semantics(
          identifier: 'ispect-show-repeats',
          child: TextButton.icon(
            onPressed: onShowRepeats,
            style: TextButton.styleFrom(
              foregroundColor: context.ispectPrimaryColor,
              minimumSize: context.ispectMinButtonSize,
            ),
            icon: const Icon(Icons.repeat_rounded, size: 16),
            label: Text(context.ispectL10n.showAllRepeats(count)),
          ),
        ),
      ],
    ),
  );
}
