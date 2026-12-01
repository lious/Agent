# Increment 4.80 reviews

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

## 1. Contract / domain

The official I-053 `EntitlementLedger` and frozen ledger tests were
not modified. New catalog, `SubscriptionEntitlementState`, quota,
store ports, and `LedgerReceiptVerifier` reuse
`verifyAndDeliver` / `acknowledge` / `revoke` / `UNTRUSTED_PROOF` /
`ENTITLEMENT_REVOKED`. Catalog prices are marked
`catalogOnly` and `isLiveStorePrice: false`. The four branded ports
are simulators (`liveStoreConnected` and `storeSdkConnected` are
false). Local-free features stay available after expiry, refund,
revoke, and a stale cache. Paid features never unlock from a
corrupted or expired cache.

## 2. Edge-cases / idempotency / offline-grace / revocation

Duplicate store+app+transactionKey delivery and restore replay do
not grant twice. Quota debit is idempotent per key and
`refundDebit` restores once. Renewal cancel is not immediate
expiry. Billing-retry and grace remain entitled until their
windows elapse, then expire. A refunded key cannot be delivered
again; a new key can re-subscribe. Clock rollback is
`CLOCK_ROLLBACK`. Client-signed and unverified proofs are
`UNTRUSTED_PROOF` / `PURCHASE_UNVERIFIED`. Requiring a live store
is `STORE_NOT_CONNECTED`. Credit packs work without a subscription
and are not refilled by restore.

## 3. Redlines / static-analysis

`dart analyze packages/studio_billing` reported 0 issues.
`flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`
reported 0 issues. `dart test packages/studio_billing` passed 18/18
(3 frozen I-053 + 15 new). `flutter test` of
`subscription_paywall_panel_test.dart` passed 3/3. The new Python
guardrail covers counts, remainingAcceptance, LICENSE.core,
user_version=9, frozen prior guardrails vs base
`e9b409ad11bf38de87a030001c3973ac95aa99c4`, I-053 staying partial,
V-022 staying blocked, and no `dart:io` in billing or the paywall
library. Official 87-task counts stay 0/62/12/13. Official XD
counts stay 0/8/1/1. Typography, schema v10, and I-004 attach were
not started. Weight files and build outputs were not committed. No
paid API or live store call was made.
