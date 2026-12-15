import 'package:ispectify/src/ispectify.dart';

/// Mixin providing core logging utilities for network interceptors.
///
/// Implementing classes must provide [logger].
mixin NetworkLoggerMixin {
  /// The logger instance for network logging.
  ///
  /// Implementing classes must override this to return their logger.
  ISpectLogger get logger;
}
