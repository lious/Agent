# S10 subscription, entitlement, quota, and paywall binding (Increment 4.80)

This supplement binds official I-053 receipt uniqueness and the
Increment 4.80 subscription code layer. It does not change official
I-053 or V-022 status, does not bump SQLite `user_version` past 9,
and does not connect a live store.

## Catalog

Local SKUs, not live store-console products or live prices:

- `sku-free` — Free, local-only features.
- `sku-pro-monthly` — Pro Monthly catalog price 12.00 USD, 100
  included cloud credits / 30-day code-layer period.
- `sku-pro-annual` — Pro Annual catalog price 120.00 USD, 1400
  included cloud credits / 365-day code-layer period.
- `sku-cloud-credits` — one-time Cloud Credits Pack, 50 credits.
  Usable without an active subscription.

Local-free features (`localEdit`, `localExport`, `localCaptions`)
remain available when a subscription expires, is refunded, or is
revoked, and when an offline cache is stale.

## Entitlement states

`free` → `trialing` → `active`. Payment failure moves `active` to
`billingRetry`, then `gracePeriod`, then `expired`. Refund and
revoke take effect immediately and zero remaining paid quota.
Cancelled auto-renew leaves `active` until `validUntil`. A new
verified transaction key may re-subscribe; a revoked key cannot
grant again (`ENTITLEMENT_REVOKED`).

`SubscriptionEntitlementState` is distinct from the frozen I-053
`EntitlementState` enum (`active`, `grace`, `expired`, `revoked`,
`unknown`).

## Quota

Preflight then debit. The same debit idempotency key is a no-op
replay. `refundDebit` restores units once. Monthly included credits
refill only on a new entitled period. Purchased credit-pack units
persist until consumed, refunded, or revoked.

## Store ports and receipts

`StoreBillingPort` is implemented in this increment only by
deterministic simulators branded as App Store Kit 2, Google Play
Billing, Microsoft Store, and Web checkout. None set
`liveStoreConnected` or `storeSdkConnected`.
`LedgerReceiptVerifier` routes verified proofs through
`EntitlementLedger.verifyAndDeliver` and refuses
`StoreProofKind.clientSigned` with `UNTRUSTED_PROOF`.

## Offline cache

The cache is advisory, is not packed into a project, and is not a
client-signed grant. Integrity failure or TTL expiry yields
`ENTITLEMENT_CACHE_STALE`, locks paid features, and leaves
local-free features available.

## UI

`SubscriptionPaywallPanel` shows current tier and state, a quota
bar, catalog plan comparison, purchase / trial / restore / manage
actions, revocation, and the badge
`simulated / not connected to live store`.
