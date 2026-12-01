# ADR 0364 — Cloud API adapters, quotes, outbox, and cost guards

## Status

Accepted for Increment 4.81 (t213u). Owner grant t170u / t189u / t190u /
t199u / t204u / t205u / t208u and the explicit t213u request to finish
every planning-document item whose code layer can be written now
authorize this increment. Official V-019 and V-021 stay `blocked`.
This increment does not invent official V-017 file digests, does not
claim commercial license clearance, does not mark I-016–I-019 complete
or partial, and does not start typography, XD v1.8, schema v10, or
I-004 attach.

## Context

V-019 (real provider modes and quality quotes) and V-021 (optional
serverless persistent tasks and cost spikes) remain blocked on live
vendors, paid calls, and human review. Official I-051 `GatewayPorts`
and I-052 `AsyncJobService` already exist as DEV-PURE slices and
explicitly do not claim V-021. Official ASR still refuses
`requestCloudAsr` with `TOOL_NOT_ALLOWED`. A missing local model pack
must never be auto-promoted to a paid cloud job.

The 4.79/4.80 roadmap named Increment 4.81 as the cloud capability /
quote / outbox / cost-guard **code layer**, implemented with
deterministic fakes and no live HTTP.

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

## Decision

1. Add a new web-safe package `packages/studio_cloud_ports` (zero
   `dart:io`) rather than rewriting I-051/I-052 or the ASR job.
2. `CloudCapabilityQuotePort` publishes catalog descriptors for cloud
   video, image, audio TTS/ASR, and VL parse. Honesty flags
   `liveProviderConnected` and `paidApiCalled` stay false. Quotes
   carry estimated micro-USD, credit cost, TTL, and a fingerprint.
   Paid dispatch always requires an explicit confirmation token bound
   to that fingerprint. A missing local pack without that token is
   `LOCAL_PACK_MISSING_NO_CLOUD_PROMOTION`.
3. `CloudJobOutboxCoordinator` holds a persistent-shape in-memory
   outbox (`pendingApproval` is represented as “not yet submitted”;
   queued jobs use `queued`, `dispatched`, `completed`, `failed`,
   `cancelled`, `blockedBudget`). The same `idempotencyKey` never
   double-debits or double-dispatches. Per-job, hourly, and daily
   caps raise `CLOUD_BUDGET_CAP_EXCEEDED`. Quote drift raises
   `CLOUD_COST_SPIKE_BLOCKED` and refunds reserved credits. Expired
   quotes are `CLOUD_QUOTE_EXPIRED`. A live-provider requirement is
   `CLOUD_LIVE_PROVIDER_DISABLED`.
4. `FakeCloudProviderAdapter` simulates success, failure, cancel, and
   transient 429/503 retry with `liveNetworkCalls = 0` and
   `paidApiSpendUsd = 0`. Credits debit/refund through
   `studio_billing` via `BillingQuotaCloudCreditPort`.
5. Wire `EditorCloudGatewayController` and `CloudJobsQuotaPanel`
   (badge: “simulated / live cloud provider disabled”) into
   FoundationApp and WebStudioApp, sharing the 4.80 billing service
   when present.
6. Official V-019 and V-021 remain `blocked`. I-052 `v021Claimed`
   stays false. `requestCloudAsr` stays `TOOL_NOT_ALLOWED`.

## Consequences

- Quotes, confirmation, outbox, budget caps, and refunds can be
  exercised in Linux and Web builds without a vendor account.
- No live provider, paid API, or V-019/V-021 pass is claimed.
