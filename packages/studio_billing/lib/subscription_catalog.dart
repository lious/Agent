import 'package:studio_contracts/studio_contracts.dart';

import 'billing_codes.dart';

/// Code-layer plan tiers. This is not a live store price list.
enum SubscriptionTier { free, proMonthly, proAnnual, cloudCreditsPack }

enum BillingPeriod { none, month, year, oneTime }

/// Features that remain available after a subscription expires, refunds,
/// or a stale offline cache. Paid/cloud features are not in this set.
const localFreeFeatureIds = {
  'localEdit',
  'localExport',
  'localCaptions',
};

const premiumFeatureIds = {
  'cloudCredits',
  'premiumExport',
  'collaborationSync',
  'priorityQueue',
};

/// A catalog SKU definition. [listPriceMinorUnits] and [currency] are
/// local catalog figures used by the demo paywall and tests. They are
/// not live App Store, Play, Microsoft Store, or web-checkout prices.
final class CatalogProduct {
  CatalogProduct({
    required this.productId,
    required this.tier,
    required this.displayName,
    required this.billingPeriod,
    required this.listPriceMinorUnits,
    required this.currency,
    required this.includedCloudCredits,
    required Set<String> features,
    this.catalogOnly = true,
  }) : features = Set.unmodifiable(features) {
    requireId(productId);
    if (!catalogOnly) {
      throw const StudioException('PRICE_UNKNOWN', 'liveStorePrice');
    }
    if (listPriceMinorUnits < 0) {
      throw const StudioException('PRICE_UNKNOWN', 'catalog');
    }
  }

  final String productId, displayName, currency;
  final SubscriptionTier tier;
  final BillingPeriod billingPeriod;
  final int listPriceMinorUnits;
  final int includedCloudCredits;
  final Set<String> features;
  final bool catalogOnly;

  bool get isSubscription =>
      billingPeriod == BillingPeriod.month || billingPeriod == BillingPeriod.year;

  bool get isLiveStorePrice => false;

  Map<String, Object?> toJson() => {
    'productId': productId,
    'tier': tier.name,
    'displayName': displayName,
    'billingPeriod': billingPeriod.name,
    'listPriceMinorUnits': listPriceMinorUnits,
    'currency': currency,
    'includedCloudCredits': includedCloudCredits,
    'features': features.toList()..sort(),
    'catalogOnly': catalogOnly,
    'isLiveStorePrice': isLiveStorePrice,
    'priceSource': 'local-code-layer-catalog',
  };
}

/// Official Increment 4.80 catalog. SKU identifiers are stable code-layer
/// ids, not store-console product ids.
final class SubscriptionCatalog {
  SubscriptionCatalog();

  static final free = CatalogProduct(
    productId: 'sku-free',
    tier: SubscriptionTier.free,
    displayName: 'Free',
    billingPeriod: BillingPeriod.none,
    listPriceMinorUnits: 0,
    currency: 'USD',
    includedCloudCredits: 0,
    features: localFreeFeatureIds,
  );

  static final proMonthly = CatalogProduct(
    productId: 'sku-pro-monthly',
    tier: SubscriptionTier.proMonthly,
    displayName: 'Pro Monthly',
    billingPeriod: BillingPeriod.month,
    listPriceMinorUnits: 1200,
    currency: 'USD',
    includedCloudCredits: 100,
    features: {...localFreeFeatureIds, ...premiumFeatureIds},
  );

  static final proAnnual = CatalogProduct(
    productId: 'sku-pro-annual',
    tier: SubscriptionTier.proAnnual,
    displayName: 'Pro Annual',
    billingPeriod: BillingPeriod.year,
    listPriceMinorUnits: 12000,
    currency: 'USD',
    includedCloudCredits: 1400,
    features: {...localFreeFeatureIds, ...premiumFeatureIds},
  );

  static final cloudCreditsPack = CatalogProduct(
    productId: 'sku-cloud-credits',
    tier: SubscriptionTier.cloudCreditsPack,
    displayName: 'Cloud Credits Pack',
    billingPeriod: BillingPeriod.oneTime,
    listPriceMinorUnits: 500,
    currency: 'USD',
    includedCloudCredits: 50,
    features: {'cloudCredits', ...localFreeFeatureIds},
  );

  static final List<CatalogProduct> products = List.unmodifiable([
    free,
    proMonthly,
    proAnnual,
    cloudCreditsPack,
  ]);

  CatalogProduct byId(String productId) {
    requireId(productId);
    return products.firstWhere(
      (p) => p.productId == productId,
      orElse: () => throw const StudioException(catalogProductUnknown, 'catalog'),
    );
  }

  bool isLocalFreeFeature(String featureId) =>
      localFreeFeatureIds.contains(featureId);
}
