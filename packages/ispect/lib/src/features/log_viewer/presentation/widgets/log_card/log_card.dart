import 'dart:math' as math;

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/common/utils/decoration_utils.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/common/utils/severity_bar.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_badge.dart';
import 'package:ispect/src/common/widgets/ispect_search_highlight_surface.dart';
import 'package:ispect/src/common/widgets/repeat_count_badge.dart';
import 'package:ispect/src/common/widgets/slow_badge.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:ispect/src/features/log_viewer/controllers/ispect_view_controller.dart';
import 'package:ispect/src/features/log_viewer/presentation/screens/navigation_flow.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/log_context_menu.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_payload_preview.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_badges.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/repeats_footer.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_detail_view.dart';
import 'package:material_ui/material_ui.dart';

part 'collapsed_body.dart';

class LogCard extends StatelessWidget {
  const LogCard({
    required this.icon,
    required this.color,
    required this.data,
    required this.index,
    required this.isExpanded,
    required this.onTap,
    this.observer,
    this.onShareTap,
    this.onShowRelated,
    this.searchMatchState = SearchMatchState.none,
    this.useRelativeTime = false,
    this.repeats,
    this.onShowRepeats,
    super.key,
  });

  final ISpectLogData data;
  final IconData icon;
  final Color color;
  final int index;
  final bool isExpanded;
  final VoidCallback onTap;
  final VoidCallback? onShareTap;
  final ISpectNavigatorObserver? observer;
  final void Function(String id)? onShowRelated;
  final SearchMatchState searchMatchState;
  final bool useRelativeTime;
  final RepeatedLogs? repeats;
  final VoidCallback? onShowRepeats;

  @override
  Widget build(BuildContext context) {
    final sev = severityBar(data);
    final accentColor = color.withValues(alpha: isExpanded ? 0.9 : sev.alpha);

    return RepaintBoundary(
      child: ISpectSearchHighlightSurface(
        searchMatchState: searchMatchState,
        child: AnimatedContainer(
          duration: ISpectMotion.short,
          curve: ISpectMotion.standardCurve,
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: accentColor,
                width: isExpanded ? sev.width + 1 : sev.width,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _LogCardHeader(
                icon: icon,
                color: color,
                data: data,
                isExpanded: isExpanded,
                onTap: onTap,
                onShareTap: onShareTap,
                observer: observer,
                onShowRelated: onShowRelated,
                useRelativeTime: useRelativeTime,
                repeatCount: repeats?.count,
                onShowRepeats: onShowRepeats,
              ),
              if (networkRuleActionOf(data) case final action?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: NetworkRuleBadge(action: action),
                  ),
                ),
              AnimatedSize(
                duration: ISpectMotion.short,
                curve: ISpectMotion.standardCurve,
                alignment: Alignment.topCenter,
                child: isExpanded
                    ? _ExpandedContent(
                        data: data,
                        color: color,
                        repeats: repeats,
                        onShowRepeats: onShowRepeats,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogCardHeader extends StatelessWidget {
  const _LogCardHeader({
    required this.icon,
    required this.color,
    required this.data,
    required this.isExpanded,
    required this.onTap,
    required this.observer,
    required this.useRelativeTime,
    this.onShareTap,
    this.onShowRelated,
    this.repeatCount,
    this.onShowRepeats,
  });

  final IconData icon;
  final Color color;
  final ISpectLogData data;
  final bool isExpanded;
  final VoidCallback onTap;
  final VoidCallback? onShareTap;
  final ISpectNavigatorObserver? observer;
  final void Function(String id)? onShowRelated;
  final bool useRelativeTime;
  final int? repeatCount;
  final VoidCallback? onShowRepeats;

  @override
  Widget build(BuildContext context) {
    final httpLogText = data.httpLogText;
    final message = data.isHttpLog ? httpLogText : data.textMessage;
    final key = data.key;
    final title = key == null || key.isEmpty ? null : key;
    final repeatCount = this.repeatCount;
    final semanticsLabel = [
      if (title == null) message ?? '' else '$title: ${message ?? ''}',
      if (repeatCount != null)
        context.ispectL10n.identicalLogCount(repeatCount),
    ].join(', ');

    void openDetail() {
      LogDetailView(
        activeData: data,
        onShowRelated: onShowRelated,
      ).push(context);
    }

    void openMenu(Offset position) {
      showLogContextMenu(
        context: context,
        position: position,
        data: data,
        onShareTap: onShareTap,
        onOpenDetail: openDetail,
        repeatCount: repeatCount,
        onShowRepeats: onShowRepeats,
        onNavigationFlowTap: data.isRouteLog && observer != null
            ? () => ISpectNavigationFlowScreen(
                observer: observer!,
                log: data,
              ).push(context)
            : null,
      );
    }

    return Semantics(
      container: true,
      explicitChildNodes: true,
      button: true,
      label: semanticsLabel,
      onTap: openDetail,
      child: Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          excludeFromSemantics: true,
          onLongPressStart: (details) => openMenu(details.globalPosition),
          child: InkWell(
            excludeFromSemantics: true,
            onTap: openDetail,
            borderRadius: const BorderRadius.only(
              topRight: Radius.circular(10),
              bottomRight: Radius.circular(10),
            ),
            child: ColoredBox(
              color: isExpanded
                  ? color.withValues(alpha: 0.08)
                  : Colors.transparent,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 0, 6),
                child: CollapsedBody(
                  icon: icon,
                  color: color,
                  title: title,
                  dateTime: context.formatLogTime(
                    data.time,
                    relative: useRelativeTime,
                    absolute: data.formattedTime,
                  ),
                  subtitle: _buildSubtitle(
                    data,
                    title: title,
                    l10n: context.ispectL10n,
                  ),
                  message: message,
                  errorMessage: httpLogText,
                  expanded: isExpanded,
                  statusCode: data.httpStatusCode,
                  grpcStatus: grpcStatusOf(data),
                  slowDurationMs: (data.traceSlow ?? false)
                      ? data.traceDurationMs
                      : null,
                  repeatCount: repeatCount,
                  onExpandTap: openDetail,
                  onToggleExpanded: onTap,
                  onMenuTap: () => openMenu(Offset.zero),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Builds the subtitle line shown beneath the title row when a log card is
/// expanded.
String? _buildSubtitle(
  ISpectLogData data, {
  required String? title,
  required ISpectGeneratedLocalization l10n,
}) {
  final captured = captureISpectLogDataForEgress(data);
  final parts = <String>['#${_shortId(captured.id)}'];

  final source = data.traceSource;
  if (source != null && source.isNotEmpty) parts.add(source);

  final op = data.traceOperation;
  final target = data.isHttpLog
      ? NetworkLogRenderer.displayUrl(data)
      : data.traceTarget;
  if (op != null && target != null) {
    parts.add('$op $target');
  } else if (op != null) {
    parts.add(op);
  } else if (target != null) {
    parts.add(target);
  }

  final ms = data.traceDurationMs;
  if (ms != null) parts.add(l10n.durationLabel(Duration(milliseconds: ms)));

  if (captured.exception != null) {
    parts.add(l10n.exception);
  } else if (captured.error != null) {
    parts.add(l10n.error);
  }

  if (parts.length == 1) {
    final levelName = captured.logLevel?.name;
    if (levelName != null) {
      if ((title ?? '').toLowerCase() != levelName.toLowerCase()) {
        parts.add(levelName.toUpperCase());
      }
    }
  }

  return parts.join(' · ');
}

/// Trims a ULID down to a copy-friendly visual stub. The full id stays in
/// JSON exports for cross-session lookup; the UI just needs something short
/// and visually distinct.
String _shortId(String id) => id.length <= 6 ? id : id.substring(id.length - 6);

class _ExpandedContent extends StatelessWidget {
  const _ExpandedContent({
    required this.data,
    required this.color,
    this.repeats,
    this.onShowRepeats,
  });

  final ISpectLogData data;
  final Color color;
  final RepeatedLogs? repeats;
  final VoidCallback? onShowRepeats;

  @override
  Widget build(BuildContext context) {
    final hasStackTrace = data.stackTraceLogText?.isNotEmpty ?? false;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Divider(height: 1, color: color.withValues(alpha: 0.1)),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _LazyExpandedBody(
                data: data,
                color: color,
                hasStackTrace: hasStackTrace,
              ),
              if (hasStackTrace)
                _LazyStackTraceBody(
                  color: color,
                  stackTrace: data.stackTraceLogText!,
                ),
              if (repeats case final repeats?)
                RepeatsFooter(
                  first: repeats.first,
                  latest: repeats.latest,
                  count: repeats.count,
                  onShowRepeats: onShowRepeats,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Displays expanded content for log entries with conditional styling and text sections
class _LazyExpandedBody extends StatelessWidget {
  const _LazyExpandedBody({
    required this.data,
    required this.color,
    required this.hasStackTrace,
  });

  final ISpectLogData data;
  final Color color;
  final bool hasStackTrace;

  @override
  Widget build(BuildContext context) {
    final captured = captureISpectLogDataForEgress(data);
    final payload = data.isHttpLog ? NetworkLogRenderer.payload(data) : null;

    return _LogContentContainer(
      hasStackTrace: hasStackTrace,
      color: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _LogTextContent(
            message: data.textMessage,
            type: data.typeText,
            errorMessage: data.httpLogText,
            isHTTP: data.isHttpLog,
            textStyle: TextStyle(color: color, fontSize: ISpectFontSize.body),
          ),
          if (payload?.hasPreview ?? false) ...[
            const Gap(8),
            NetworkPayloadPreview(
              payload: payload!,
              color: color,
              maxStringLength: captured.resourceLimits.maxUiDiagnosticBytes,
            ),
          ],
        ],
      ),
    );
  }
}

class _LazyStackTraceBody extends StatelessWidget {
  const _LazyStackTraceBody({required this.color, required this.stackTrace});

  final String stackTrace;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: SizedBox(
      width: double.maxFinite,
      child: DecoratedBox(
        decoration: DecorationUtils.roundedBorder(color: color),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: SelectableText(
            stackTrace,
            style: TextStyle(color: color, fontSize: ISpectFontSize.body),
          ),
        ),
      ),
    ),
  );
}

/// Container widget that handles decoration based on stack trace presence
class _LogContentContainer extends StatelessWidget {
  const _LogContentContainer({
    required this.hasStackTrace,
    required this.color,
    required this.child,
  });

  final bool hasStackTrace;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.maxFinite,
    child: DecoratedBox(
      decoration: hasStackTrace
          ? DecorationUtils.roundedBorder(color: color)
          : const BoxDecoration(),
      child: Padding(
        padding: hasStackTrace ? const EdgeInsets.all(6) : EdgeInsets.zero,
        child: child,
      ),
    ),
  );
}

class _LogTextContent extends StatelessWidget {
  const _LogTextContent({
    required this.message,
    required this.type,
    required this.errorMessage,
    required this.isHTTP,
    required this.textStyle,
  });

  final String? message;
  final String? type;
  final String? errorMessage;
  final bool isHTTP;
  final TextStyle textStyle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // Show message only if conditions are met
      if (message != null && !isHTTP && errorMessage == null)
        SelectableText(message!, style: textStyle),

      // Show type if available
      if (type != null) SelectableText(type!, style: textStyle),

      // Show error message if available
      if (errorMessage != null) SelectableText(errorMessage!, style: textStyle),
    ],
  );
}
