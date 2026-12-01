/// Studio billing and subscription code layer.
/// Official I-053 EntitlementLedger remains the receipt-uniqueness
/// source of truth. Increment 4.80 adds a web-safe catalog, state
/// machine, quota meter, store ports, and deterministic fakes. This
/// library does not import dart:io, does not call a paid API, does not
/// connect StoreKit or Play, and does not claim V-022.
library;

export 'billing_clock.dart';
export 'billing_codes.dart';
export 'entitlement_ledger.dart';
export 'offline_entitlement_cache.dart';
export 'quota_meter.dart';
export 'receipt_verifier.dart';
export 'store_billing_ports.dart';
export 'subscription_catalog.dart';
export 'subscription_service.dart';
export 'subscription_state.dart';
