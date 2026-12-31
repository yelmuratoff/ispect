import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/services/repeated_logs_service.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/utils/default_curl_redactor.dart';
import 'package:ispect/src/common/utils/duration_label.dart';
import 'package:ispect/src/common/widgets/bottom_sheet_header.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/share_sheet.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:ispect/src/features/http_composer/presentation/screens/http_composer_screen.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/log_card.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/log_card/network_transaction_badges.dart';
import 'package:ispect/src/features/log_viewer/presentation/widgets/share_log_bottom_sheet.dart';
import 'package:material_ui/material_ui.dart';

Color transactionColor(NetworkTransaction tx) {
  if (tx.isError) return JsonColors.statusError;
  if (tx.isPending) return JsonColors.statusWarning;
  final code = tx.statusCode;
  if (code != null && code >= 400) return JsonColors.statusError;
  return JsonColors.statusSuccess;
}

/// The color of the method of [tx], or of its status when the method has no
/// color.
Color transactionMethodColor(NetworkTransaction tx, Brightness brightness) =>
    JsonColors.methodColorFor(tx.method ?? '', brightness) ??
    (tx.isGrpc ? JsonColors.grpcColorFor(brightness) : transactionColor(tx));

/// Duration of [tx], or the span of durations when it stands for [repeats].
String? transactionDurationText(
  ISpectGeneratedLocalization l10n,
  NetworkTransaction tx,
  RepeatedRequests? repeats,
) {
  final range = repeats?.durationRange;
  final longest = range?.longest ?? tx.duration;
  if (longest == null) return null;
  final text = l10n.durationLabel(longest);
  final shortest = range?.shortest.inMilliseconds;
  return shortest == null || shortest == longest.inMilliseconds
      ? text
      : '$shortest–$text';
}

/// Canonical HTTP reason phrases whose code already implies success. Showing
/// them next to the green status badge in the header adds no information.
const _canonicalSuccessReasons = <int, String>{
  200: 'OK',
  201: 'Created',
  202: 'Accepted',
  203: 'Non-Authoritative Information',
  204: 'No Content',
  205: 'Reset Content',
  206: 'Partial Content',
};

bool _isRedundantReason(int? code, String reason) {
  if (code == null) return false;
  final canonical = _canonicalSuccessReasons[code];
  return canonical != null &&
      canonical.toLowerCase() == reason.trim().toLowerCase();
}

/// Status / size summary for a transaction's response or error section,
/// e.g. `1.2 KB` or `Not Found · 84 B`. Empty when nothing notable is reported.
///
/// The status code and duration are intentionally omitted - both already show
/// in the header. The reason phrase is dropped when it is the canonical phrase
/// for a successful code (`200 OK`, `201 Created`, …) since it only restates
/// the badge; non-standard and error reasons are kept because they carry
/// detail the code alone does not.
String transactionStatusSummary(NetworkTransaction tx) {
  final parts = <String>[];
  final code = tx.statusCode;
  if (tx.statusMessage case final reason?) {
    if (!_isRedundantReason(code, reason)) parts.add(reason);
  } else if (code != null) {
    parts.add('$code');
  }
  if (tx.responseContentLength case final size?) {
    parts.add(formatBytes(size));
  }
  return parts.join(' · ');
}

/// Content type / size summary for a transaction's request section,
/// e.g. `application/json · 532 B`. Empty when nothing is reported.
String transactionRequestSummary(NetworkTransaction tx) {
  final parts = <String>[];
  if (tx.requestContentType case final type?) parts.add(type);
  if (tx.requestContentLength case final size?) parts.add(formatBytes(size));
  return parts.join(' · ');
}

/// Whether the expanded card has an inline panel - a response summary or an
/// error. The request summary alone is excluded: on its own it just repeats
/// the request content type.
bool transactionHasInlineDetails(NetworkTransaction tx) =>
    (tx.response != null && transactionStatusSummary(tx).isNotEmpty) ||
    tx.error != null ||
    (transactionRequestPayload(tx)?.hasPreview ?? false) ||
    (transactionResponsePayload(tx)?.hasPreview ?? false);

/// What was sent with [tx].
NetworkLogPayload? transactionRequestPayload(NetworkTransaction tx) {
  if (!tx.isGrpc) return NetworkLogRenderer.requestPayload(tx.request);
  final meta = _traceMetaOf(tx.request);
  final isResultOnly =
      identical(tx.request, tx.response) || identical(tx.request, tx.error);
  return NetworkLogPayload(
    body: isResultOnly ? null : meta?[NetworkJsonKeys.data],
    headers: _headersOf(meta?['grpcMetadata']),
  );
}

/// What came back for [tx], or null while it is pending.
NetworkLogPayload? transactionResponsePayload(NetworkTransaction tx) {
  final log = tx.response ?? tx.error;
  if (log == null) return null;
  if (!tx.isGrpc) return NetworkLogRenderer.responsePayload(log);
  final meta = _traceMetaOf(log);
  return NetworkLogPayload(
    body: meta?[NetworkJsonKeys.data],
    headers: {
      ..._headersOf(meta?[NetworkJsonKeys.headers]),
      ..._headersOf(meta?['trailers']),
    },
  );
}

Map<Object?, Object?>? _traceMetaOf(ISpectLogData log) {
  final meta = captureISpectLogDataForEgress(
    log,
  ).additionalData?[TraceKeys.meta];
  return meta is Map ? meta : null;
}

Map<String, Object?> _headersOf(Object? value) =>
    value is Map ? Map<String, Object?>.from(value) : const {};

/// The status code or gRPC status name of [tx], or null when it has none.
String? transactionStatusText(NetworkTransaction tx) =>
    tx.statusCode?.toString() ?? tx.grpcStatus;

String transactionDisplayUrl(NetworkTransaction tx) => tx.url ?? '';

/// The outcome of [tx] as a screen reader announces it.
String transactionStatusLabel(
  NetworkTransaction tx,
  ISpectGeneratedLocalization l10n,
) =>
    transactionStatusText(tx) ??
    (tx.isError ? l10n.requestFailed : l10n.pending);

/// URL to render in a collapsed transaction row.
///
/// With [compact] true, strips the scheme and authority (host:port) so a
/// shared base like `https://api.example.com` drops out, leaving the path and
/// query that identify the endpoint. Returns [url] unchanged when it is empty,
/// relative (no authority), unparseable, or has no path.
String transactionListUrl(String? url, {required bool compact}) {
  if (url == null || url.isEmpty) return '';
  if (!compact) return url;
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasAuthority || uri.path.isEmpty) return url;
  return uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;
}

void shareTransaction(BuildContext context, NetworkTransaction tx) {
  final responseLog = tx.response ?? tx.error;

  // If only request exists (pending), share directly.
  if (responseLog == null) {
    ISpectShareLogBottomSheet(
      data: tx.request.toExportJson(redactionActive: true),
      truncatedData: tx.request.toExportJson(
        redactionActive: true,
        truncated: true,
      ),
    ).show(context);
    return;
  }

  final l10n = ISpectLocalization.of(context);
  _showTransactionShareSheet(
    context,
    request: tx.request,
    response: responseLog,
    requestLabel: l10n.httpRequest,
    responseLabel: l10n.httpResponse,
  );
}

void _showTransactionShareSheet(
  BuildContext context, {
  required ISpectLogData request,
  required ISpectLogData response,
  required String requestLabel,
  required String responseLabel,
}) {
  ISpectShareSheet.show(
    context,
    actionsBuilder: (sheetContext) => [
      ISpectSheetActionButton(
        icon: Icons.arrow_upward_rounded,
        label: requestLabel,
        onPressed: () {
          Navigator.of(sheetContext).pop();
          if (!context.mounted) return;
          ISpectShareLogBottomSheet(
            data: request.toExportJson(redactionActive: true),
            truncatedData: request.toExportJson(
              redactionActive: true,
              truncated: true,
            ),
          ).show(context);
        },
      ),
      ISpectSheetActionButton(
        icon: Icons.arrow_downward_rounded,
        label: responseLabel,
        onPressed: () {
          Navigator.of(sheetContext).pop();
          if (!context.mounted) return;
          ISpectShareLogBottomSheet(
            data: response.toExportJson(redactionActive: true),
            truncatedData: response.toExportJson(
              redactionActive: true,
              truncated: true,
            ),
          ).show(context);
        },
      ),
    ],
  );
}

/// Builds action buttons row for both mobile and desktop.
List<Widget> buildActionWidgets({
  required BuildContext context,
  required NetworkTransaction tx,
  required Color color,
  required bool useDesktopStyle,
  bool compactDetailChips = false,
  VoidCallback? onOpenRequestDetail,
  VoidCallback? onOpenResponseDetail,
}) {
  final l10n = ISpectLocalization.of(context);
  final theme = ISpect.read(context).theme;
  final widgets = <Widget>[];

  final redactedCurl = tx.request.curlCommandWith(
    redactor: defaultCurlRedactor,
  );
  if (useDesktopStyle) {
    widgets.add(
      SmallActionIcon(
        icon: Icons.share_rounded,
        color: color,
        tooltip: l10n.share,
        onPressed: () => shareTransaction(context, tx),
      ),
    );
    if (redactedCurl != null) {
      widgets.addAll([
        const Gap(4),
        SmallActionIcon(
          icon: Icons.terminal_rounded,
          color: color,
          tooltip: l10n.copyAsCurl,
          onPressed: () => copyClipboard(context, value: redactedCurl),
        ),
      ]);
    }
  } else {
    widgets.add(
      SquareIconButton(
        icon: Icons.share_rounded,
        color: color,
        tooltip: l10n.share,
        dense: true,
        onPressed: () => shareTransaction(context, tx),
      ),
    );
    if (redactedCurl != null) {
      widgets.addAll([
        const Gap(4),
        SquareIconButton(
          icon: Icons.terminal_rounded,
          color: color,
          tooltip: l10n.copyAsCurl,
          dense: true,
          onPressed: () => copyClipboard(context, value: redactedCurl),
        ),
      ]);
    }
  }

  if (HttpComposerScreen.canOpenFromLog(tx.request)) {
    void openComposer() => HttpComposerScreen.openFromLog(context, tx.request);
    widgets.addAll([
      const Gap(4),
      if (useDesktopStyle)
        SmallActionIcon(
          icon: Icons.api_rounded,
          color: color,
          tooltip: l10n.composerEditAndResend,
          onPressed: openComposer,
        )
      else
        SquareIconButton(
          icon: Icons.api_rounded,
          color: color,
          tooltip: l10n.composerEditAndResend,
          dense: true,
          onPressed: openComposer,
        ),
    ]);
  }

  if (onOpenRequestDetail != null) {
    widgets.addAll([
      const Gap(4),
      DetailChip(
        label: l10n.httpRequest,
        color:
            theme.getTypeColor(context, key: ISpectLogType.httpRequest.key) ??
            color,
        icon: compactDetailChips
            ? Icons.arrow_upward_rounded
            : Icons.open_in_new_rounded,
        iconOnly: compactDetailChips,
        dense: useDesktopStyle,
        onTap: onOpenRequestDetail,
      ),
    ]);
  }
  if ((tx.response != null || tx.error != null) &&
      onOpenResponseDetail != null) {
    final responseKey = tx.error != null
        ? ISpectLogType.httpError.key
        : ISpectLogType.httpResponse.key;
    widgets.addAll([
      const Gap(4),
      DetailChip(
        label: l10n.httpResponse,
        color: theme.getTypeColor(context, key: responseKey) ?? color,
        icon: compactDetailChips
            ? Icons.arrow_downward_rounded
            : Icons.open_in_new_rounded,
        iconOnly: compactDetailChips,
        dense: useDesktopStyle,
        onTap: onOpenResponseDetail,
      ),
    ]);
  }
  return widgets;
}
