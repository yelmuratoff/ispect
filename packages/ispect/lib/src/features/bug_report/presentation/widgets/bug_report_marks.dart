import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/bug_report/controllers/marked_moments.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_field.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_row.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/viewer_row.dart';
import 'package:material_ui/material_ui.dart';

/// The moments that go into the report.
class BugReportMarks extends StatelessWidget {
  const BugReportMarks({
    required this.moments,
    required this.onOpen,
    required this.onRemove,
    super.key,
  });

  final List<MarkedMoment> moments;

  /// Shows what happened around a moment.
  final ValueChanged<MarkedMoment> onOpen;
  final ValueChanged<MarkedMoment>? onRemove;

  @override
  Widget build(BuildContext context) => Semantics(
    identifier: 'ispect-bug-report-marks',
    container: true,
    explicitChildNodes: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BugReportFieldLabel(context.ispectL10n.bugReportMarks),
        const Gap(8),
        ISpectBorderedSurface(
          backgroundColor: context.ispectCardColor,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (final moment in moments)
                _MomentRow(
                  key: ValueKey(moment.logId),
                  moment: moment,
                  onOpen: () => onOpen(moment),
                  onRemove: onRemove,
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _MomentRow extends StatelessWidget {
  const _MomentRow({
    required this.moment,
    required this.onOpen,
    required this.onRemove,
    super.key,
  });

  final MarkedMoment moment;
  final VoidCallback onOpen;
  final ValueChanged<MarkedMoment>? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final onRemove = this.onRemove;
    final time = formatClockTime(moment.time);
    return Row(
      children: [
        Expanded(
          child: Material(
            type: MaterialType.transparency,
            child: Semantics(
              identifier: 'ispect-bug-report-open-mark',
              container: true,
              button: true,
              label: [
                time,
                if (moment.label.isNotEmpty) moment.label,
              ].join(', '),
              hint: l10n.replayShowMoment,
              onTap: onOpen,
              child: InkWell(
                excludeFromSemantics: true,
                onTap: onOpen,
                customBorder: ISpectSquircle.border(),
                child: ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      BugReportRow.inset,
                      6,
                      8,
                      6,
                    ),
                    child: Row(
                      children: [
                        _MomentPicture(moment: moment),
                        const Gap(12),
                        Expanded(
                          child: _MomentText(time: time, label: moment.label),
                        ),
                        const Gap(8),
                        Icon(
                          Icons.play_circle_outline_rounded,
                          color: context.ispectMutedColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Semantics(
          identifier: 'ispect-bug-report-remove-mark',
          child: IconButton(
            style: IconButton.styleFrom(
              minimumSize: context.ispectMinButtonSize,
            ),
            icon: const Icon(Icons.close_rounded),
            tooltip: l10n.bugReportRemoveMark,
            onPressed: onRemove == null ? null : () => onRemove(moment),
          ),
        ),
        const Gap(4),
      ],
    );
  }
}

class _MomentText extends StatelessWidget {
  const _MomentText({required this.time, required this.label});

  final String time;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        time,
        textDirection: TextDirection.ltr,
        style: TextStyle(color: context.appTheme.textColor),
      ),
      if (label.isNotEmpty)
        Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: context.ispectMutedColor,
            fontSize: ISpectFontSize.meta,
          ),
        ),
    ],
  );
}

/// The masked picture of a moment, or a bookmark while there is none.
class _MomentPicture extends StatelessWidget {
  const _MomentPicture({required this.moment});

  static const double _width = 40;
  static const double _height = 56;

  final MarkedMoment moment;

  @override
  Widget build(BuildContext context) {
    final image = moment.frame?.image;
    final bookmark = Center(
      child: Icon(Icons.bookmark_rounded, color: context.ispectMutedColor),
    );
    if (image == null) {
      return SizedBox(width: _width, height: _height, child: bookmark);
    }
    final coversByHeight = image.width * _height > image.height * _width;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return SizedBox(
      width: _width,
      height: _height,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ISpectSquircle.decoration(
          radius: ISpectConstants.mediumBorderRadius,
          side: BorderSide(color: context.appTheme.colorScheme.outlineVariant),
        ),
        child: ClipPath.shape(
          shape: ISpectSquircle.border(
            radius: ISpectConstants.mediumBorderRadius,
          ),
          child: Image.memory(
            image.png,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            cacheWidth: coversByHeight ? null : (_width * ratio).round(),
            cacheHeight: coversByHeight ? (_height * ratio).round() : null,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => bookmark,
          ),
        ),
      ),
    );
  }
}
