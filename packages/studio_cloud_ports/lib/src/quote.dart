import 'package:studio_billing/studio_billing.dart';
import 'package:studio_contracts/studio_contracts.dart';

import 'capabilities.dart';
import 'codes.dart';

/// A pre-execution cost quote. [estimatedMicroUsd] is a catalog /
/// simulator figure, not a live vendor invoice. Dispatch still requires
/// an explicit confirmation token bound to [fingerprint].
final class CloudJobQuote {
  CloudJobQuote({
    required this.quoteId,
    required this.capabilityId,
    required this.mode,
    required this.estimatedMicroUsd,
    required this.creditCost,
    required this.currency,
    required this.quotedAt,
    required this.ttlUntil,
    required this.fingerprint,
    required this.requiresConfirmation,
    required this.localPackMissing,
    this.officialVersion = 'catalog-v1',
  }) {
    requireId(quoteId);
    requireId(capabilityId);
  }

  final String quoteId, capabilityId, mode, currency, fingerprint, officialVersion;
  final int estimatedMicroUsd, creditCost, quotedAt, ttlUntil;
  final bool requiresConfirmation, localPackMissing;

  bool isExpired(int now) => now >= ttlUntil;

  Map<String, Object?> toJson() => {
    'quoteId': quoteId,
    'capabilityId': capabilityId,
    'mode': mode,
    'estimatedMicroUsd': estimatedMicroUsd,
    'creditCost': creditCost,
    'currency': currency,
    'quotedAt': quotedAt,
    'ttlUntil': ttlUntil,
    'fingerprint': fingerprint,
    'requiresConfirmation': requiresConfirmation,
    'localPackMissing': localPackMissing,
    'officialVersion': officialVersion,
    'priceSource': 'local-code-layer-catalog',
  };
}

final class CloudQuoteConfirmation {
  CloudQuoteConfirmation({
    required this.token,
    required this.quoteId,
    required this.fingerprint,
    required this.confirmedAt,
  }) {
    requireId(quoteId);
  }

  final String token, quoteId, fingerprint;
  final int confirmedAt;
}

/// Issues deterministic catalog quotes. This port never calls a paid
/// API and never silently promotes a missing local pack to a cloud job.
final class CloudCapabilityQuotePort {
  CloudCapabilityQuotePort({
    required this.clock,
    CloudCapabilityCatalog? catalog,
    this.quoteTtlSeconds = 15 * 60,
  }) : catalog = catalog ?? const CloudCapabilityCatalog();

  final BillingClock clock;
  final CloudCapabilityCatalog catalog;
  final int quoteTtlSeconds;
  final _quotes = <String, CloudJobQuote>{};
  var _serial = 0;
  var liveNetworkCalls = 0;
  var paidApiSpendUsd = 0;
  bool get liveProviderConnected => false;
  bool get paidApiCalled => false;

  CloudJobQuote quote({
    required String capabilityId,
    required String mode,
    bool localPackMissing = false,
  }) {
    final capability = catalog.byId(capabilityId);
    if (!capability.supports(mode)) {
      throw const StudioException(cloudUnsupportedMode, 'quote');
    }
    final now = clock.now();
    final quoteId = 'quote-${++_serial}';
    final fingerprint = _fingerprint(
      capabilityId: capabilityId,
      mode: mode,
      estimatedMicroUsd: capability.listMicroUsd,
      creditCost: capability.listCreditCost,
      officialVersion: capability.officialVersion,
    );
    final issued = CloudJobQuote(
      quoteId: quoteId,
      capabilityId: capabilityId,
      mode: mode,
      estimatedMicroUsd: capability.listMicroUsd,
      creditCost: capability.listCreditCost,
      currency: 'USD',
      quotedAt: now,
      ttlUntil: now + quoteTtlSeconds,
      fingerprint: fingerprint,
      requiresConfirmation: true,
      localPackMissing: localPackMissing,
      officialVersion: capability.officialVersion,
    );
    _quotes[quoteId] = issued;
    liveNetworkCalls = 0;
    paidApiSpendUsd = 0;
    return issued;
  }

  CloudJobQuote requireQuote(String quoteId, {required int now}) {
    requireId(quoteId);
    final quote = _quotes[quoteId];
    if (quote == null) {
      throw const StudioException(cloudQuoteUnknown, 'quote');
    }
    if (quote.isExpired(now)) {
      throw const StudioException(cloudQuoteExpired, 'quote');
    }
    return quote;
  }

  CloudJobQuote? peek(String quoteId) => _quotes[quoteId];

  static String _fingerprint({
    required String capabilityId,
    required String mode,
    required int estimatedMicroUsd,
    required int creditCost,
    required String officialVersion,
  }) =>
      [
        capabilityId,
        mode,
        '$estimatedMicroUsd',
        '$creditCost',
        officialVersion,
      ].join('|');
}
