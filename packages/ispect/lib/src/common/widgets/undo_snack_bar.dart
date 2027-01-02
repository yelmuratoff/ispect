import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/widgets/ispect_snack_bar.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:material_ui/material_ui.dart';

const Duration _kUndoDuration = Duration(seconds: 10);

/// Says what was removed and offers to bring it back for ten seconds.
///
/// Without [undo] the bar only reports. When [undo] completes with false the
/// user sees [undoFailedMessage]. [onExpired] runs once it is too late to undo.
void showUndoSnackBar(
  ScaffoldMessengerState messenger, {
  required String message,
  required String undoLabel,
  required String undoFailedMessage,
  required Future<bool> Function()? undo,
  VoidCallback? onExpired,
}) {
  messenger.hideCurrentSnackBar();
  final snackBar = messenger.showSnackBar(
    ispectSnackBar(
      duration: _kUndoDuration,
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
  final timer = Timer(_kUndoDuration, () {
    if (messenger.mounted) snackBar.close();
  });
  unawaited(
    snackBar.closed.then((reason) {
      timer.cancel();
      if (reason != SnackBarClosedReason.action) onExpired?.call();
    }),
  );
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
