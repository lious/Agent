import 'package:studio_contracts/studio_contracts.dart';

import 'billing_clock.dart';
import 'billing_codes.dart';
import 'entitlement_ledger.dart';
import 'offline_entitlement_cache.dart';
import 'quota_meter.dart';
import 'receipt_verifier.dart';
import 'store_billing_ports.dart';
import 'subscription_catalog.dart';
import 'subscription_state.dart';

/// Orchestrates catalog, state, quota, the official I-053 ledger, and a
/// store billing port. Demo / test builds use a [FakeStoreSimulator].
/// This service never claims V-022, never invents a payment vendor, and
/// never calls a paid API.
final class SubscriptionService {
  SubscriptionService({
    required this.port,
    EntitlementLedger? ledger,
    ReceiptVerifierPort? verifier,
    BillingClock? clock,
    SubscriptionCatalog? catalog,
    SubscriptionStateMachine? machine,
    int dailyPremiumLimit = 20,
    int cacheTtlSeconds = defaultCacheTtlSeconds,
    this.productionMode = true,
  }) : ledger = ledger ?? EntitlementLedger(),
       catalog = catalog ?? SubscriptionCatalog(),
       machine = machine ?? const SubscriptionStateMachine(),
       clock = clock ?? ManualBillingClock(),
       _session = freeSnapshot() {
    this.verifier =
        verifier ??
        LedgerReceiptVerifier(
          ledger: this.ledger,
          productionMode: productionMode,
        );
    quota = QuotaMeter(clock: this.clock, dailyPremiumLimit: dailyPremiumLimit);
    cache = OfflineEntitlementCache(
      clock: this.clock,
      ttlSeconds: cacheTtlSeconds,
    );
    cache.store(_session);
  }

  /// Dev / demo wiring: web checkout simulator, production-mode
  /// verifier (client-signed proofs still refused), no live store.
  factory SubscriptionService.demo({
    StoreBillingPort? port,
    BillingClock? clock,
  }) => SubscriptionService(
    port: port ?? WebCheckoutPort(),
    clock: clock ?? ManualBillingClock(),
    productionMode: true,
  );

  final StoreBillingPort port;
  final EntitlementLedger ledger;
  final SubscriptionCatalog catalog;
  final SubscriptionStateMachine machine;
  final BillingClock clock;
  final bool productionMode;
  late final ReceiptVerifierPort verifier;
  late final QuotaMeter quota;
  late final OfflineEntitlementCache cache;

  SubscriptionSnapshot _session;
  final _warnings = <String>[];

  bool get simulated => port.simulated;
  bool get liveStoreConnected => port.liveStoreConnected;
  bool get paidApiCalled => port.paidApiCalled || ledger.paidApiCalled;
  bool get storeSdkConnected => port.storeSdkConnected || ledger.storeSdkConnected;
  bool get v022Claimed => ledger.v022Claimed;
  bool get vendorInvented => ledger.vendorInvented;

  List<String> get warnings => List.unmodifiable(_warnings);
  List<CatalogProduct> get plans => SubscriptionCatalog.products;

  SubscriptionSnapshot current({bool useOfflineCache = false}) {
    var snapshot = machine.tick(_session, clock.now());
    if (snapshot.state != _session.state ||
        snapshot.validUntil != _session.validUntil) {
      final becameEntitled =
          snapshot.grantsPremiumAccess && !_session.grantsPremiumAccess;
      final renewed =
          snapshot.grantsPremiumAccess &&
          snapshot.validUntil != _session.validUntil &&
          snapshot.state == SubscriptionEntitlementState.active;
      _session = snapshot;
      _syncIncludedCredits(refill: becameEntitled || renewed);
      cache.store(_session);
    }
    if (!useOfflineCache) return snapshot;
    final read = cache.read();
    if (read.warning != null) {
      _note(read.warning!);
    }
    return read.snapshot;
  }

  Future<SubscriptionSnapshot> purchase(
    String productId, {
    bool requireLiveStore = false,
  }) async {
    final product = catalog.byId(productId);
    if (product.tier == SubscriptionTier.free) {
      return current();
    }
    if (requireLiveStore || !port.simulated) {
      throw const StudioException(storeNotConnected, 'liveStore');
    }
    final result = await port.purchase(productId);
    return _acceptTransaction(result.transaction, product: product);
  }

  Future<SubscriptionSnapshot> restorePurchases({
    bool requireLiveStore = false,
  }) async {
    if (requireLiveStore || !port.simulated) {
      throw const StudioException(storeNotConnected, 'liveStore');
    }
    final restored = await port.restorePurchases();
    SubscriptionSnapshot snapshot = current();
    for (final item in restored) {
      final product = catalog.byId(item.transaction.productId);
      snapshot = _acceptTransaction(item.transaction, product: product);
    }
    return snapshot;
  }

  Future<SubscriptionSnapshot> cancelRenewal() async {
    final key = current().transactionKey;
    if (key == null) return current();
    await port.cancelRenewal(key);
    _session = current().copyWith(
      autoRenew: false,
      renewalCancelled: true,
    );
    cache.store(_session);
    return _session;
  }

  Future<SubscriptionSnapshot> refundCurrent() async {
    final key = current().transactionKey;
    if (key == null) return current();
    await port.refund(key);
    return _revokeOrRefund(SubscriptionEvent.refund, key);
  }

  Future<SubscriptionSnapshot> revokeCurrent() async {
    final key = current().transactionKey;
    if (key == null) return current();
    return _revokeOrRefund(SubscriptionEvent.revoke, key);
  }

  Future<SubscriptionSnapshot> startTrial({
    String productId = 'sku-pro-monthly',
  }) async {
    final product = catalog.byId(productId);
    _session = machine.apply(
      current: current(),
      event: SubscriptionEvent.startTrial,
      now: clock.now(),
      product: product,
    );
    _syncIncludedCredits(refill: true);
    cache.store(_session);
    return _session;
  }

  Future<SubscriptionSnapshot> failRenewalPayment() async {
    _session = machine.apply(
      current: current(),
      event: SubscriptionEvent.paymentFailed,
      now: clock.now(),
    );
    cache.store(_session);
    return _session;
  }

  Future<SubscriptionSnapshot> recoverRenewal() async {
    _session = machine.apply(
      current: current(),
      event: SubscriptionEvent.renewSuccess,
      now: clock.now(),
    );
    _syncIncludedCredits(refill: true);
    cache.store(_session);
    return _session;
  }

  QuotaPreflight preflight(String featureId, {int units = 1}) =>
      quota.preflight(
        featureId: featureId,
        snapshot: current(),
        units: units,
      );

  QuotaEntry debit({
    required String idempotencyKey,
    required String featureId,
    int units = 1,
  }) {
    final snapshot = current();
    final check = quota.preflight(
      featureId: featureId,
      snapshot: snapshot,
      units: units,
    );
    if (!check.allowed) {
      throw StudioException(check.code ?? entitlementRequired, featureId);
    }
    if (featureId == 'cloudCredits' && snapshot.grantsPremiumAccess) {
      ledger.startPaidCloudTask(
        state: snapshot.i053State,
        licenseWarningExemptsFee: false,
        subscriptionLiftsYuEOrPortraitOrVoice: false,
        paidShowsUninstalledCapability: false,
      );
    }
    return quota.debit(
      idempotencyKey: idempotencyKey,
      featureId: featureId,
      snapshot: snapshot,
      units: units,
    );
  }

  QuotaEntry refundDebit(String idempotencyKey) =>
      quota.refundDebit(idempotencyKey);

  /// Load the advisory offline cache (for an offline gate check).
  SubscriptionSnapshot offlineView() => current(useOfflineCache: true);

  void loadCorruptedCacheForTest(OfflineEntitlementEnvelope envelope) {
    cache.replace(envelope);
  }

  SubscriptionSnapshot _acceptTransaction(
    StoreTransaction transaction, {
    required CatalogProduct product,
  }) {
    if (transaction.kind != StoreProofKind.verifiedStore) {
      throw const StudioException(purchaseUnverified, 'receipt');
    }
    final proof = transaction.toProof();
    final alreadyUnits = ledger.unitsFor(proof);
    final receipt = verifier.verify(proof);
    if (!receipt.granted) {
      throw const StudioException(purchaseUnverified, 'receipt');
    }
    final replay = alreadyUnits > 0;
    if (product.tier == SubscriptionTier.cloudCreditsPack) {
      if (!replay) {
        quota.addPurchasedCredits(product.includedCloudCredits);
      }
      cache.store(_session);
      return current();
    }
    if (replay && current().transactionKey == transaction.transactionKey) {
      return current();
    }
    _session = machine.apply(
      current: current(),
      event: SubscriptionEvent.purchaseVerified,
      now: clock.now(),
      product: product,
      transactionKey: transaction.transactionKey,
    );
    _syncIncludedCredits(refill: true);
    cache.store(_session);
    return _session;
  }

  SubscriptionSnapshot _revokeOrRefund(
    SubscriptionEvent event,
    String transactionKey,
  ) {
    final proof = StoreProof(
      store: port.storeId,
      appId: port.appId,
      transactionKey: transactionKey,
      kind: StoreProofKind.verifiedStore,
      productId: current().productId,
    );
    ledger.revoke(proof);
    _session = machine.apply(
      current: current(),
      event: event,
      now: clock.now(),
    );
    quota.clearIncludedCredits();
    quota.clearPurchasedCredits();
    cache.store(_session);
    return _session;
  }

  void _syncIncludedCredits({bool refill = false}) {
    final snapshot = _session;
    if (!snapshot.grantsPremiumAccess) {
      quota.clearIncludedCredits();
      return;
    }
    if (refill) {
      quota.setIncludedCredits(
        snapshot.product.includedCloudCredits,
        windowId: quota.monthlyWindowId(),
        force: true,
      );
    }
  }

  void _note(String code) {
    if (!_warnings.contains(code)) _warnings.add(code);
  }
}
