import 'package:studio_contracts/studio_contracts.dart';

import 'billing_codes.dart';
import 'entitlement_ledger.dart';
import 'subscription_catalog.dart';

/// A store transaction produced by a [StoreBillingPort].
final class StoreTransaction {
  StoreTransaction({
    required this.store,
    required this.appId,
    required this.productId,
    required this.transactionKey,
    required this.kind,
    this.autoRenew = true,
    this.priceKnown = true,
  }) {
    requireId(store);
    requireId(appId);
    requireId(productId);
    requireId(transactionKey);
  }

  final String store, appId, productId, transactionKey;
  final StoreProofKind kind;
  final bool autoRenew, priceKnown;

  StoreProof toProof() => StoreProof(
    store: store,
    appId: appId,
    transactionKey: transactionKey,
    kind: kind,
    productId: productId,
    priceKnown: priceKnown,
  );
}

final class PurchaseResult {
  const PurchaseResult({
    required this.transaction,
    required this.simulated,
  });

  final StoreTransaction transaction;
  final bool simulated;
}

final class RestoredPurchase {
  const RestoredPurchase({
    required this.transaction,
    required this.simulated,
  });

  final StoreTransaction transaction;
  final bool simulated;
}

/// Abstract billing port. Increment 4.80 ships four store-branded
/// adapters plus [FakeStoreSimulator]. None of them call a live store,
/// hold API keys, or set `liveStoreConnected` to true. This is not a
/// V-022 sandbox qualification.
abstract interface class StoreBillingPort {
  String get storeId;
  String get appId;
  bool get liveStoreConnected;
  bool get simulated;
  bool get paidApiCalled;
  bool get storeSdkConnected;

  Future<PurchaseResult> purchase(
    String productId, {
    bool requireLiveStore = false,
  });

  Future<List<RestoredPurchase>> restorePurchases({
    bool requireLiveStore = false,
  });

  Future<void> cancelRenewal(String transactionKey);

  Future<void> refund(String transactionKey);

  Future<void> markUnverified(String transactionKey);
}

/// In-memory store simulator shared by the four branded ports.
final class FakeStoreSimulator {
  FakeStoreSimulator({
    required this.storeId,
    this.appId = 'studio.app',
  });

  final String storeId, appId;
  final _transactions = <String, StoreTransaction>{};
  final _order = <String>[];
  var _serial = 0;
  var purchaseCount = 0;
  var restoreCount = 0;

  bool get liveStoreConnected => false;
  bool get simulated => true;
  bool get paidApiCalled => false;
  bool get storeSdkConnected => false;

  StoreTransaction issue({
    required String productId,
    StoreProofKind kind = StoreProofKind.verifiedStore,
    bool autoRenew = true,
    String? transactionKey,
  }) {
    SubscriptionCatalog().byId(productId);
    final key = transactionKey ?? 'txn-$storeId-${++_serial}';
    requireId(key);
    final existing = _transactions[key];
    if (existing != null) return existing;
    final txn = StoreTransaction(
      store: storeId,
      appId: appId,
      productId: productId,
      transactionKey: key,
      kind: kind,
      autoRenew: autoRenew,
    );
    _transactions[key] = txn;
    _order.add(key);
    return txn;
  }

  StoreTransaction purchase(
    String productId, {
    bool requireLiveStore = false,
    StoreProofKind kind = StoreProofKind.verifiedStore,
  }) {
    if (requireLiveStore) {
      throw const StudioException(storeNotConnected, 'liveStore');
    }
    purchaseCount += 1;
    return issue(productId: productId, kind: kind);
  }

  List<StoreTransaction> restore({bool requireLiveStore = false}) {
    if (requireLiveStore) {
      throw const StudioException(storeNotConnected, 'liveStore');
    }
    restoreCount += 1;
    return [
      for (final key in _order)
        if (_transactions[key]!.kind == StoreProofKind.verifiedStore)
          _transactions[key]!,
    ];
  }

  void cancelRenewal(String transactionKey) {
    final txn = _require(transactionKey);
    _transactions[transactionKey] = StoreTransaction(
      store: txn.store,
      appId: txn.appId,
      productId: txn.productId,
      transactionKey: txn.transactionKey,
      kind: txn.kind,
      autoRenew: false,
      priceKnown: txn.priceKnown,
    );
  }

  void refund(String transactionKey) {
    _require(transactionKey);
    // Keep the row so restore/idempotent replay still sees the key, but
    // mark it cancelled so it is not treated as a live grant.
    final txn = _transactions[transactionKey]!;
    _transactions[transactionKey] = StoreTransaction(
      store: txn.store,
      appId: txn.appId,
      productId: txn.productId,
      transactionKey: txn.transactionKey,
      kind: StoreProofKind.cancelled,
      autoRenew: false,
      priceKnown: txn.priceKnown,
    );
  }

  void markUnverified(String transactionKey) {
    final txn = _require(transactionKey);
    _transactions[transactionKey] = StoreTransaction(
      store: txn.store,
      appId: txn.appId,
      productId: txn.productId,
      transactionKey: txn.transactionKey,
      kind: StoreProofKind.unverified,
      autoRenew: txn.autoRenew,
      priceKnown: txn.priceKnown,
    );
  }

  StoreTransaction _require(String transactionKey) {
    requireId(transactionKey);
    final txn = _transactions[transactionKey];
    if (txn == null) {
      throw const StudioException(purchaseUnverified, 'transaction');
    }
    return txn;
  }
}

final class _SimulatedStorePort implements StoreBillingPort {
  _SimulatedStorePort(this.simulator);
  final FakeStoreSimulator simulator;

  @override
  String get storeId => simulator.storeId;
  @override
  String get appId => simulator.appId;
  @override
  bool get liveStoreConnected => false;
  @override
  bool get simulated => true;
  @override
  bool get paidApiCalled => false;
  @override
  bool get storeSdkConnected => false;

  @override
  Future<PurchaseResult> purchase(
    String productId, {
    bool requireLiveStore = false,
  }) async => PurchaseResult(
    transaction: simulator.purchase(
      productId,
      requireLiveStore: requireLiveStore,
    ),
    simulated: true,
  );

  @override
  Future<List<RestoredPurchase>> restorePurchases({
    bool requireLiveStore = false,
  }) async => [
    for (final txn in simulator.restore(requireLiveStore: requireLiveStore))
      RestoredPurchase(transaction: txn, simulated: true),
  ];

  @override
  Future<void> cancelRenewal(String transactionKey) async =>
      simulator.cancelRenewal(transactionKey);

  @override
  Future<void> refund(String transactionKey) async =>
      simulator.refund(transactionKey);

  @override
  Future<void> markUnverified(String transactionKey) async =>
      simulator.markUnverified(transactionKey);
}

/// App Store / StoreKit 2 adapter. Increment 4.80 binds it to
/// [FakeStoreSimulator] only. This is not a StoreKit SDK integration.
final class AppStoreKit2Port extends _SimulatedStorePort {
  AppStoreKit2Port([FakeStoreSimulator? simulator])
    : super(simulator ?? FakeStoreSimulator(storeId: 'app-store'));
}

/// Google Play Billing adapter. Increment 4.80 binds it to
/// [FakeStoreSimulator] only. This is not a Play Billing SDK integration.
final class GooglePlayBillingPort extends _SimulatedStorePort {
  GooglePlayBillingPort([FakeStoreSimulator? simulator])
    : super(simulator ?? FakeStoreSimulator(storeId: 'play-store'));
}

/// Microsoft Store adapter. Increment 4.80 binds it to
/// [FakeStoreSimulator] only. This is not a Microsoft Store SDK integration.
final class MicrosoftStoreBillingPort extends _SimulatedStorePort {
  MicrosoftStoreBillingPort([FakeStoreSimulator? simulator])
    : super(simulator ?? FakeStoreSimulator(storeId: 'microsoft-store'));
}

/// Web checkout adapter. Increment 4.80 binds it to [FakeStoreSimulator]
/// only. This is not a live web payment or Stripe/Paddle integration.
final class WebCheckoutPort extends _SimulatedStorePort {
  WebCheckoutPort([FakeStoreSimulator? simulator])
    : super(simulator ?? FakeStoreSimulator(storeId: 'web-checkout'));
}
