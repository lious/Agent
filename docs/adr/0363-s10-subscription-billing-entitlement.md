# ADR 0363 — Subscription, entitlement, quota, and paywall code layer

## Status

Accepted for Increment 4.80 (t213u). Owner grant t170u / t189u / t190u /
t199u / t204u / t205u / t208u and the explicit t213u request to finish
every planning-document item whose code layer can be written now,
including subscription, authorize this increment. Official I-053 stays
`partial`. Official V-022 stays `blocked`. This increment does not
invent official V-017 file digests, does not claim commercial license
clearance, does not mark I-016–I-019 complete or partial, and does not
start typography, XD v1.8, schema v10, or I-004 attach.

## Context

Increment 2.58 officialized the first I-053 slice as
`EntitlementLedger` in `packages/studio_billing`: verify-and-deliver
at most once per store/app/transactionKey; pending, cancelled,
unverified, and client-signed proofs grant nothing; offline clients
cannot mint units; clock rollback is refused; renewal cancel is not
immediate expiry; a license warning does not waive cloud fees. Real
StoreKit / Play wiring, a receipt-verification service, and V-022
store/payment sandbox qualification were deliberately left unopened.

The 4.79 roadmap named Increment 4.80 as the subscription /
entitlement / billing / paywall / quota / restore **code layer**,
implemented with deterministic fakes and no live store or paid API
calls. Official 87-task counts and official XD counts stay unchanged.

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

## Decision

1. Leave `EntitlementLedger`, `EntitlementState`, and the frozen
   I-053 tests byte-stable. New types live beside them and reuse the
   ledger for delivery, ack, revoke, and honesty flags
   (`paidApiCalled`, `storeSdkConnected`, and `v022Claimed` stay
   false).
2. Add a local SKU catalog (Free, Pro Monthly, Pro Annual, Cloud
   Credits Pack). Catalog list prices are explicitly
   `catalogOnly` / `isLiveStorePrice: false`.
3. Add `SubscriptionEntitlementState` (`free`, `trialing`, `active`,
   `gracePeriod`, `billingRetry`, `expired`, `revoked`, `refunded`)
   with deterministic transitions. Renewal cancel is not immediate
   expiry. Local-free features stay available in every state,
   including after expiry, refund, revoke, or a stale cache.
4. Add a quota meter with preflight and idempotent debit/refund.
   Paid feature refusals use `QUOTA_EXCEEDED`,
   `ENTITLEMENT_REQUIRED`, `PURCHASE_UNVERIFIED`, and
   `ENTITLEMENT_CACHE_STALE`. A corrupted or expired offline cache
   never unlocks paid features and never mints units.
5. Add `StoreBillingPort` plus branded adapters
   (`AppStoreKit2Port`, `GooglePlayBillingPort`,
   `MicrosoftStoreBillingPort`, `WebCheckoutPort`) bound only to
   `FakeStoreSimulator`. `liveStoreConnected` is false. Requiring a
   live store raises `STORE_NOT_CONNECTED`.
   `LedgerReceiptVerifier` refuses client-self-signed proofs with
   `UNTRUSTED_PROOF` in production mode (and in the demo path).
6. Wire `EditorSubscriptionController` and
   `SubscriptionPaywallPanel` (web-safe, no `dart:io`) into
   FoundationApp and WebStudioApp with a visible
   "simulated / not connected to live store" badge.

## Consequences

- Subscription, restore, quota, and paywall flows can be exercised
  end-to-end in Linux and Web builds without a store account.
- I-053 remains partial. V-022 remains blocked. Unvalidated store
  accounts stay unvalidated. No receipt, sandbox, or paid-API pass
  is claimed.
