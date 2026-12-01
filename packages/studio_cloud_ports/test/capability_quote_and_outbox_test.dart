import 'package:studio_billing/studio_billing.dart';
import 'package:studio_cloud_ports/studio_cloud_ports.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

CloudJobOutboxCoordinator coordinator({
  BillingClock? clock,
  CloudCreditPort? credits,
  FakeCloudProviderAdapter? provider,
  int perJobCapMicroUsd = 500000,
  int hourlyCapMicroUsd = 2000000,
  int dailyCapMicroUsd = 5000000,
}) => CloudJobOutboxCoordinator(
  clock: clock ?? ManualBillingClock(1000),
  credits: credits ?? MemoryCloudCreditPort(remainingCredits: 1000),
  provider: provider,
  perJobCapMicroUsd: perJobCapMicroUsd,
  hourlyCapMicroUsd: hourlyCapMicroUsd,
  dailyCapMicroUsd: dailyCapMicroUsd,
);

void main() {
  test('catalog descriptors stay simulated and never mark a live provider', () {
    for (final item in CloudCapabilityCatalog.all) {
      expect(item.liveProviderConnected, isFalse);
      expect(item.paidApiCalled, isFalse);
      expect(item.officialVersion, 'catalog-v1');
    }
    expect(
      const CloudCapabilityCatalog().byId('cloud-video-gen').kind,
      CloudCapabilityKind.videoGeneration,
    );
    expect(
      () => const CloudCapabilityCatalog().byId('cloud-unknown'),
      code(cloudCapabilityUnknown),
    );
  });

  test('unsupported modes and expired quotes are refused before submit', () {
    final clock = ManualBillingClock(10);
    final box = coordinator(clock: clock);
    expect(
      () => box.quote(capabilityId: 'cloud-image-gen', mode: 'unknown-mode'),
      code(cloudUnsupportedMode),
    );
    final quote = box.quote(capabilityId: 'cloud-image-gen', mode: 'text-to-image');
    expect(quote.requiresConfirmation, isTrue);
    expect(quote.currency, 'USD');
    expect(quote.toJson()['priceSource'], 'local-code-layer-catalog');
    clock.advanceTo(quote.ttlUntil);
    expect(
      () => box.submit(
        idempotencyKey: 'job-expired',
        quoteId: quote.quoteId,
        maxBudgetMicroUsd: 500000,
        confirmationToken: box.confirm(quote.quoteId).token,
      ),
      code(cloudQuoteExpired),
    );
  });

  test('a missing local pack is never silently promoted to a paid cloud job', () {
    final box = coordinator();
    final quote = box.quote(
      capabilityId: 'cloud-audio-asr',
      mode: 'asr',
      localPackMissing: true,
    );
    expect(quote.localPackMissing, isTrue);
    expect(
      () => box.submit(
        idempotencyKey: 'asr-silent',
        quoteId: quote.quoteId,
        maxBudgetMicroUsd: 500000,
      ),
      code(localPackMissingNoCloudPromotion),
    );
    expect(box.jobs, isEmpty);
    expect(box.credits.remainingCredits, 1000);
    final token = box.confirm(quote.quoteId).token;
    final job = box.submit(
      idempotencyKey: 'asr-confirmed',
      quoteId: quote.quoteId,
      maxBudgetMicroUsd: 500000,
      confirmationToken: token,
    );
    expect(job.state, CloudJobState.queued);
    expect(job.localPackMissing, isTrue);
    expect(box.credits.remainingCredits, 1000 - quote.creditCost);
  });

  test('paid quotes without a confirmation token are refused', () {
    final box = coordinator();
    final quote = box.quote(
      capabilityId: 'cloud-video-gen',
      mode: 'text-to-video',
    );
    expect(
      () => box.submit(
        idempotencyKey: 'no-token',
        quoteId: quote.quoteId,
        maxBudgetMicroUsd: 500000,
      ),
      code(cloudConfirmationRequired),
    );
    expect(
      () => box.submit(
        idempotencyKey: 'bad-token',
        quoteId: quote.quoteId,
        maxBudgetMicroUsd: 500000,
        confirmationToken: 'confirm-forged',
      ),
      code(cloudConfirmationRequired),
    );
  });

  test('the same idempotency key never double-debits or double-dispatches', () {
    final provider = FakeCloudProviderAdapter();
    final box = coordinator(provider: provider);
    final quote = box.quote(
      capabilityId: 'cloud-image-gen',
      mode: 'text-to-image',
    );
    final token = box.confirm(quote.quoteId).token;
    final first = box.submit(
      idempotencyKey: 'same-key',
      quoteId: quote.quoteId,
      maxBudgetMicroUsd: 500000,
      confirmationToken: token,
    );
    final remaining = box.credits.remainingCredits;
    final again = box.submit(
      idempotencyKey: 'same-key',
      quoteId: quote.quoteId,
      maxBudgetMicroUsd: 500000,
      confirmationToken: token,
    );
    expect(again.jobId, first.jobId);
    expect(box.credits.remainingCredits, remaining);
    final done = box.dispatch('same-key');
    expect(done.state, CloudJobState.completed);
    expect(box.dispatchedOnceCount, 1);
    expect(box.dispatch('same-key').state, CloudJobState.completed);
    expect(box.dispatchedOnceCount, 1);
    expect(box.liveNetworkCalls, 0);
    expect(box.paidApiSpendUsd, 0);
    expect(box.paidApiCalled, isFalse);
    expect(box.liveProviderConnected, isFalse);
    expect(box.v019Claimed, isFalse);
    expect(box.v021Claimed, isFalse);
  });

  test('transient 429 retries without a second debit; failure and cancel refund', () {
    final credits = MemoryCloudCreditPort(remainingCredits: 100);
    final box = coordinator(
      credits: credits,
      provider: FakeCloudProviderAdapter(
        defaultOutcome: FakeCloudOutcome.transientThenSuccess,
      ),
    );
    final quote = box.quote(capabilityId: 'cloud-audio-tts', mode: 'tts');
    final token = box.confirm(quote.quoteId).token;
    box.submit(
      idempotencyKey: 'retry-tts',
      quoteId: quote.quoteId,
      maxBudgetMicroUsd: 500000,
      confirmationToken: token,
    );
    final afterDebit = credits.remainingCredits;
    final first = box.dispatch('retry-tts');
    expect(first.state, CloudJobState.dispatched);
    expect(first.attemptCount, 1);
    expect(credits.remainingCredits, afterDebit);
    final second = box.retry('retry-tts');
    expect(second.state, CloudJobState.completed);
    expect(second.attemptCount, 2);
    expect(credits.remainingCredits, afterDebit);
    expect(box.liveNetworkCalls, 0);

    final failing = coordinator(
      credits: MemoryCloudCreditPort(remainingCredits: 100),
      provider: FakeCloudProviderAdapter(defaultOutcome: FakeCloudOutcome.failure),
    );
    final failQuote = failing.quote(
      capabilityId: 'cloud-vl-parse',
      mode: 'vl-parse',
    );
    failing.submit(
      idempotencyKey: 'fail-vl',
      quoteId: failQuote.quoteId,
      maxBudgetMicroUsd: 500000,
      confirmationToken: failing.confirm(failQuote.quoteId).token,
    );
    expect(failing.credits.remainingCredits, 100 - failQuote.creditCost);
    expect(failing.dispatch('fail-vl').state, CloudJobState.failed);
    expect(failing.credits.remainingCredits, 100);

    final cancelling = coordinator(
      credits: MemoryCloudCreditPort(remainingCredits: 100),
    );
    final cancelQuote = cancelling.quote(
      capabilityId: 'cloud-image-gen',
      mode: 'image-edit',
    );
    cancelling.submit(
      idempotencyKey: 'cancel-img',
      quoteId: cancelQuote.quoteId,
      maxBudgetMicroUsd: 500000,
      confirmationToken: cancelling.confirm(cancelQuote.quoteId).token,
    );
    expect(cancelling.cancel('cancel-img').state, CloudJobState.cancelled);
    expect(cancelling.credits.remainingCredits, 100);
  });

  test('per-job, hourly, and daily caps raise CLOUD_BUDGET_CAP_EXCEEDED', () {
    final clock = ManualBillingClock(10_000);
    final box = coordinator(
      clock: clock,
      perJobCapMicroUsd: 100000,
      hourlyCapMicroUsd: 80000,
    );
    final quote = box.quote(
      capabilityId: 'cloud-video-gen',
      mode: 'text-to-video',
    );
    expect(quote.estimatedMicroUsd, 200000);
    expect(
      () => box.submit(
        idempotencyKey: 'too-big',
        quoteId: quote.quoteId,
        maxBudgetMicroUsd: 500000,
        confirmationToken: box.confirm(quote.quoteId).token,
      ),
      code(cloudBudgetCapExceeded),
    );

    final tight = coordinator(clock: clock, dailyCapMicroUsd: 40000);
    final image = tight.quote(
      capabilityId: 'cloud-image-gen',
      mode: 'text-to-image',
    );
    expect(image.estimatedMicroUsd, 50000);
    expect(
      () => tight.submit(
        idempotencyKey: 'daily-cap',
        quoteId: image.quoteId,
        maxBudgetMicroUsd: 500000,
        confirmationToken: tight.confirm(image.quoteId).token,
      ),
      code(cloudBudgetCapExceeded),
    );
  });

  test('quote drift is a cost spike and refunds any reserved credits', () {
    final credits = MemoryCloudCreditPort(remainingCredits: 100);
    final provider = FakeCloudProviderAdapter(driftMicroUsd: 400000);
    final box = coordinator(credits: credits, provider: provider);
    final quote = box.quote(
      capabilityId: 'cloud-image-gen',
      mode: 'text-to-image',
    );
    // 400000 / 50000 = 8x > 1.2 spike ratio
    expect(
      () => box.submit(
        idempotencyKey: 'spike',
        quoteId: quote.quoteId,
        maxBudgetMicroUsd: 500000,
        confirmationToken: box.confirm(quote.quoteId).token,
      ),
      code(cloudCostSpikeBlocked),
    );
    expect(credits.remainingCredits, 100);

    final late = coordinator(
      credits: MemoryCloudCreditPort(remainingCredits: 100),
      provider: FakeCloudProviderAdapter(),
    );
    final lateQuote = late.quote(
      capabilityId: 'cloud-image-gen',
      mode: 'text-to-image',
    );
    late.submit(
      idempotencyKey: 'late-spike',
      quoteId: lateQuote.quoteId,
      maxBudgetMicroUsd: 500000,
      confirmationToken: late.confirm(lateQuote.quoteId).token,
    );
    late.provider.driftMicroUsd = 400000;
    expect(() => late.dispatch('late-spike'), code(cloudCostSpikeBlocked));
    expect(late.byKey('late-spike')!.state, CloudJobState.blockedBudget);
    expect(late.credits.remainingCredits, 100);
  });

  test('requiring a live provider is CLOUD_LIVE_PROVIDER_DISABLED', () {
    final box = coordinator();
    final quote = box.quote(
      capabilityId: 'cloud-image-gen',
      mode: 'text-to-image',
    );
    expect(
      () => box.submit(
        idempotencyKey: 'live',
        quoteId: quote.quoteId,
        maxBudgetMicroUsd: 500000,
        confirmationToken: box.confirm(quote.quoteId).token,
        requireLiveProvider: true,
      ),
      code(cloudLiveProviderDisabled),
    );
  });

  test('billing quota adapter debits and refunds through studio_billing', () async {
    final billing = SubscriptionService.demo(clock: ManualBillingClock(1));
    await billing.purchase('sku-cloud-credits');
    expect(billing.quota.cloudCreditsRemaining, 50);
    final box = coordinator(credits: BillingQuotaCloudCreditPort(billing));
    final quote = box.quote(
      capabilityId: 'cloud-image-gen',
      mode: 'text-to-image',
    );
    box.submit(
      idempotencyKey: 'bill-1',
      quoteId: quote.quoteId,
      maxBudgetMicroUsd: 500000,
      confirmationToken: box.confirm(quote.quoteId).token,
    );
    expect(billing.quota.cloudCreditsRemaining, 45);
    box.cancel('bill-1');
    expect(billing.quota.cloudCreditsRemaining, 50);
    expect(billing.paidApiCalled, isFalse);
  });
}
