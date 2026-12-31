import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:material_ui/material_ui.dart';

const Duration _kUndoDuration = Duration(seconds: 10);

/// Says what was removed and offers to bring it back for ten seconds.
///
/// Without [undo] the bar only reports. When [undo] completes with false the
/// user sees [undoFailedMessage].
void showUndoSnackBar(
  ScaffoldMessengerState messenger, {
  required String message,
  required String undoLabel,
  required String undoFailedMessage,
  required Future<bool> Function()? undo,
}) {
  messenger.hideCurrentSnackBar();
  final snackBar = messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ISpectConstants.toastBackgroundColor,
      duration: _kUndoDuration,
      content: Text(message, style: const TextStyle(color: Colors.white)),
      action: undo == null
          ? null
          : SnackBarAction(
              label: undoLabel,
              textColor: Colors.white,
              onPressed: () =>
                  unawaited(_undo(messenger, undo, undoFailedMessage)),
            ),
    ),
  );
  final timer = Timer(_kUndoDuration, () {
    if (messenger.mounted) snackBar.close();
  });
  unawaited(snackBar.closed.whenComplete(timer.cancel));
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
