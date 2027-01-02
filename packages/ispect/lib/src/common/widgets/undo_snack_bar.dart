import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/widgets/ispect_snack_bar.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:material_ui/material_ui.dart';

/// How long an undo bar stays.
const Duration undoDuration = Duration(seconds: 10);

/// Says what was removed and offers to bring it back for ten seconds.
///
/// Without [undo] the bar only reports. When [undo] completes with false the
/// user sees [undoFailedMessage].
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showUndoSnackBar(
  ScaffoldMessengerState messenger, {
  required String message,
  required String undoLabel,
  required String undoFailedMessage,
  required Future<bool> Function()? undo,
}) {
  messenger.hideCurrentSnackBar();
  final snackBar = messenger.showSnackBar(
    ispectSnackBar(
      duration: undoDuration,
      content: Text(
        message,
        style: const TextStyle(color: ISpectConstants.toastForegroundColor),
      ),
      action: undo == null
          ? null
          : SnackBarAction(
              label: undoLabel,
              textColor: ISpectConstants.toastForegroundColor,
              onPressed: () =>
                  unawaited(_undo(messenger, undo, undoFailedMessage)),
            ),
    ),
  );
  final timer = Timer(undoDuration, () {
    if (messenger.mounted) snackBar.close();
  });
  unawaited(snackBar.closed.whenComplete(timer.cancel));
  return snackBar;
}

Future<void> _undo(
  ScaffoldMessengerState messenger,
  Future<bool> Function() undo,
  String failedMessage,
) async {
  if (await undo() || !messenger.mounted) return;
  await ISpectToaster.showErrorToast(
    null,
    title: failedMessage,
    messenger: messenger,
  );
}
