import 'package:studio_contracts/studio_contracts.dart';

import 'billing_clock.dart';
import 'billing_codes.dart';
import 'subscription_catalog.dart';
import 'subscription_state.dart';

enum QuotaKind { cloudCredits, premiumFeatureDaily }

final class QuotaPreflight {
  const QuotaPreflight({
    required this.allowed,
    this.code,
    this.reason = '',
    this.remaining = 0,
    this.limit = 0,
  });

  final bool allowed;
  final String? code;
  final String reason;
  final int remaining, limit;
}

final class QuotaEntry {
  const QuotaEntry({
    required this.idempotencyKey,
    required this.featureId,
    required this.units,
    required this.windowId,
    required this.kind,
    this.refunded = false,
  });

  final String idempotencyKey, featureId, windowId;
  final int units;
  final QuotaKind kind;
  final bool refunded;
}

/// Tracks monthly cloud credits and daily premium-feature uses.
/// Debit and refund are idempotent per [QuotaEntry.idempotencyKey].
final class QuotaMeter {
  QuotaMeter({required this._clock, this.dailyPremiumLimit = 20});

  final BillingClock _clock;
  final int dailyPremiumLimit;
  var _includedCredits = 0;
  var _purchasedCredits = 0;
  var _includedCap = 0;
  var _purchasedCap = 0;
  var _includedWindowId = '';
  final _debits = <String, QuotaEntry>{};
  final _dailyUsed = <String, int>{};

  int get includedCredits => _includedCredits;
  int get purchasedCredits => _purchasedCredits;
  int get cloudCreditsRemaining => _includedCredits + _purchasedCredits;
  int get cloudCreditsLimit => _includedCap + _purchasedCap;

  String monthlyWindowId() =>
      'month-${_clock.now() ~/ monthlyWindowSeconds}';
  String dailyWindowId() => 'day-${_clock.now() ~/ dailyWindowSeconds}';

  void setIncludedCredits(
    int units, {
    required String windowId,
    bool force = false,
  }) {
    if (units < 0) {
      throw const StudioException(quotaExceeded, 'included');
    }
    if (force || _includedWindowId != windowId) {
      _includedCredits = units;
      _includedCap = units;
      _includedWindowId = windowId;
    }
  }

  void addPurchasedCredits(int units) {
    if (units < 0) {
      throw const StudioException(quotaExceeded, 'purchased');
    }
    _purchasedCredits += units;
    _purchasedCap += units;
  }

  void clearPurchasedCredits() {
    _purchasedCredits = 0;
    _purchasedCap = 0;
  }

  void clearIncludedCredits() {
    _includedCredits = 0;
    _includedCap = 0;
    _includedWindowId = monthlyWindowId();
  }

  QuotaPreflight preflight({
    required String featureId,
    required SubscriptionSnapshot snapshot,
    int units = 1,
  }) {
    if (units <= 0) {
      throw const StudioException(quotaExceeded, 'units');
    }
    if (localFreeFeatureIds.contains(featureId)) {
      return QuotaPreflight(
        allowed: true,
        code: localFreeFeatureUnlocked,
        reason: 'Local free features stay available when a subscription expires',
        remaining: -1,
        limit: -1,
      );
    }
    if (!premiumFeatureIds.contains(featureId) &&
        featureId != 'cloudCredits') {
      throw StudioException(catalogProductUnknown, featureId);
    }
    if (snapshot.cacheStale) {
      return const QuotaPreflight(
        allowed: false,
        code: entitlementCacheStale,
        reason:
            'Offline entitlement cache is stale or corrupted; paid features stay locked',
      );
    }
    final purchasedCreditsOnly =
        featureId == 'cloudCredits' && _purchasedCredits >= units;
    if (!snapshot.grantsPremiumAccess && !purchasedCreditsOnly) {
      return QuotaPreflight(
        allowed: false,
        code: entitlementRequired,
        reason: 'Premium feature $featureId requires an entitled subscription',
      );
    }
    if (featureId == 'cloudCredits') {
      final remaining = cloudCreditsRemaining;
      if (remaining < units) {
        return QuotaPreflight(
          allowed: false,
          code: quotaExceeded,
          reason: 'Cloud credit quota exceeded',
          remaining: remaining,
          limit: remaining + units,
        );
      }
      return QuotaPreflight(
        allowed: true,
        remaining: remaining,
        limit: remaining,
      );
    }
    final window = dailyWindowId();
    final used = _dailyUsed[window] ?? 0;
    if (used + units > dailyPremiumLimit) {
      return QuotaPreflight(
        allowed: false,
        code: quotaExceeded,
        reason: 'Daily premium-feature quota exceeded',
        remaining: dailyPremiumLimit - used,
        limit: dailyPremiumLimit,
      );
    }
    return QuotaPreflight(
      allowed: true,
      remaining: dailyPremiumLimit - used,
      limit: dailyPremiumLimit,
    );
  }

  QuotaEntry debit({
    required String idempotencyKey,
    required String featureId,
    required SubscriptionSnapshot snapshot,
    int units = 1,
  }) {
    requireId(idempotencyKey);
    requireId(featureId);
    final existing = _debits[idempotencyKey];
    if (existing != null) {
      return existing;
    }
    final check = preflight(
      featureId: featureId,
      snapshot: snapshot,
      units: units,
    );
    if (!check.allowed) {
      throw StudioException(check.code ?? quotaExceeded, featureId);
    }
    if (localFreeFeatureIds.contains(featureId)) {
      final entry = QuotaEntry(
        idempotencyKey: idempotencyKey,
        featureId: featureId,
        units: 0,
        windowId: 'local-free',
        kind: QuotaKind.premiumFeatureDaily,
      );
      _debits[idempotencyKey] = entry;
      return entry;
    }
    if (featureId == 'cloudCredits') {
      _consumeCredits(units);
      final entry = QuotaEntry(
        idempotencyKey: idempotencyKey,
        featureId: featureId,
        units: units,
        windowId: monthlyWindowId(),
        kind: QuotaKind.cloudCredits,
      );
      _debits[idempotencyKey] = entry;
      return entry;
    }
    final window = dailyWindowId();
    _dailyUsed[window] = (_dailyUsed[window] ?? 0) + units;
    final entry = QuotaEntry(
      idempotencyKey: idempotencyKey,
      featureId: featureId,
      units: units,
      windowId: window,
      kind: QuotaKind.premiumFeatureDaily,
    );
    _debits[idempotencyKey] = entry;
    return entry;
  }

  QuotaEntry refundDebit(String idempotencyKey) {
    requireId(idempotencyKey);
    final existing = _debits[idempotencyKey];
    if (existing == null) {
      throw const StudioException(quotaExceeded, 'refund');
    }
    if (existing.refunded) return existing;
    if (existing.kind == QuotaKind.cloudCredits) {
      _purchasedCredits += existing.units;
    } else if (existing.kind == QuotaKind.premiumFeatureDaily &&
        existing.units > 0) {
      final used = _dailyUsed[existing.windowId] ?? 0;
      _dailyUsed[existing.windowId] = (used - existing.units).clamp(0, used);
    }
    final refunded = QuotaEntry(
      idempotencyKey: existing.idempotencyKey,
      featureId: existing.featureId,
      units: existing.units,
      windowId: existing.windowId,
      kind: existing.kind,
      refunded: true,
    );
    _debits[idempotencyKey] = refunded;
    return refunded;
  }

  void _consumeCredits(int units) {
    var left = units;
    final fromIncluded = left <= _includedCredits ? left : _includedCredits;
    _includedCredits -= fromIncluded;
    left -= fromIncluded;
    if (left > 0) {
      _purchasedCredits -= left;
    }
  }
}
