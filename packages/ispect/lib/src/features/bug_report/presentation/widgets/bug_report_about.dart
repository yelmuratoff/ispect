import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/viewer_row.dart';
import 'package:material_ui/material_ui.dart';

/// The error a report is about.
class BugReportAbout extends StatelessWidget {
  const BugReportAbout({
    required this.step,
    this.errorCode,
    this.onTap,
    this.onRemove,
    super.key,
  });

  final SessionStep step;
  final String? errorCode;
  final VoidCallback? onTap;

  /// Adds a button that takes the error out of the draft.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final color = context.appTheme.textColor;
    final metaStyle = TextStyle(
      color: context.ispectMutedColor,
      fontSize: ISpectFontSize.meta,
    );
    return Semantics(
      identifier: 'ispect-bug-report-about',
      container: true,
      explicitChildNodes: true,
      child: ISpectBorderedSurface(
        onTap: onTap,
        semanticsIdentifier: onTap == null
            ? null
            : 'ispect-bug-report-open-about',
        backgroundColor: context.ispectCardColor,
        child: Row(
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: context.appTheme.colorScheme.error,
            ),
            const Gap(8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.text,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(color: color),
                  ),
                  Text(
                    formatClockTime(step.time),
                    textDirection: TextDirection.ltr,
                    style: metaStyle,
                  ),
                  if (errorCode case final code?)
                    Text(
                      context.ispectL10n.bugReportErrorCode(code),
                      style: metaStyle,
                    ),
                ],
              ),
            ),
            if (onRemove case final onRemove?)
              Semantics(
                identifier: 'ispect-bug-report-remove-about',
                child: IconButton(
                  style: IconButton.styleFrom(
                    minimumSize: context.ispectMinButtonSize,
                  ),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: context.ispectL10n.bugReportRemoveError,
                  onPressed: onRemove,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
