import 'package:ispectify/ispectify.dart';

final class ISpectDbTxn {
  const ISpectDbTxn._();

  static String? currentTransactionId() => currentTraceTransactionId();
}
