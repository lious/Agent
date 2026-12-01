# Code-implementable roadmap after Increment 4.79

Owner request t213u: finish every planning-document item whose
**code layer** can be written now (including subscription), and leave
real-device, human-listening, store-sandbox, and paid-API acceptance
for later. Official 87-task counts stay
`0 complete / 62 partial / 12 planned / 13 blocked`. Official XD
counts stay `0 / 8 / 1 / 1`. Frozen `remainingAcceptance` strings are
never rewritten. Missing packs stay `MODEL_NOT_INSTALLED`. A missing
local model is never auto-promoted to a paid cloud job.

This is the ordered plan for Increments 4.80+. Each increment is
cloud-implementable: domain models, ports, adapters, UI panels or
controllers, deterministic fakes, unit tests, and static checks.
None of them may call a real paid API, spend money, or claim a
real-device / store / paid-API pass.

## Increment 4.80 — Subscription, entitlement, billing, paywall, quota, restore

Extend `packages/studio_billing` beyond the I-053 `EntitlementLedger`
first slice (verify-and-deliver at most once per
store/app/transactionKey). Add:

- Product catalog (free / pro / team SKUs, feature flags, region
  availability) as data, not a live store connection.
- Entitlement snapshots, grace / expired / refunded / revoked
  states, and an offline cache that cannot mint new quota from a
  client-only proof (`OFFLINE_FORGERY` remains refused).
- Quota ledger: export minutes, cloud tokens, pack slots; exhaustion
  is explicit and does not bypass cloud-cost warnings.
- Ports for StoreKit / Play Billing / Microsoft Store receipt
  verification and restore-purchase, bound to deterministic fakes.
- Editor/Web paywall and account panels: current plan, restore,
  quota meters, feature-gated actions.

I-053 stays `partial`. V-022 stays `blocked`. No real receipt, no
sandbox pass, no `paidApiCalled` / `storeSdkConnected` claim.

## Increment 4.81 — Cloud API client adapters and cost / quota guards

Code layer for V-019 (provider modes, capability mapping, quotes)
and V-021 (serverless persistent tasks, idempotent submission,
callback ledger, cost-spike guards):

- Provider client ports with capability matrices and quote objects.
- Outbox / lease / idempotency-key adapters and an object-storage
  port, all with in-memory fakes.
- Cost accounting that refuses an unapproved spike
  (`APPROVAL_REQUIRED`) and never treats a missing local pack as a
  paid cloud job.

V-019 and V-021 stay `blocked`. Zero real provider HTTP.

## Increment 4.82 — Store-release compliance, crash-reporting, entitlement hooks

Extend `packages/studio_release_probe` (and billing hooks from 4.80)
with privacy-manifest / tracking-declaration consistency checks,
a crash-reporter port (no real vendor account), and region policy
fixtures. V-022 stays `blocked`; unvalidated store accounts stay
unvalidated.

## Increment 4.83 — V-024 / I-060 limiter and loudness DSP code layer

Deterministic limiter / true-peak / loudness node, golden fixtures,
and an editor meter/wiring pass. Human-listening and official
DSP acceptance stay later. V-024 and I-060 stay `planned`.

## Increment 4.84 — I-055 i18n / RTL / accessibility wiring

The LocaleBundle / AccessibilityActionMap already exists. Remaining
code: additional copy, editor-wide semantics labels, keyboard-only
split/trim/save/export affordances, 200% font-size layout guards
in more panels. Official a11y audit stays later. I-055 stays
`planned`.

## Increment 4.85 — I-059 HDR / advanced color capability wiring

Capability-gated HDR preview/export UI on top of
`packages/studio_color_effects`. No HDR display ⇒ numerical-only
path, never a claimed viewing pass. Tonemap changes require
confirmation. I-059 stays `planned`.

## Increment 4.86 — I-061 glTF / 3D preview panel wiring

Editor/Web preview panel over `Preview3DPort`: external URIs stay
`EXTERNAL_URL_FORBIDDEN`, unsupported extensions are not dropped,
archives do not fetch links. I-061 stays `planned`.

## Increment 4.87 — Hardware codec port UI wiring

Surface Increment 4.78 `HwCodecPort` in export/settings: explicit
`hardware` vs `cpuFallback`, `HW_CODEC_GPL_FORBIDDEN`, and
checkpoint-not-fake-complete messaging. I-016–I-019 stay `planned`.
No real VideoToolbox / MediaCodec / D3D11 / VAAPI claim.

## Increment 4.88 — I-005 leftover NLE algebra that already has a pattern

Only operations that extend existing official `EditOperation` /
`applyEdit` invert patterns (remaining keyframe rows, retime,
transitions, mute/solo, syncLock field-level invert, and related
UI) where the algebra is already sketched and does not require
inventing a new `TrimPlanner` or `PlanGraph`. I-005 stays
`partial`. Do not start typography or I-004 attach.

## Increment 4.89 — I-035 QA loop and I-045 erase-session editor wiring

Hook existing `QaService` / `RepairPlanner` / `VideoEraseSession`
into inspectable editor panels (no auto-pass of low confidence,
no locked-caption rewrite, no auto-accept of ungated V-012
erase). I-035 stays `planned`. I-045 stays `partial`. V-012
stays `blocked`.

## Not in the 4.80+ code track (verification / policy later)

- I-016–I-019 real-device GPU encode/decode qualification.
- V-008–V-018 human MOS / IoU / listening / privacy-revocation
  acceptance (models and probes may already exist).
- V-017 gated-weight install with a user HF token, then listening.
- V-025 official VL pack and the paid-parse-once clause.
- V-019 / V-021 real paid provider calls and cost spikes.
- V-022 real store / payment sandbox receipts.
- XD-010 physical multi-device acceptance (XD-008 stays `planned`
  until an authorized ledger change; this increment only landed
  the code layer).
- Typography, XD v1.8, Schema v10, and I-004 attach (explicitly
  not started).
- Docker / KVM / Android emulator three-way smoke (verification
  later, as already discussed with the owner).
- Rebuilding a pure-LGPL FFmpeg toolchain on this host.

## Suggested order

4.80 (subscription, as the owner explicitly included it) → 4.81
cloud adapters → 4.82 store-compliance hooks → 4.83 DSP →
4.84–4.86 remaining planned capability UIs → 4.87 hardware
export wiring → 4.88 / 4.89 leftover NLE and QA/erase wiring.
Stop before any increment that would require a paid call, a
store login, a real device, or a frozen-count change.
