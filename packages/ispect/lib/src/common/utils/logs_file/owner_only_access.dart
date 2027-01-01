import 'dart:io';

const _groupOrWorldPermissionBits = 0x3f;

/// Takes access to [directory] from everyone but its owner.
///
/// Does nothing on a platform without POSIX modes or with a sandbox for each
/// app. Throws a [FileSystemException] when the directory stays open.
Future<void> makeDirectoryOwnerOnly(Directory directory) async {
  if (!Platform.isLinux && !Platform.isMacOS) return;
  const failureMessage = 'Failed to restrict native directory permissions.';
  if ((await directory.stat()).mode & _groupOrWorldPermissionBits == 0) return;
  await restrictToOwner(
    directory.path,
    mode: '0700',
    failureMessage: failureMessage,
  );
  if ((await directory.stat()).mode & _groupOrWorldPermissionBits != 0) {
    throw FileSystemException(failureMessage, directory.path);
  }
}

/// Sets [mode] on [path] where the platform has POSIX modes.
///
/// Throws a [FileSystemException] with [failureMessage] when that fails.
Future<void> restrictToOwner(
  String path, {
  required String mode,
  required String failureMessage,
}) async {
  if (!Platform.isLinux && !Platform.isMacOS) return;
  try {
    final result = await Process.run('/bin/chmod', [mode, path]);
    if (result.exitCode != 0) {
      throw FileSystemException(failureMessage, path);
    }
  } on FileSystemException {
    rethrow;
  } catch (_) {
    throw FileSystemException(failureMessage, path);
  }
}
