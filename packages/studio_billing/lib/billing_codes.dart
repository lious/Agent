/// Increment 4.80 subscription / quota / paywall codes.
/// These complement official I-053 codes (`UNTRUSTED_PROOF`,
/// `OFFLINE_FORGERY`, `CLOCK_ROLLBACK`, `ENTITLEMENT_REVOKED`,
/// `PRICE_UNKNOWN`, `WARNING_DOES_NOT_EXEMPT`) and do not claim a
/// V-022 store or payment sandbox pass.
library;

const quotaExceeded = 'QUOTA_EXCEEDED';
const entitlementRequired = 'ENTITLEMENT_REQUIRED';
const purchaseUnverified = 'PURCHASE_UNVERIFIED';
const entitlementCacheStale = 'ENTITLEMENT_CACHE_STALE';
const storeNotConnected = 'STORE_NOT_CONNECTED';
const subscriptionTransitionInvalid = 'SUBSCRIPTION_TRANSITION_INVALID';
const catalogProductUnknown = 'CATALOG_PRODUCT_UNKNOWN';
const localFreeFeatureUnlocked = 'LOCAL_FREE_FEATURE_UNLOCKED';
