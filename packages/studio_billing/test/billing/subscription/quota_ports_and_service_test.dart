import 'package:studio_billing/studio_billing.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

SubscriptionService service({BillingClock? clock, StoreBillingPort? port}) =>
    SubscriptionService.demo(clock: clock, port: port);

void main() {
  test('local free features stay available after expiry, refund, and revoke', () async {
    final clock = ManualBillingClock(100);
    final svc = service(clock: clock);
    expect(svc.preflight('localEdit').allowed, isTrue);
    await svc.purchase('sku-pro-monthly');
    expect(svc.current().state, SubscriptionEntitlementState.active);
    await svc.cancelRenewal();
    clock.advanceTo(svc.current().validUntil!);
    expect(svc.current().state, SubscriptionEntitlementState.expired);
    expect(svc.preflight('localExport').allowed, isTrue);
    expect(svc.preflight('localCaptions').code, localFreeFeatureUnlocked);
    expect(svc.preflight('premiumExport').allowed, isFalse);
    expect(svc.preflight('premiumExport').code, entitlementRequired);
    await svc.purchase('sku-pro-monthly');
    await svc.refundCurrent();
    expect(svc.current().state, SubscriptionEntitlementState.refunded);
    expect(svc.preflight('localEdit').allowed, isTrue);
    expect(svc.preflight('cloudCredits').code, entitlementRequired);
  });

  test('quota debit is idempotent, refunds once, and refuses over-limit uses', () async {
    final svc = service();
    await svc.purchase('sku-pro-monthly');
    expect(svc.quota.cloudCreditsRemaining, 100);
    final first = svc.debit(
      idempotencyKey: 'debit-1',
      featureId: 'cloudCredits',
      units: 40,
    );
    expect(first.units, 40);
    expect(svc.quota.cloudCreditsRemaining, 60);
    final again = svc.debit(
      idempotencyKey: 'debit-1',
      featureId: 'cloudCredits',
      units: 40,
    );
    expect(again.idempotencyKey, first.idempotencyKey);
    expect(svc.quota.cloudCreditsRemaining, 60);
    expect(
      () => svc.debit(
        idempotencyKey: 'debit-2',
        featureId: 'cloudCredits',
        units: 80,
      ),
      code(quotaExceeded),
    );
    final refunded = svc.refundDebit('debit-1');
    expect(refunded.refunded, isTrue);
    expect(svc.quota.cloudCreditsRemaining, 100);
    expect(svc.refundDebit('debit-1').refunded, isTrue);

    for (var i = 0; i < 20; i++) {
      svc.debit(idempotencyKey: 'premium-$i', featureId: 'premiumExport');
    }
    expect(
      () =>
          svc.debit(idempotencyKey: 'premium-overflow', featureId: 'premiumExport'),
      code(quotaExceeded),
    );
  });

  test('cloud credit packs work without a subscription and restore does not refill them', () async {
    final svc = service();
    await svc.purchase('sku-cloud-credits');
    expect(svc.current().state, SubscriptionEntitlementState.free);
    expect(svc.quota.purchasedCredits, 50);
    svc.debit(idempotencyKey: 'c1', featureId: 'cloudCredits', units: 10);
    expect(svc.quota.cloudCreditsRemaining, 40);
    await svc.restorePurchases();
    expect(svc.quota.purchasedCredits, 40);
    expect(svc.ledger.grantCount, 1);
    expect(svc.preflight('premiumExport').code, entitlementRequired);
  });

  test('duplicate store transactions and restore replay do not grant twice', () async {
    final simulator = FakeStoreSimulator(storeId: 'web-checkout');
    final port = WebCheckoutPort(simulator);
    final svc = service(port: port);
    final first = await svc.purchase('sku-pro-annual');
    expect(first.state, SubscriptionEntitlementState.active);
    expect(svc.ledger.grantCount, 1);
    final restored = await svc.restorePurchases();
    expect(restored.transactionKey, first.transactionKey);
    expect(svc.ledger.grantCount, 1);
    expect(svc.quota.includedCredits, 1400);
  });

  test('unverified and client-signed proofs never unlock paid features', () async {
    final simulator = FakeStoreSimulator(storeId: 'app-store');
    final port = AppStoreKit2Port(simulator);
    final svc = SubscriptionService(
      port: port,
      clock: ManualBillingClock(),
      productionMode: true,
    );
    final unverified = simulator.issue(
      productId: 'sku-pro-monthly',
      kind: StoreProofKind.unverified,
      transactionKey: 'txn-unverified',
    );
    expect(
      () => svc.verifier.verify(unverified.toProof()),
      code(purchaseUnverified),
    );
    expect(svc.current().grantsPremiumAccess, isFalse);
    expect(
      () => svc.verifier.verify(
        StoreProof(
          store: 'app-store',
          appId: 'studio.app',
          transactionKey: 'txn-forge',
          kind: StoreProofKind.clientSigned,
        ),
      ),
      code('UNTRUSTED_PROOF'),
    );
    expect(svc.paidApiCalled, isFalse);
    expect(svc.storeSdkConnected, isFalse);
    expect(svc.v022Claimed, isFalse);
    expect(svc.liveStoreConnected, isFalse);
    expect(
      () => svc.purchase('sku-pro-monthly', requireLiveStore: true),
      code(storeNotConnected),
    );
  });

  test('refunded transaction cannot be delivered again; a new key can re-subscribe', () async {
    final svc = service();
    final first = await svc.purchase('sku-pro-monthly');
    final oldKey = first.transactionKey!;
    await svc.refundCurrent();
    expect(svc.current().state, SubscriptionEntitlementState.refunded);
    expect(
      () => svc.ledger.verifyAndDeliver(
        StoreProof(
          store: svc.port.storeId,
          appId: svc.port.appId,
          transactionKey: oldKey,
          kind: StoreProofKind.verifiedStore,
          productId: 'sku-pro-monthly',
        ),
      ),
      code('ENTITLEMENT_REVOKED'),
    );
    final again = await svc.purchase('sku-pro-monthly');
    expect(again.state, SubscriptionEntitlementState.active);
    expect(again.transactionKey, isNot(oldKey));
    expect(svc.ledger.grantCount, 2);
  });

  test('stale or corrupted offline cache never unlocks paid features', () {
    final clock = ManualBillingClock(50);
    final cache = OfflineEntitlementCache(clock: clock, ttlSeconds: 10);
    cache.store(
      const SubscriptionSnapshot(
        state: SubscriptionEntitlementState.active,
        productId: 'sku-pro-monthly',
        autoRenew: true,
        transactionKey: 'txn-cache',
        validUntil: 10_000,
      ),
    );
    expect(cache.read().snapshot.grantsPremiumAccess, isTrue);
    clock.advanceTo(70);
    final stale = cache.read();
    expect(stale.warning, entitlementCacheStale);
    expect(stale.snapshot.cacheStale, isTrue);
    expect(stale.snapshot.grantsPremiumAccess, isFalse);
    expect(stale.snapshot.localFreeFeaturesAvailable, isTrue);

    final good = OfflineEntitlementEnvelope.checksumFor(
      productId: 'sku-pro-monthly',
      state: SubscriptionEntitlementState.active,
      cachedAt: 80,
      ttlUntil: 10_000,
      autoRenew: true,
    );
    cache.replace(
      OfflineEntitlementEnvelope(
        productId: 'sku-pro-monthly',
        state: SubscriptionEntitlementState.active,
        cachedAt: 80,
        ttlUntil: 10_000,
        checksum: 'tampered-$good',
        autoRenew: true,
      ),
    );
    clock.advanceTo(80);
    final corrupted = cache.read();
    expect(corrupted.warning, entitlementCacheStale);
    expect(corrupted.snapshot.grantsPremiumAccess, isFalse);
    expect(corrupted.snapshot.localFreeFeaturesAvailable, isTrue);
  });

  test('clock rollback is refused; billing retry and grace stay entitled until they elapse', () async {
    final clock = ManualBillingClock(1);
    final svc = service(clock: clock);
    await svc.purchase('sku-pro-monthly');
    expect(() => clock.advanceTo(0), code('CLOCK_ROLLBACK'));
    await svc.failRenewalPayment();
    expect(svc.current().state, SubscriptionEntitlementState.billingRetry);
    expect(svc.preflight('premiumExport').allowed, isTrue);
    clock.advanceTo(svc.current().retryUntil!);
    expect(svc.current().state, SubscriptionEntitlementState.gracePeriod);
    expect(svc.preflight('collaborationSync').allowed, isTrue);
    await svc.recoverRenewal();
    expect(svc.current().state, SubscriptionEntitlementState.active);
    await svc.failRenewalPayment();
    clock.advanceTo(svc.current().retryUntil!);
    clock.advanceTo(svc.current().graceUntil!);
    expect(svc.current().state, SubscriptionEntitlementState.expired);
    expect(svc.preflight('priorityQueue').code, entitlementRequired);
    expect(svc.preflight('localEdit').allowed, isTrue);
  });

  test('branded store ports are simulators and do not connect a live SDK', () async {
    final ports = <StoreBillingPort>[
      AppStoreKit2Port(),
      GooglePlayBillingPort(),
      MicrosoftStoreBillingPort(),
      WebCheckoutPort(),
    ];
    expect(
      ports.map((p) => p.storeId).toList(),
      ['app-store', 'play-store', 'microsoft-store', 'web-checkout'],
    );
    for (final port in ports) {
      expect(port.simulated, isTrue);
      expect(port.liveStoreConnected, isFalse);
      expect(port.paidApiCalled, isFalse);
      expect(port.storeSdkConnected, isFalse);
      final bought = await port.purchase('sku-pro-monthly');
      expect(bought.simulated, isTrue);
      expect(bought.transaction.kind, StoreProofKind.verifiedStore);
      final restored = await port.restorePurchases();
      expect(restored, hasLength(1));
      expect(
        () => port.purchase('sku-pro-monthly', requireLiveStore: true),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', storeNotConnected),
        ),
      );
    }
  });

  test('trial converts or expires without locking local editing', () async {
    final clock = ManualBillingClock(5);
    final svc = service(clock: clock);
    await svc.startTrial();
    expect(svc.current().state, SubscriptionEntitlementState.trialing);
    expect(svc.preflight('premiumExport').allowed, isTrue);
    clock.advanceTo(svc.current().validUntil!);
    expect(svc.current().state, SubscriptionEntitlementState.expired);
    expect(svc.preflight('localEdit').allowed, isTrue);
  });

  test('I-053 honesty flags stay false on the 4.80 service', () {
    final svc = service();
    expect(svc.paidApiCalled, isFalse);
    expect(svc.storeSdkConnected, isFalse);
    expect(svc.v022Claimed, isFalse);
    expect(svc.vendorInvented, isFalse);
    expect(svc.ledger.defaultDomesticPaymentVendor, isFalse);
    expect(svc.ledger.cacheInProjectPack, isFalse);
    expect(svc.ledger.exportProjectPack()['entitlementCache'], isEmpty);
  });
}
