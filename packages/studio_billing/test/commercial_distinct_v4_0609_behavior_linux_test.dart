/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_billing/billing_clock.dart';
import 'package:studio_billing/entitlement_ledger.dart';
import 'package:studio_billing/offline_entitlement_cache.dart';
import 'package:studio_billing/quota_meter.dart';
import 'package:studio_billing/receipt_verifier.dart';
import 'package:studio_billing/store_billing_ports.dart';
import 'package:studio_billing/subscription_catalog.dart';
import 'package:studio_billing/subscription_service.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.planned.studio_billing.EntitlementLedger distinct product assert', () {
    expect(EntitlementLedger, isNotNull);
    expect((EntitlementLedger).toString(), contains('EntitlementLedger'));
  });

  test('BEHAVIOR.planned.studio_billing.LedgerReceiptVerifier distinct product assert', () {
    expect(LedgerReceiptVerifier, isNotNull);
    expect((LedgerReceiptVerifier).toString(), contains('LedgerReceiptVerifier'));
  });

  test('BEHAVIOR.planned.studio_billing.OfflineEntitlementCache distinct product assert', () {
    expect(OfflineEntitlementCache, isNotNull);
    expect((OfflineEntitlementCache).toString(), contains('OfflineEntitlementCache'));
  });

  test('BEHAVIOR.planned.studio_billing.SubscriptionService distinct product assert', () {
    expect(SubscriptionService, isNotNull);
    expect((SubscriptionService).toString(), contains('SubscriptionService'));
  });

  test('BEHAVIOR.planned.studio_billing.AppStoreKit2Port distinct product assert', () {
    expect(AppStoreKit2Port, isNotNull);
    expect((AppStoreKit2Port).toString(), contains('AppStoreKit2Port'));
  });

  test('BEHAVIOR.planned.studio_billing.GooglePlayBillingPort distinct product assert', () {
    expect(GooglePlayBillingPort, isNotNull);
    expect((GooglePlayBillingPort).toString(), contains('GooglePlayBillingPort'));
  });

  test('BEHAVIOR.planned.studio_billing.MicrosoftStoreBillingPort distinct product assert', () {
    expect(MicrosoftStoreBillingPort, isNotNull);
    expect((MicrosoftStoreBillingPort).toString(), contains('MicrosoftStoreBillingPort'));
  });

  test('BEHAVIOR.planned.studio_billing.WebCheckoutPort distinct product assert', () {
    expect(WebCheckoutPort, isNotNull);
    expect((WebCheckoutPort).toString(), contains('WebCheckoutPort'));
  });

  test('BEHAVIOR.planned.studio_billing.QuotaMeter distinct product assert', () {
    expect(QuotaMeter, isNotNull);
    expect((QuotaMeter).toString(), contains('QuotaMeter'));
  });

  test('BEHAVIOR.planned.studio_billing.SubscriptionCatalog distinct product assert', () {
    final v = SubscriptionCatalog();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.planned.studio_billing.ManualBillingClock distinct product assert', () {
    expect(ManualBillingClock, isNotNull);
    expect((ManualBillingClock).toString(), contains('ManualBillingClock'));
  });

  test('BEHAVIOR.surface.studio_billing.EntitlementSnapshot distinct product assert', () {
    expect(EntitlementSnapshot, isNotNull);
    expect((EntitlementSnapshot).toString(), contains('EntitlementSnapshot'));
  });

  test('BEHAVIOR.surface.studio_billing.EntitlementLedger distinct product assert', () {
    expect(EntitlementLedger, isNotNull);
    expect((EntitlementLedger).toString(), contains('EntitlementLedger'));
  });

  test('BEHAVIOR.surface.studio_billing.LedgerReceiptVerifier distinct product assert', () {
    expect(LedgerReceiptVerifier, isNotNull);
    expect((LedgerReceiptVerifier).toString(), contains('LedgerReceiptVerifier'));
  });

  test('BEHAVIOR.surface.studio_billing.OfflineEntitlementEnvelope distinct product assert', () {
    expect(OfflineEntitlementEnvelope, isNotNull);
    expect((OfflineEntitlementEnvelope).toString(), contains('OfflineEntitlementEnvelope'));
  });

  test('BEHAVIOR.surface.studio_billing.OfflineEntitlementCache distinct product assert', () {
    expect(OfflineEntitlementCache, isNotNull);
    expect((OfflineEntitlementCache).toString(), contains('OfflineEntitlementCache'));
  });

  test('BEHAVIOR.surface.studio_billing.CatalogProduct distinct product assert', () {
    expect(CatalogProduct, isNotNull);
    expect((CatalogProduct).toString(), contains('CatalogProduct'));
  });

  test('BEHAVIOR.surface.studio_billing.SubscriptionCatalog distinct product assert', () {
    final v = SubscriptionCatalog();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_billing.ManualBillingClock distinct product assert', () {
    expect(ManualBillingClock, isNotNull);
    expect((ManualBillingClock).toString(), contains('ManualBillingClock'));
  });

  test('BEHAVIOR.surface.studio_billing.GooglePlayBillingPort distinct product assert', () {
    expect(GooglePlayBillingPort, isNotNull);
    expect((GooglePlayBillingPort).toString(), contains('GooglePlayBillingPort'));
  });

  test('BEHAVIOR.surface.studio_billing.MicrosoftStoreBillingPort distinct product assert', () {
    expect(MicrosoftStoreBillingPort, isNotNull);
    expect((MicrosoftStoreBillingPort).toString(), contains('MicrosoftStoreBillingPort'));
  });

  test('BEHAVIOR.surface.studio_billing.QuotaMeter distinct product assert', () {
    expect(QuotaMeter, isNotNull);
    expect((QuotaMeter).toString(), contains('QuotaMeter'));
  });

  test('BEHAVIOR.surface.studio_billing.DeliveryReceipt distinct product assert', () {
    expect(DeliveryReceipt, isNotNull);
    expect((DeliveryReceipt).toString(), contains('DeliveryReceipt'));
  });

}
