import 'package:studio_contracts/studio_contracts.dart';

import 'billing_clock.dart';
import 'billing_codes.dart';
import 'subscription_state.dart';

/// Advisory offline cache of a previously verified entitlement. This is
/// not a grant: a corrupted or expired envelope never unlocks paid
/// features, and local-free features stay available either way.
final class OfflineEntitlementEnvelope {
  OfflineEntitlementEnvelope({
    required this.productId,
    required this.state,
    required this.cachedAt,
    required this.ttlUntil,
    required this.checksum,
    this.transactionKey,
    this.validUntil,
    this.autoRenew = false,
  });

  final String productId, checksum;
  final String? transactionKey;
  final SubscriptionEntitlementState state;
  final int cachedAt, ttlUntil;
  final int? validUntil;
  final bool autoRenew;

  static String checksumFor({
    required String productId,
    required SubscriptionEntitlementState state,
    required int cachedAt,
    required int ttlUntil,
    String? transactionKey,
    int? validUntil,
    required bool autoRenew,
  }) =>
      [
        productId,
        state.name,
        '$cachedAt',
        '$ttlUntil',
        transactionKey ?? '',
        '${validUntil ?? ''}',
        autoRenew ? '1' : '0',
      ].join('|');

  bool integrityHolds() =>
      checksum ==
      checksumFor(
        productId: productId,
        state: state,
        cachedAt: cachedAt,
        ttlUntil: ttlUntil,
        transactionKey: transactionKey,
        validUntil: validUntil,
        autoRenew: autoRenew,
      );

  Map<String, Object?> toJson() => {
    'productId': productId,
    'state': state.name,
    'cachedAt': cachedAt,
    'ttlUntil': ttlUntil,
    'transactionKey': transactionKey,
    'validUntil': validUntil,
    'autoRenew': autoRenew,
    'checksum': checksum,
  };

  factory OfflineEntitlementEnvelope.fromJson(Map<String, dynamic> json) {
    final productId = json['productId'];
    final stateName = json['state'];
    final cachedAt = json['cachedAt'];
    final ttlUntil = json['ttlUntil'];
    final checksum = json['checksum'];
    if (productId is! String ||
        stateName is! String ||
        cachedAt is! int ||
        ttlUntil is! int ||
        checksum is! String) {
      throw const StudioException(entitlementCacheStale, 'envelope');
    }
    requireId(productId);
    return OfflineEntitlementEnvelope(
      productId: productId,
      state: SubscriptionEntitlementState.values.byName(stateName),
      cachedAt: cachedAt,
      ttlUntil: ttlUntil,
      checksum: checksum,
      transactionKey: json['transactionKey'] as String?,
      validUntil: json['validUntil'] as int?,
      autoRenew: json['autoRenew'] as bool? ?? false,
    );
  }
}

final class OfflineEntitlementCache {
  OfflineEntitlementCache({
    required this._clock,
    this.ttlSeconds = defaultCacheTtlSeconds,
  });

  final BillingClock _clock;
  final int ttlSeconds;
  OfflineEntitlementEnvelope? _envelope;

  OfflineEntitlementEnvelope? get envelope => _envelope;

  void store(SubscriptionSnapshot snapshot) {
    final now = _clock.now();
    final checksum = OfflineEntitlementEnvelope.checksumFor(
      productId: snapshot.productId,
      state: snapshot.state,
      cachedAt: now,
      ttlUntil: now + ttlSeconds,
      transactionKey: snapshot.transactionKey,
      validUntil: snapshot.validUntil,
      autoRenew: snapshot.autoRenew,
    );
    _envelope = OfflineEntitlementEnvelope(
      productId: snapshot.productId,
      state: snapshot.state,
      cachedAt: now,
      ttlUntil: now + ttlSeconds,
      checksum: checksum,
      transactionKey: snapshot.transactionKey,
      validUntil: snapshot.validUntil,
      autoRenew: snapshot.autoRenew,
    );
  }

  void replace(OfflineEntitlementEnvelope envelope) {
    _envelope = envelope;
  }

  void clear() {
    _envelope = null;
  }

  /// Returns a snapshot suitable for gate checks. Paid access is never
  /// granted from a stale or corrupted cache.
  ({SubscriptionSnapshot snapshot, String? warning}) read() {
    final envelope = _envelope;
    if (envelope == null) {
      return (snapshot: freeSnapshot(), warning: null);
    }
    if (!envelope.integrityHolds() || _clock.now() > envelope.ttlUntil) {
      return (
        snapshot: freeSnapshot().copyWith(
          productId: envelope.integrityHolds() ? envelope.productId : 'sku-free',
          cacheStale: true,
          warningCode: entitlementCacheStale,
        ),
        warning: entitlementCacheStale,
      );
    }
    return (
      snapshot: SubscriptionSnapshot(
        state: envelope.state,
        productId: envelope.productId,
        transactionKey: envelope.transactionKey,
        validUntil: envelope.validUntil,
        autoRenew: envelope.autoRenew,
      ),
      warning: _clock.now() > envelope.ttlUntil - ttlSeconds ~/ 7
          ? entitlementCacheStale
          : null,
    );
  }
}
