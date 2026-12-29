import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';

/// One thing ISpect changed in the app and can put back.
final class ActiveChange {
  const ActiveChange({
    required this.id,
    required this.summary,
    required this.label,
  });

  final String id;

  /// Redacted English text for the report.
  final String summary;

  /// The name shown to the tester.
  final String Function(ISpectGeneratedLocalization) label;
}

/// A tool that changes the app and can undo it.
abstract interface class ActiveChangesSource implements Listenable {
  List<ActiveChange> get activeChanges;

  /// Completes with false when something could not be reset.
  Future<bool> resetChanges();
}
