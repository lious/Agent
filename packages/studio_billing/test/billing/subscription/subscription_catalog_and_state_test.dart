import 'package:studio_billing/studio_billing.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('catalog SKUs are local definitions, not live store prices', () {
    final catalog = SubscriptionCatalog();
    expect(catalog.byId('sku-free').tier, SubscriptionTier.free);
    expect(catalog.byId('sku-pro-monthly').listPriceMinorUnits, 1200);
    expect(catalog.byId('sku-pro-annual').billingPeriod, BillingPeriod.year);
    expect(
      catalog.byId('sku-cloud-credits').tier,
      SubscriptionTier.cloudCreditsPack,
    );
    for (final product in SubscriptionCatalog.products) {
      expect(product.catalogOnly, isTrue);
      expect(product.isLiveStorePrice, isFalse);
      expect(product.toJson()['priceSource'], 'local-code-layer-catalog');
    }
    expect(catalog.isLocalFreeFeature('localEdit'), isTrue);
    expect(catalog.isLocalFreeFeature('cloudCredits'), isFalse);
    expect(() => catalog.byId('sku-unknown'), code(catalogProductUnknown));
  });

  test('state machine covers trial, active, billing retry, grace, expiry, refund, and revoke', () {
    const machine = SubscriptionStateMachine();
    var snap = freeSnapshot();
    snap = machine.apply(
      current: snap,
      event: SubscriptionEvent.startTrial,
      now: 10,
      product: SubscriptionCatalog.proMonthly,
    );
    expect(snap.state, SubscriptionEntitlementState.trialing);
    expect(snap.validUntil, 10 + machine.trialSeconds);
    expect(snap.grantsPremiumAccess, isTrue);
    expect(snap.localFreeFeaturesAvailable, isTrue);

    snap = machine.apply(
      current: snap,
      event: SubscriptionEvent.purchaseVerified,
      now: 20,
      product: SubscriptionCatalog.proMonthly,
      transactionKey: 'txn-pro-1',
    );
    expect(snap.state, SubscriptionEntitlementState.active);
    expect(snap.autoRenew, isTrue);

    final cancelled = snap.copyWith(autoRenew: false, renewalCancelled: true);
    final expired = machine.apply(
      current: cancelled,
      event: SubscriptionEvent.periodElapsed,
      now: cancelled.validUntil!,
    );
    expect(expired.state, SubscriptionEntitlementState.expired);
    expect(expired.grantsPremiumAccess, isFalse);
    expect(expired.localFreeFeaturesAvailable, isTrue);

    var retry = machine.apply(
      current: snap,
      event: SubscriptionEvent.paymentFailed,
      now: 30,
    );
    expect(retry.state, SubscriptionEntitlementState.billingRetry);
    retry = machine.apply(
      current: retry,
      event: SubscriptionEvent.retryWindowElapsed,
      now: 40,
    );
    expect(retry.state, SubscriptionEntitlementState.gracePeriod);
    final afterGrace = machine.apply(
      current: retry,
      event: SubscriptionEvent.graceElapsed,
      now: 50,
    );
    expect(afterGrace.state, SubscriptionEntitlementState.expired);

    expect(
      machine.apply(
        current: snap,
        event: SubscriptionEvent.refund,
        now: 60,
      ).state,
      SubscriptionEntitlementState.refunded,
    );
    expect(
      machine.apply(
        current: snap,
        event: SubscriptionEvent.revoke,
        now: 60,
      ).state,
      SubscriptionEntitlementState.revoked,
    );
  });

  test('renewal cancel is not immediate expiry; invalid transitions are refused', () {
    const machine = SubscriptionStateMachine();
    final active = machine.apply(
      current: freeSnapshot(),
      event: SubscriptionEvent.purchaseVerified,
      now: 1,
      product: SubscriptionCatalog.proAnnual,
      transactionKey: 'txn-annual',
    );
    final cancelled = active.copyWith(autoRenew: false, renewalCancelled: true);
    expect(cancelled.state, SubscriptionEntitlementState.active);
    expect(cancelled.validUntil, isNotNull);
    expect(
      () => machine.apply(
        current: freeSnapshot(),
        event: SubscriptionEvent.paymentFailed,
        now: 2,
      ),
      code(subscriptionTransitionInvalid),
    );
    final renewed = machine.tick(active, active.validUntil!);
    expect(renewed.state, SubscriptionEntitlementState.active);
    expect(renewed.validUntil, greaterThan(active.validUntil!));
  });

  test('I-053 EntitlementState mapping stays compatible with the frozen ledger enum', () {
    expect(freeSnapshot().i053State, EntitlementState.unknown);
    expect(
      freeSnapshot()
          .copyWith(state: SubscriptionEntitlementState.active)
          .i053State,
      EntitlementState.active,
    );
    expect(
      freeSnapshot()
          .copyWith(state: SubscriptionEntitlementState.gracePeriod)
          .i053State,
      EntitlementState.grace,
    );
    expect(
      freeSnapshot()
          .copyWith(state: SubscriptionEntitlementState.expired)
          .i053State,
      EntitlementState.expired,
    );
    expect(
      freeSnapshot()
          .copyWith(state: SubscriptionEntitlementState.refunded)
          .i053State,
      EntitlementState.revoked,
    );
  });
}
