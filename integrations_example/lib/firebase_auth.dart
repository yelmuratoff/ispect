/// Firebase Auth sign in, sign out and user changes in ISpect.
///
/// ```dart
/// ISpectAuthObserver(logger: ISpect.logger)
///     .observe(FirebaseAuth.instance.userChanges());
/// ```
///
/// An entry names the sign-in provider, and never the user id, email or token.
library;

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart'
    show FirebaseAuthException, User;
import 'package:ispect/ispect.dart';

/// Logs the changes of the signed-in user.
final class ISpectAuthObserver {
  ISpectAuthObserver({required ISpectLogger logger}) : _logger = logger;

  final ISpectLogger _logger;

  /// Logs the changes that [users] reports.
  ///
  /// Returns `null` without `ISPECT_ENABLED`, and does not listen.
  StreamSubscription<User?>? observe(Stream<User?> users) {
    if (!kISpectEnabled) return null;

    String? userId;
    String? provider;
    return users.listen(
      (user) => guardDiagnostics(_logger, () {
        final previousId = userId;
        final previousProvider = provider;
        userId = user?.uid;
        provider = user == null ? null : _provider(user);
        if (user == null) {
          if (previousId != null) _log('sign-out', previousProvider);
          return;
        }
        _log(previousId == null ? 'sign-in' : 'user-change', provider);
      }, what: 'auth state capture'),
      onError: (Object error) => guardDiagnostics(
        _logger,
        () => _logger.auth(
          source: 'firebase',
          operation: 'auth-state',
          success: false,
          error: error is FirebaseAuthException
              ? error.code
              : '${error.runtimeType}',
        ),
        what: 'auth error capture',
      ),
    );
  }

  void _log(String operation, String? provider) => _logger.auth(
    source: 'firebase',
    operation: operation,
    provider: provider,
    success: true,
  );

  String? _provider(User user) {
    if (user.isAnonymous) return 'anonymous';
    final providers = [for (final info in user.providerData) info.providerId];
    return providers.isEmpty ? null : providers.join(', ');
  }
}
