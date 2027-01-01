import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_snack_bar.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:ispect/src/core/res/json_color.dart';
import 'package:material_ui/material_ui.dart';

/// A utility class for displaying various types of toast notifications using `SnackBar`.
///
/// Provides methods to show different types of toasts such as:
/// - **Loading Toast**
/// - **Error Toast**
/// - **Info Toast**
/// - **Success Toast**
/// - **Copied Toast** (for clipboard notifications)
///
/// Every toast has the same dark surface; an icon tells the outcome.
final class ISpectToaster {
  const ISpectToaster._();

  static const double _iconSize = 20;
  static const int _messageMaxLines = 30;

  /// Hides the currently displayed toast notification (if any).
  ///
  /// This method removes the active `SnackBar` from the `ScaffoldMessenger`.
  static Future<void> hideToast(BuildContext context) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
  }

  /// Displays a loading toast with an animated circular progress indicator.
  ///
  /// - `context`: The `BuildContext` used to show the toast.
  /// - `title`: The title text displayed in the toast.
  ///
  /// The toast includes a **spinning progress indicator** next to the title.
  ///
  /// ### Example:
  /// ```dart
  /// ISpectToaster.showLoadingToast(context, title: "Loading...");
  /// ```
  static Future<void> showLoadingToast(
    BuildContext? context, {
    required String title,
    ScaffoldMessengerState? messenger,
  }) => _showToast(
    context,
    title: title,
    leading: const SizedBox.square(
      dimension: _iconSize,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: ISpectConstants.toastForegroundColor,
      ),
    ),
    messenger: messenger,
  );

  /// Displays an error toast with a red icon.
  ///
  /// - `context`: The `BuildContext` used to show the toast.
  /// - `title`: The title of the error message.
  /// - `message`: (Optional) Additional details about the error.
  /// - `messenger`: (Optional) An explicit `ScaffoldMessengerState` to use.
  ///
  /// ### Example:
  /// ```dart
  /// ISpectToaster.showErrorToast(context, title: "Something went wrong");
  /// ```
  static Future<void> showErrorToast(
    BuildContext? context, {
    required String title,
    String? message,
    Duration? duration,
    ScaffoldMessengerState? messenger,
  }) => _showToast(
    context,
    title: title,
    message: message,
    leading: const _ToastIcon(
      Icons.error_rounded,
      color: JsonColors.statusError,
    ),
    duration: duration,
    messenger: messenger,
  );

  /// Displays an informational toast with a dark background.
  ///
  /// - `context`: The `BuildContext` used to show the toast.
  /// - `title`: The title of the message.
  /// - `message`: (Optional) Additional details.
  /// - `messenger`: (Optional) An explicit `ScaffoldMessengerState` to use.
  ///
  /// ### Example:
  /// ```dart
  /// ISpectToaster.showInfoToast(context, title: "Update available");
  /// ```
  static Future<void> showInfoToast(
    BuildContext? context, {
    required String title,
    String? message,
    Duration? duration,
    SnackBarAction? action,
    ScaffoldMessengerState? messenger,
  }) => _showToast(
    context,
    title: title,
    message: message,
    duration: duration,
    action: action,
    messenger: messenger,
  );

  /// Displays a success toast with a green icon.
  ///
  /// - `context`: The `BuildContext` used to show the toast.
  /// - `title`: The title of the success message.
  /// - `message`: (Optional) Additional details.
  /// - `trailing`: (Optional) A trailing widget (e.g., an icon or button).
  /// - `persist`: (Optional) Whether the toast stays until it is dismissed. By
  ///   default, a toast with an `action` stays.
  /// - `messenger`: (Optional) An explicit `ScaffoldMessengerState` to use.
  ///
  /// ### Example:
  /// ```dart
  /// ISpectToaster.showSuccessToast(context, title: "Upload completed");
  /// ```
  static Future<void> showSuccessToast(
    BuildContext? context, {
    required String title,
    String? message,
    Widget? trailing,
    Duration? duration,
    SnackBarAction? action,
    bool? persist,
    ScaffoldMessengerState? messenger,
  }) => _showToast(
    context,
    title: title,
    message: message,
    leading: const _ToastIcon(
      Icons.check_circle_rounded,
      color: JsonColors.statusSuccess,
    ),
    trailing: trailing,
    duration: duration,
    action: action,
    persist: persist,
    messenger: messenger,
  );

  /// Displays a toast indicating that a value has been copied to the clipboard.
  ///
  /// - `context`: The `BuildContext` used to show the toast.
  /// - `value`: The copied text.
  /// - `title`: (Optional) A custom title for the toast.
  /// - `showValue`: Determines whether the copied text should be displayed.
  /// - `messenger`: (Optional) An explicit `ScaffoldMessengerState` to use.
  /// - `l10n`: (Optional) An explicit localizations object to use.
  ///
  /// ### Example:
  /// ```dart
  /// ISpectToaster.showCopiedToast(context, value: "Copied text");
  /// ```
  static Future<void> showCopiedToast(
    BuildContext? context, {
    required String value,
    String? title,
    bool showValue = true,
    ScaffoldMessengerState? messenger,
    ISpectGeneratedLocalization? l10n,
  }) async {
    final localizations = l10n ?? context?.ispectL10n;
    if (localizations == null) return;
    await _showToast(
      context,
      title: title ?? localizations.logItemCopied,
      message: showValue ? '"$value"' : null,
      leading: const _ToastIcon(
        Icons.check_circle_rounded,
        color: JsonColors.statusSuccess,
      ),
      messenger: messenger,
    );
  }

  static Future<void> _showToast(
    BuildContext? context, {
    required String title,
    String? message,
    Widget? leading,
    Widget? trailing,
    Duration? duration,
    SnackBarAction? action,
    bool? persist,
    ScaffoldMessengerState? messenger,
  }) async {
    final m =
        messenger ?? (context != null ? ScaffoldMessenger.of(context) : null);
    if (m == null) return;

    m
      ..hideCurrentSnackBar()
      ..showSnackBar(
        ispectSnackBar(
          duration: duration,
          action: action,
          persist: persist,
          content: Row(
            children: [
              if (leading != null) ...[leading, const Gap(12)],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: ISpectConstants.toastForegroundColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (message != null) ...[
                      const Gap(2),
                      Text(
                        message,
                        maxLines: _messageMaxLines,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ISpectConstants.toastForegroundColor
                              .withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      );
  }
}

class _ToastIcon extends StatelessWidget {
  const _ToastIcon(this.icon, {required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      Icon(icon, size: ISpectToaster._iconSize, color: color);
}
