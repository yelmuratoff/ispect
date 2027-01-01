import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:material_ui/material_ui.dart';

/// The dark floating bar that every ISpect message shows in.
SnackBar ispectSnackBar({
  required Widget content,
  Duration? duration,
  SnackBarAction? action,
  bool? persist,
}) => SnackBar(
  backgroundColor: ISpectConstants.toastBackgroundColor,
  elevation: 0,
  behavior: SnackBarBehavior.floating,
  duration: duration ?? const Duration(seconds: 4),
  action: action,
  persist: persist,
  shape: ISpectSquircle.border(radius: ISpectConstants.snackbarBorderRadius),
  content: content,
);
