import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'quote.dart';

enum FakeCloudOutcome {
  success,
  failure,
  transientThenSuccess,
  cancelled,
}

final class FakeCloudDispatchResult {
  const FakeCloudDispatchResult({
    required this.outcome,
    required this.attempt,
    this.requoteMicroUsd,
    this.httpStatus,
    this.detail = '',
  });

  final FakeCloudOutcome outcome;
  final int attempt;
  final int? requoteMicroUsd;
  final int? httpStatus;
  final String detail;

  bool get isTransient => httpStatus == 429 || httpStatus == 503;
  bool get succeeded => outcome == FakeCloudOutcome.success;
}

/// Deterministic cloud provider adapter. It never opens a network
/// socket and never spends real money. [liveNetworkCalls] and
/// [paidApiSpendUsd] stay 0.
final class FakeCloudProviderAdapter {
  FakeCloudProviderAdapter({
    this.defaultOutcome = FakeCloudOutcome.success,
    this.driftMicroUsd,
  });

  FakeCloudOutcome defaultOutcome;
  int? driftMicroUsd;
  final _outcomes = <String, FakeCloudOutcome>{};
  final _attempts = <String, int>{};
  var liveNetworkCalls = 0;
  var paidApiSpendUsd = 0;
  var simulatedLatencyMs = 0;
  bool get liveProviderConnected => false;
  bool get paidApiCalled => false;

  void script(String idempotencyKey, FakeCloudOutcome outcome) {
    requireId(idempotencyKey);
    _outcomes[idempotencyKey] = outcome;
  }

  /// Optional requote used to exercise cost-spike detection. A null
  /// result means the original quote still holds.
  int? requoteMicroUsd(CloudJobQuote quote) {
    liveNetworkCalls = 0;
    paidApiSpendUsd = 0;
    return driftMicroUsd;
  }

  FakeCloudDispatchResult dispatch({
    required String idempotencyKey,
    required CloudJobQuote quote,
    bool requireLiveProvider = false,
  }) {
    if (requireLiveProvider) {
      throw const StudioException(cloudLiveProviderDisabled, 'provider');
    }
    liveNetworkCalls = 0;
    paidApiSpendUsd = 0;
    final attempt = (_attempts[idempotencyKey] ?? 0) + 1;
    _attempts[idempotencyKey] = attempt;
    final planned = _outcomes[idempotencyKey] ?? defaultOutcome;
    if (planned == FakeCloudOutcome.transientThenSuccess) {
      if (attempt == 1) {
        simulatedLatencyMs = 25;
        return FakeCloudDispatchResult(
          outcome: FakeCloudOutcome.transientThenSuccess,
          attempt: attempt,
          httpStatus: 429,
          detail: 'simulated 429, will retry, no live network',
        );
      }
      simulatedLatencyMs = 10;
      return FakeCloudDispatchResult(
        outcome: FakeCloudOutcome.success,
        attempt: attempt,
        httpStatus: 200,
        detail: 'simulated success after transient 429',
      );
    }
    simulatedLatencyMs = planned == FakeCloudOutcome.success ? 10 : 5;
    return FakeCloudDispatchResult(
      outcome: planned,
      attempt: attempt,
      httpStatus: switch (planned) {
        FakeCloudOutcome.success => 200,
        FakeCloudOutcome.failure => 500,
        FakeCloudOutcome.cancelled => 499,
        FakeCloudOutcome.transientThenSuccess => 503,
      },
      requoteMicroUsd: driftMicroUsd,
      detail: 'simulated ${planned.name}, liveNetworkCalls=0',
    );
  }
}
