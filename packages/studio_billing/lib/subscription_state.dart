import 'package:studio_contracts/studio_contracts.dart';

import 'billing_codes.dart';
import 'entitlement_ledger.dart';
import 'subscription_catalog.dart';

/// Subscription entitlement states for Increment 4.80.
/// This is distinct from the I-053 [EntitlementState] enum, which stays
/// unchanged (`active`, `grace`, `expired`, `revoked`, `unknown`).
enum SubscriptionEntitlementState {
  free,
  trialing,
  active,
  gracePeriod,
  billingRetry,
  expired,
  revoked,
  refunded,
}

enum SubscriptionEvent {
  startTrial,
  purchaseVerified,
  renewSuccess,
  paymentFailed,
  retryWindowElapsed,
  graceElapsed,
  periodElapsed,
  refund,
  revoke,
  restoreVerified,
}

/// Snapshot of a subscriber's current plan. Paid fields are advisory
/// offline and never mint new units by themselves.
final class SubscriptionSnapshot {
  const SubscriptionSnapshot({
    required this.state,
    required this.productId,
    required this.autoRenew,
    this.transactionKey,
    this.validUntil,
    this.graceUntil,
    this.retryUntil,
    this.renewalCancelled = false,
    this.cacheStale = false,
    this.warningCode,
  });

  final SubscriptionEntitlementState state;
  final String productId;
  final String? transactionKey;
  final int? validUntil, graceUntil, retryUntil;
  final bool autoRenew, renewalCancelled, cacheStale;
  final String? warningCode;

  CatalogProduct get product => SubscriptionCatalog().byId(productId);

  bool get grantsPremiumAccess =>
      !cacheStale &&
      (state == SubscriptionEntitlementState.active ||
          state == SubscriptionEntitlementState.trialing ||
          state == SubscriptionEntitlementState.gracePeriod ||
          state == SubscriptionEntitlementState.billingRetry);

  bool get localFreeFeaturesAvailable => true;

  EntitlementState get i053State => switch (state) {
    SubscriptionEntitlementState.active ||
    SubscriptionEntitlementState.trialing => EntitlementState.active,
    SubscriptionEntitlementState.gracePeriod ||
    SubscriptionEntitlementState.billingRetry => EntitlementState.grace,
    SubscriptionEntitlementState.expired => EntitlementState.expired,
    SubscriptionEntitlementState.revoked ||
    SubscriptionEntitlementState.refunded => EntitlementState.revoked,
    SubscriptionEntitlementState.free => EntitlementState.unknown,
  };

  SubscriptionSnapshot copyWith({
    SubscriptionEntitlementState? state,
    String? productId,
    String? transactionKey,
    int? validUntil,
    int? graceUntil,
    int? retryUntil,
    bool? autoRenew,
    bool? renewalCancelled,
    bool? cacheStale,
    String? warningCode,
    bool clearWarning = false,
    bool clearTransaction = false,
    bool clearValidUntil = false,
  }) => SubscriptionSnapshot(
    state: state ?? this.state,
    productId: productId ?? this.productId,
    transactionKey: clearTransaction
        ? null
        : (transactionKey ?? this.transactionKey),
    validUntil: clearValidUntil ? null : (validUntil ?? this.validUntil),
    graceUntil: graceUntil ?? this.graceUntil,
    retryUntil: retryUntil ?? this.retryUntil,
    autoRenew: autoRenew ?? this.autoRenew,
    renewalCancelled: renewalCancelled ?? this.renewalCancelled,
    cacheStale: cacheStale ?? this.cacheStale,
    warningCode: clearWarning ? null : (warningCode ?? this.warningCode),
  );

  Map<String, Object?> toJson() => {
    'state': state.name,
    'productId': productId,
    'transactionKey': transactionKey,
    'validUntil': validUntil,
    'graceUntil': graceUntil,
    'retryUntil': retryUntil,
    'autoRenew': autoRenew,
    'renewalCancelled': renewalCancelled,
    'cacheStale': cacheStale,
    'warningCode': warningCode,
  };
}

/// Deterministic subscription state machine. Renewal cancel is not
/// immediate expiry: [SubscriptionEvent.periodElapsed] with
/// `autoRenew: false` is what moves `active` to `expired`.
final class SubscriptionStateMachine {
  const SubscriptionStateMachine({
    this.trialSeconds = 14 * dailySeconds,
    this.retrySeconds = 3 * dailySeconds,
    this.graceSeconds = 7 * dailySeconds,
  });

  static const dailySeconds = 24 * 60 * 60;

  final int trialSeconds, retrySeconds, graceSeconds;

  int periodSecondsFor(CatalogProduct product) {
    switch (product.billingPeriod) {
      case BillingPeriod.month:
        return 30 * dailySeconds;
      case BillingPeriod.year:
        return 365 * dailySeconds;
      case BillingPeriod.none:
      case BillingPeriod.oneTime:
        return 0;
    }
  }

  SubscriptionSnapshot apply({
    required SubscriptionSnapshot current,
    required SubscriptionEvent event,
    required int now,
    CatalogProduct? product,
    String? transactionKey,
  }) {
    final nextProduct = product ?? current.product;
    switch (event) {
      case SubscriptionEvent.startTrial:
        _require(
          current.state == SubscriptionEntitlementState.free ||
              current.state == SubscriptionEntitlementState.expired,
        );
        return SubscriptionSnapshot(
          state: SubscriptionEntitlementState.trialing,
          productId: nextProduct.productId,
          transactionKey: transactionKey,
          validUntil: now + trialSeconds,
          autoRenew: false,
        );
      case SubscriptionEvent.purchaseVerified:
      case SubscriptionEvent.restoreVerified:
        _require(_canPurchase(current.state));
        if (!nextProduct.isSubscription) {
          return current.copyWith(
            productId: nextProduct.productId,
            transactionKey: transactionKey,
          );
        }
        return SubscriptionSnapshot(
          state: SubscriptionEntitlementState.active,
          productId: nextProduct.productId,
          transactionKey: transactionKey,
          validUntil: now + periodSecondsFor(nextProduct),
          autoRenew: true,
        );
      case SubscriptionEvent.renewSuccess:
        _require(
          current.state == SubscriptionEntitlementState.active ||
              current.state == SubscriptionEntitlementState.gracePeriod ||
              current.state == SubscriptionEntitlementState.billingRetry,
        );
        return SubscriptionSnapshot(
          state: SubscriptionEntitlementState.active,
          productId: nextProduct.productId,
          transactionKey: transactionKey ?? current.transactionKey,
          validUntil: now + periodSecondsFor(nextProduct),
          autoRenew: true,
        );
      case SubscriptionEvent.paymentFailed:
        _require(current.state == SubscriptionEntitlementState.active);
        return current.copyWith(
          state: SubscriptionEntitlementState.billingRetry,
          retryUntil: now + retrySeconds,
          autoRenew: current.autoRenew,
        );
      case SubscriptionEvent.retryWindowElapsed:
        _require(current.state == SubscriptionEntitlementState.billingRetry);
        return current.copyWith(
          state: SubscriptionEntitlementState.gracePeriod,
          graceUntil: now + graceSeconds,
        );
      case SubscriptionEvent.graceElapsed:
        _require(current.state == SubscriptionEntitlementState.gracePeriod);
        return SubscriptionSnapshot(
          state: SubscriptionEntitlementState.expired,
          productId: current.productId,
          transactionKey: current.transactionKey,
          autoRenew: false,
          renewalCancelled: current.renewalCancelled,
        );
      case SubscriptionEvent.periodElapsed:
        _require(
          current.state == SubscriptionEntitlementState.active ||
              current.state == SubscriptionEntitlementState.trialing,
        );
        if (current.state == SubscriptionEntitlementState.trialing ||
            !current.autoRenew ||
            current.renewalCancelled) {
          return SubscriptionSnapshot(
            state: SubscriptionEntitlementState.expired,
            productId: current.productId,
            transactionKey: current.transactionKey,
            autoRenew: false,
            renewalCancelled: current.renewalCancelled,
          );
        }
        return SubscriptionSnapshot(
          state: SubscriptionEntitlementState.active,
          productId: current.productId,
          transactionKey: current.transactionKey,
          validUntil: now + periodSecondsFor(nextProduct),
          autoRenew: true,
        );
      case SubscriptionEvent.refund:
        return SubscriptionSnapshot(
          state: SubscriptionEntitlementState.refunded,
          productId: current.productId,
          transactionKey: current.transactionKey,
          autoRenew: false,
        );
      case SubscriptionEvent.revoke:
        return SubscriptionSnapshot(
          state: SubscriptionEntitlementState.revoked,
          productId: current.productId,
          transactionKey: current.transactionKey,
          autoRenew: false,
        );
    }
  }

  bool _canPurchase(SubscriptionEntitlementState state) =>
      state == SubscriptionEntitlementState.free ||
      state == SubscriptionEntitlementState.trialing ||
      state == SubscriptionEntitlementState.expired ||
      state == SubscriptionEntitlementState.active ||
      state == SubscriptionEntitlementState.gracePeriod ||
      state == SubscriptionEntitlementState.billingRetry ||
      state == SubscriptionEntitlementState.refunded ||
      state == SubscriptionEntitlementState.revoked;

  void _require(bool ok) {
    if (!ok) {
      throw const StudioException(subscriptionTransitionInvalid, 'subscription');
    }
  }

  /// Tick implicit time-based transitions without inventing a grant.
  SubscriptionSnapshot tick(SubscriptionSnapshot current, int now) {
    switch (current.state) {
      case SubscriptionEntitlementState.trialing:
        if (current.validUntil != null && now >= current.validUntil!) {
          return apply(
            current: current,
            event: SubscriptionEvent.periodElapsed,
            now: now,
          );
        }
      case SubscriptionEntitlementState.active:
        if (current.validUntil != null && now >= current.validUntil!) {
          if (current.autoRenew && !current.renewalCancelled) {
            return apply(
              current: current,
              event: SubscriptionEvent.periodElapsed,
              now: now,
            );
          }
          return apply(
            current: current,
            event: SubscriptionEvent.periodElapsed,
            now: now,
          );
        }
      case SubscriptionEntitlementState.billingRetry:
        if (current.retryUntil != null && now >= current.retryUntil!) {
          return apply(
            current: current,
            event: SubscriptionEvent.retryWindowElapsed,
            now: now,
          );
        }
      case SubscriptionEntitlementState.gracePeriod:
        if (current.graceUntil != null && now >= current.graceUntil!) {
          return apply(
            current: current,
            event: SubscriptionEvent.graceElapsed,
            now: now,
          );
        }
      case SubscriptionEntitlementState.free:
      case SubscriptionEntitlementState.expired:
      case SubscriptionEntitlementState.revoked:
      case SubscriptionEntitlementState.refunded:
        break;
    }
    return current;
  }
}

SubscriptionSnapshot freeSnapshot() => const SubscriptionSnapshot(
  state: SubscriptionEntitlementState.free,
  productId: 'sku-free',
  autoRenew: false,
);
