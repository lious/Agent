# S10 cloud API adapters and cost guards (Increment 4.81)

This supplement binds V-019 capability/quote and V-021 outbox /
idempotency / cost-spike rules to a code layer. Official V-019 and
V-021 stay `blocked`. SQLite `user_version` stays 9. Official
`requestCloudAsr` remains `TOOL_NOT_ALLOWED` in the ASR job.

## Capabilities

Catalog-only descriptors (`liveProviderConnected: false`,
`paidApiCalled: false`):

- `cloud-video-gen` — `text-to-video`, `image-to-video`
- `cloud-image-gen` — `text-to-image`, `image-edit`
- `cloud-audio-tts` — `tts`
- `cloud-audio-asr` — `asr`
- `cloud-vl-parse` — `vl-parse`

Unsupported modes are `CLOUD_UNSUPPORTED_MODE` at quote time.

## Quotes and confirmation

A `CloudJobQuote` has estimated micro-USD, credit cost, currency USD
(catalog figure), TTL, and a fingerprint. Every paid submit requires
a confirmation token issued by `confirm(quoteId)` for that exact
fingerprint. If `localPackMissing` is true and the token is missing
or mismatched, submit raises
`LOCAL_PACK_MISSING_NO_CLOUD_PROMOTION` and debits nothing.

## Outbox and idempotency

Jobs carry `idempotencyKey`, `quoteId`, `maxBudgetMicroUsd`,
`attemptCount`, and `state`: `queued`, `dispatched`, `completed`,
`failed`, `cancelled`, `blockedBudget`. Re-submitting the same key
returns the existing job and does not debit again. Dispatch of a
terminal job is a no-op. Transient 429/503 retries increment
`attemptCount` without a second debit. Failure or cancel refunds
credits through `studio_billing`.

## Cost guards

- Per-job / hourly / daily caps: `CLOUD_BUDGET_CAP_EXCEEDED`
- Requote drift above 6/5 of the original estimate, or above the
  job or per-job cap: `CLOUD_COST_SPIKE_BLOCKED` (refund if already
  reserved)
- Quote TTL elapsed: `CLOUD_QUOTE_EXPIRED`
- `requireLiveProvider: true`: `CLOUD_LIVE_PROVIDER_DISABLED`

`liveNetworkCalls` and `paidApiSpendUsd` stay 0.

## UI

`CloudJobsQuotaPanel` shows the simulator badge, quote preview,
explicit confirm control, outbox state, credit remaining, and a
circuit-breaker indicator for budget and spike refusals.
