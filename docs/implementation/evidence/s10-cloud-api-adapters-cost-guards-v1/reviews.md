# Increment 4.81 reviews

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

## 1. Contract / domain

A dedicated `packages/studio_cloud_ports` package was added so that
I-051 `GatewayPorts`, I-052 `AsyncJobService`, and the official ASR
`requestCloudAsr = TOOL_NOT_ALLOWED` path were not rewritten.
Capability descriptors and quotes are catalog/simulator objects with
`liveProviderConnected` and `paidApiCalled` false. A missing local
pack cannot silently become a paid job:
`LOCAL_PACK_MISSING_NO_CLOUD_PROMOTION`. Credits move through
`studio_billing` (`BillingQuotaCloudCreditPort`) and refund on
failure, cancel, or a blocked spike. Official V-019 and V-021 stay
`blocked`.

## 2. Edge-cases / idempotency / cost-guards

The same `idempotencyKey` does not double-debit or double-dispatch.
Transient 429 retries complete on the second attempt without a
second debit. Failure and cancel refund reserved credits. Per-job,
hourly, and daily caps raise `CLOUD_BUDGET_CAP_EXCEEDED`. Requote
drift raises `CLOUD_COST_SPIKE_BLOCKED` and refunds if a debit had
already landed. Expired quotes are `CLOUD_QUOTE_EXPIRED`. A live
provider requirement is `CLOUD_LIVE_PROVIDER_DISABLED`.
`liveNetworkCalls` and `paidApiSpendUsd` stay 0.

## 3. Redlines / static-analysis

`dart analyze packages/studio_cloud_ports` reported 0 issues.
`flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo packages/studio_billing`
reported 0 issues. `dart test packages/studio_cloud_ports` passed
10/10. Combined with existing `studio_billing` tests, 28/28 Dart
tests passed. `flutter test` of `cloud_jobs_quota_panel_test.dart`
passed 3/3. The new Python guardrail covers counts,
remainingAcceptance, LICENSE.core, user_version=9, frozen ASR
`requestCloudAsr` sources, I-053 files, and prior guardrails vs
base `2b07211c5404d94e1e18a7f8e4604669fb839e8f`. Official 87-task
counts stay 0/62/12/13. Official XD counts stay 0/8/1/1. V-019 and
V-021 stay blocked. Typography, schema v10, and I-004 attach were
not started. Weight files and build outputs were not committed. No
paid API or live provider call was made.
