import 'package:studio_billing/studio_billing.dart';
import 'package:studio_contracts/studio_contracts.dart';

/// Credit debit/refund used by the outbox. Debits are idempotent per
/// [idempotencyKey] and never invent paid-API spend.
abstract interface class CloudCreditPort {
  int get remainingCredits;
  int debit({required String idempotencyKey, required int credits});
  int refund({required String idempotencyKey});
}

/// In-memory credit purse for unit tests.
final class MemoryCloudCreditPort implements CloudCreditPort {
  MemoryCloudCreditPort({this.remainingCredits = 0});

  @override
  int remainingCredits;
  final _debits = <String, int>{};
  final _refunded = <String>{};

  @override
  int debit({required String idempotencyKey, required int credits}) {
    requireId(idempotencyKey);
    final existing = _debits[idempotencyKey];
    if (existing != null) return existing;
    if (credits <= 0) return 0;
    if (remainingCredits < credits) {
      throw const StudioException(quotaExceeded, 'cloudCredits');
    }
    remainingCredits -= credits;
    _debits[idempotencyKey] = credits;
    return credits;
  }

  @override
  int refund({required String idempotencyKey}) {
    requireId(idempotencyKey);
    if (_refunded.contains(idempotencyKey)) {
      return _debits[idempotencyKey] ?? 0;
    }
    final units = _debits[idempotencyKey];
    if (units == null) return 0;
    remainingCredits += units;
    _refunded.add(idempotencyKey);
    return units;
  }
}

/// Adapter over the official Increment 4.80 [QuotaMeter].
final class BillingQuotaCloudCreditPort implements CloudCreditPort {
  BillingQuotaCloudCreditPort(this.service);

  final SubscriptionService service;

  @override
  int get remainingCredits => service.quota.cloudCreditsRemaining;

  @override
  int debit({required String idempotencyKey, required int credits}) {
    final entry = service.debit(
      idempotencyKey: idempotencyKey,
      featureId: 'cloudCredits',
      units: credits,
    );
    return entry.units;
  }

  @override
  int refund({required String idempotencyKey}) {
    final entry = service.refundDebit(idempotencyKey);
    return entry.units;
  }
}
