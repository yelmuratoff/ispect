import 'package:http_interceptor/http_interceptor.dart';
import 'package:ispectify/ispectify.dart';

typedef RuleFailureReporter = void Function(NetworkRuleHit hit, String message);

final Expando<NetworkRuleHit> ruleHits = Expando<NetworkRuleHit>('ispect_rule');

final Expando<RuleFailureReporter> ruleFailureReporters =
    Expando<RuleFailureReporter>('ispect_rule_failure');

final Expando<String> inFlightIds = Expando<String>('ispect_in_flight');

NetworkRuleHit? ruleHitOf(BaseRequest? request) =>
    request == null ? null : ruleHits[request];
