import 'package:studio_billing/studio_billing.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0602 — distinct billing refuse / gate paths (Linux, code-layer).
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

StoreProof proof(StoreProofKind kind, {bool priceKnown = true}) => StoreProof(
      store: 'test-store',
      appId: 'app1',
      transactionKey: 'txn-1',
      kind: kind,
      priceKnown: priceKnown,
    );

void main() {
  test('L0602 EXC.CLOCK_ROLLBACK advanceTo past', () {
    final clock = ManualBillingClock(10);
    expect(() => clock.advanceTo(5), code('CLOCK_ROLLBACK'));
  });

  test('L0602 EXC.CLOCK_ROLLBACK advanceBy negative', () {
    final clock = ManualBillingClock(1);
    expect(() => clock.advanceBy(-1), code('CLOCK_ROLLBACK'));
  });

  test('L0602 EXC.PRICE_UNKNOWN live store product', () {
    expect(
      () => CatalogProduct(
        productId: 'sku-live',
        tier: SubscriptionTier.proMonthly,
        displayName: 'Pro',
        billingPeriod: BillingPeriod.month,
        listPriceMinorUnits: 999,
        currency: 'USD',
        includedCloudCredits: 0,
        features: premiumFeatureIds,
        catalogOnly: false,
      ),
      code('PRICE_UNKNOWN'),
    );
  });

  test('L0602 EXC.PRICE_UNKNOWN negative list price', () {
    expect(
      () => CatalogProduct(
        productId: 'sku-neg',
        tier: SubscriptionTier.free,
        displayName: 'Free',
        billingPeriod: BillingPeriod.none,
        listPriceMinorUnits: -1,
        currency: 'USD',
        includedCloudCredits: 0,
        features: localFreeFeatureIds,
      ),
      code('PRICE_UNKNOWN'),
    );
  });

  test('L0602 CatalogProduct free catalog ok', () {
    final p = CatalogProduct(
      productId: 'sku-free',
      tier: SubscriptionTier.free,
      displayName: 'Free',
      billingPeriod: BillingPeriod.none,
      listPriceMinorUnits: 0,
      currency: 'USD',
      includedCloudCredits: 0,
      features: localFreeFeatureIds,
    );
    expect(p.isLiveStorePrice, isFalse);
  });

  test('L0602 EXC.UNTRUSTED_PROOF ledger clientSigned', () {
    final ledger = EntitlementLedger();
    expect(
      () => ledger.verifyAndDeliver(proof(StoreProofKind.clientSigned)),
      code('UNTRUSTED_PROOF'),
    );
  });

  test('L0602 EXC.PRICE_UNKNOWN ledger offer', () {
    final ledger = EntitlementLedger();
    expect(
      () => ledger.verifyAndDeliver(
        proof(StoreProofKind.verifiedStore, priceKnown: false),
      ),
      code('PRICE_UNKNOWN'),
    );
  });

  test('L0602 EXC.ENTITLEMENT_REVOKED after revoke', () {
    final ledger = EntitlementLedger();
    final p = proof(StoreProofKind.verifiedStore);
    ledger.verifyAndDeliver(p);
    ledger.revoke(p);
    expect(() => ledger.verifyAndDeliver(p), code('ENTITLEMENT_REVOKED'));
  });

  test('L0602 EXC.UNTRUSTED_PROOF receipt verifier', () {
    final ledger = EntitlementLedger();
    final v = LedgerReceiptVerifier(ledger: ledger);
    expect(
      () => v.verify(proof(StoreProofKind.clientSigned)),
      code('UNTRUSTED_PROOF'),
    );
  });

  test('L0602 ManualBillingClock advance happy', () {
    final clock = ManualBillingClock(1);
    clock.advanceBy(5);
    expect(clock.now(), 6);
  });
}
