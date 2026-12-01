import 'package:studio_billing/studio_billing.dart';
import 'package:studio_contracts/studio_contracts.dart';

import 'capabilities.dart';
import 'codes.dart';
import 'credits.dart';
import 'fake_provider.dart';
import 'quote.dart';

enum CloudJobState {
  pendingApproval,
  queued,
  dispatched,
  completed,
  failed,
  cancelled,
  blockedBudget,
}

final class CloudOutboxJob {
  CloudOutboxJob({
    required this.jobId,
    required this.idempotencyKey,
    required this.quoteId,
    required this.capabilityId,
    required this.mode,
    required this.maxBudgetMicroUsd,
    required this.creditCost,
    required this.estimatedMicroUsd,
    required this.state,
    this.attemptCount = 0,
    this.confirmationToken,
    this.detail = '',
    this.localPackMissing = false,
  });

  final String jobId, idempotencyKey, quoteId, capabilityId, mode;
  final int maxBudgetMicroUsd, creditCost, estimatedMicroUsd;
  final String? confirmationToken;
  final bool localPackMissing;
  CloudJobState state;
  int attemptCount;
  String detail;

  bool get isTerminal =>
      state == CloudJobState.completed ||
      state == CloudJobState.failed ||
      state == CloudJobState.cancelled ||
      state == CloudJobState.blockedBudget;

  Map<String, Object?> toJson() => {
    'jobId': jobId,
    'idempotencyKey': idempotencyKey,
    'quoteId': quoteId,
    'capabilityId': capabilityId,
    'mode': mode,
    'maxBudgetMicroUsd': maxBudgetMicroUsd,
    'creditCost': creditCost,
    'estimatedMicroUsd': estimatedMicroUsd,
    'state': state.name,
    'attemptCount': attemptCount,
    'localPackMissing': localPackMissing,
    'detail': detail,
  };
}

/// Persistent-shape (in-memory) outbox, idempotent dispatch, and
/// cost-spike / budget circuit breaker. This is not a deployed
/// serverless worker and not a V-021 qualification.
final class CloudJobOutboxCoordinator {
  CloudJobOutboxCoordinator({
    required this.clock,
    required this.credits,
    CloudCapabilityQuotePort? quotes,
    FakeCloudProviderAdapter? provider,
    this.perJobCapMicroUsd = 500000,
    this.hourlyCapMicroUsd = 2000000,
    this.dailyCapMicroUsd = 5000000,
    this.spikeRatioNumerator = 6,
    this.spikeRatioDenominator = 5,
  }) : quotes = quotes ?? CloudCapabilityQuotePort(clock: clock),
       provider = provider ?? FakeCloudProviderAdapter();

  final BillingClock clock;
  final CloudCreditPort credits;
  final CloudCapabilityQuotePort quotes;
  final FakeCloudProviderAdapter provider;
  final int perJobCapMicroUsd, hourlyCapMicroUsd, dailyCapMicroUsd;
  final int spikeRatioNumerator, spikeRatioDenominator;

  final _jobs = <String, CloudOutboxJob>{};
  final _jobsById = <String, CloudOutboxJob>{};
  final _confirmations = <String, CloudQuoteConfirmation>{};
  final _spend = <({int at, int microUsd})>[];
  var _serial = 0;
  var liveNetworkCalls = 0;
  var paidApiSpendUsd = 0;
  var dispatchedOnceCount = 0;

  bool get liveProviderConnected => false;
  bool get paidApiCalled => false;
  bool get v019Claimed => false;
  bool get v021Claimed => false;
  CloudCapabilityCatalog get catalog => quotes.catalog;
  List<CloudOutboxJob> get jobs => List.unmodifiable(_jobs.values);

  CloudJobQuote quote({
    required String capabilityId,
    required String mode,
    bool localPackMissing = false,
  }) => quotes.quote(
    capabilityId: capabilityId,
    mode: mode,
    localPackMissing: localPackMissing,
  );

  /// Binds an explicit user confirmation to a specific quote fingerprint.
  CloudQuoteConfirmation confirm(String quoteId) {
    final quote = quotes.requireQuote(quoteId, now: clock.now());
    final token = 'confirm-$quoteId-${quote.fingerprint}';
    final confirmation = CloudQuoteConfirmation(
      token: token,
      quoteId: quoteId,
      fingerprint: quote.fingerprint,
      confirmedAt: clock.now(),
    );
    _confirmations[quoteId] = confirmation;
    return confirmation;
  }

  /// Enqueue a paid cloud job. A missing local pack without a matching
  /// confirmation token is [localPackMissingNoCloudPromotion]. The same
  /// [idempotencyKey] never double-debits or double-dispatches.
  CloudOutboxJob submit({
    required String idempotencyKey,
    required String quoteId,
    required int maxBudgetMicroUsd,
    String? confirmationToken,
    bool requireLiveProvider = false,
  }) {
    requireId(idempotencyKey);
    final existing = _jobs[idempotencyKey];
    if (existing != null) return existing;
    if (requireLiveProvider) {
      throw const StudioException(cloudLiveProviderDisabled, 'submit');
    }

    final quote = quotes.requireQuote(quoteId, now: clock.now());
    if (quote.requiresConfirmation &&
        !_tokenMatches(quote, confirmationToken)) {
      if (quote.localPackMissing) {
        throw const StudioException(
          localPackMissingNoCloudPromotion,
          'submit',
        );
      }
      throw const StudioException(cloudConfirmationRequired, 'submit');
    }
    _guardBudget(quote.estimatedMicroUsd, maxBudgetMicroUsd);
    _guardSpike(quote);

    _serial += 1;
    final job = CloudOutboxJob(
      jobId: 'job-$_serial',
      idempotencyKey: idempotencyKey,
      quoteId: quote.quoteId,
      capabilityId: quote.capabilityId,
      mode: quote.mode,
      maxBudgetMicroUsd: maxBudgetMicroUsd,
      creditCost: quote.creditCost,
      estimatedMicroUsd: quote.estimatedMicroUsd,
      state: CloudJobState.queued,
      confirmationToken: confirmationToken,
      localPackMissing: quote.localPackMissing,
      detail: 'queued after explicit confirmation',
    );
    credits.debit(
      idempotencyKey: idempotencyKey,
      credits: quote.creditCost,
    );
    _jobs[idempotencyKey] = job;
    _jobsById[job.jobId] = job;
    liveNetworkCalls = 0;
    paidApiSpendUsd = 0;
    return job;
  }

  CloudOutboxJob dispatch(
    String idempotencyKey, {
    bool requireLiveProvider = false,
  }) {
    final job = _require(idempotencyKey);
    if (job.state == CloudJobState.completed ||
        job.state == CloudJobState.failed ||
        job.state == CloudJobState.cancelled ||
        job.state == CloudJobState.blockedBudget) {
      return job;
    }
    if (requireLiveProvider) {
      _block(job, cloudLiveProviderDisabled, refund: true);
      throw const StudioException(cloudLiveProviderDisabled, 'dispatch');
    }
    final quote = quotes.peek(job.quoteId);
    if (quote == null || quote.isExpired(clock.now())) {
      _block(job, cloudQuoteExpired, refund: true);
      throw const StudioException(cloudQuoteExpired, 'dispatch');
    }
    try {
      _guardSpike(quote, maxBudgetMicroUsd: job.maxBudgetMicroUsd);
    } on StudioException catch (error) {
      _block(job, error.code, refund: true);
      rethrow;
    }

    final alreadyDispatched = job.state == CloudJobState.dispatched;
    if (!alreadyDispatched) dispatchedOnceCount += 1;
    job.state = CloudJobState.dispatched;
    final result = provider.dispatch(
      idempotencyKey: idempotencyKey,
      quote: quote,
    );
    job.attemptCount = result.attempt;
    job.detail = result.detail;
    liveNetworkCalls = provider.liveNetworkCalls;
    paidApiSpendUsd = provider.paidApiSpendUsd;
    if (result.isTransient) {
      return job;
    }
    if (result.outcome == FakeCloudOutcome.cancelled) {
      job.state = CloudJobState.cancelled;
      credits.refund(idempotencyKey: idempotencyKey);
      return job;
    }
    if (result.outcome == FakeCloudOutcome.failure) {
      job.state = CloudJobState.failed;
      credits.refund(idempotencyKey: idempotencyKey);
      return job;
    }
    job.state = CloudJobState.completed;
    _spend.add((at: clock.now(), microUsd: job.estimatedMicroUsd));
    return job;
  }

  CloudOutboxJob retry(
    String idempotencyKey, {
    bool requireLiveProvider = false,
  }) => dispatch(idempotencyKey, requireLiveProvider: requireLiveProvider);

  CloudOutboxJob cancel(String idempotencyKey) {
    final job = _require(idempotencyKey);
    if (job.state == CloudJobState.completed) return job;
    if (job.state != CloudJobState.cancelled &&
        job.state != CloudJobState.failed &&
        job.state != CloudJobState.blockedBudget) {
      credits.refund(idempotencyKey: idempotencyKey);
    }
    job.state = CloudJobState.cancelled;
    job.detail = 'cancelled by user';
    return job;
  }

  CloudOutboxJob? byKey(String idempotencyKey) => _jobs[idempotencyKey];

  int spendSince(int fromInclusive) {
    var total = 0;
    for (final entry in _spend) {
      if (entry.at >= fromInclusive) total += entry.microUsd;
    }
    return total;
  }

  void _guardBudget(int estimatedMicroUsd, int maxBudgetMicroUsd) {
    if (estimatedMicroUsd > maxBudgetMicroUsd ||
        estimatedMicroUsd > perJobCapMicroUsd ||
        maxBudgetMicroUsd > perJobCapMicroUsd) {
      throw const StudioException(cloudBudgetCapExceeded, 'perJob');
    }
    final now = clock.now();
    if (spendSince(now - 60 * 60) + estimatedMicroUsd > hourlyCapMicroUsd) {
      throw const StudioException(cloudBudgetCapExceeded, 'hourly');
    }
    if (spendSince(now - 24 * 60 * 60) + estimatedMicroUsd > dailyCapMicroUsd) {
      throw const StudioException(cloudBudgetCapExceeded, 'daily');
    }
  }

  void _guardSpike(CloudJobQuote quote, {int? maxBudgetMicroUsd}) {
    final requote = provider.requoteMicroUsd(quote);
    if (requote == null) return;
    final drifted =
        requote * spikeRatioDenominator > quote.estimatedMicroUsd * spikeRatioNumerator;
    final overBudget =
        maxBudgetMicroUsd != null && requote > maxBudgetMicroUsd;
    if (drifted || overBudget || requote > perJobCapMicroUsd) {
      throw const StudioException(cloudCostSpikeBlocked, 'requote');
    }
  }

  bool _tokenMatches(CloudJobQuote quote, String? token) {
    if (token == null || token.isEmpty) return false;
    final confirmation = _confirmations[quote.quoteId];
    return confirmation != null &&
        confirmation.token == token &&
        confirmation.fingerprint == quote.fingerprint;
  }

  CloudOutboxJob _require(String idempotencyKey) {
    requireId(idempotencyKey);
    final job = _jobs[idempotencyKey];
    if (job == null) {
      throw const StudioException(cloudJobNotFound, 'outbox');
    }
    return job;
  }

  void _block(CloudOutboxJob job, String code, {required bool refund}) {
    job.state = CloudJobState.blockedBudget;
    job.detail = code;
    if (refund) {
      credits.refund(idempotencyKey: job.idempotencyKey);
    }
  }
}
