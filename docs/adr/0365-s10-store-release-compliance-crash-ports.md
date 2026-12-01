# ADR 0365 — Store-release compliance, privacy-manifest consistency, crash-reporting port, and region policy fixtures

## Status

Accepted for Increment 4.82 (t213u). Owner grant t170u / t189u / t190u /
t199u / t204u / t205u / t208u and the explicit t213u request to finish
every planning-document item whose code layer can be written now
authorize this increment. Official V-022 stays `blocked`. This increment
does not invent official V-017 file digests, does not claim commercial
license clearance, does not mark I-016–I-019, I-053, I-054, or I-058
complete, and does not start typography, XD v1.8, schema v10, or I-004
attach.

## Context

V-022 (regional store, payment, and privacy-release verification)
remains blocked on live store accounts, sandbox receipts, and human
review. Official I-053 `EntitlementLedger`, I-054 `PermissionBroker` /
`PrivacyService`, and I-058 `ReleaseQualifier` already exist as
DEV-PURE slices and must not be rewritten. I-058 already refuses a
paid store release with `V022_GATE_UNMET` until V-022 is met, and
treats a license warning as neither a hard block nor a V-022 exemption.

The 4.79 roadmap named Increment 4.82 as the store-compliance /
privacy-manifest / crash-reporting **code layer**, implemented with
deterministic fixtures and no live vendor or store network calls.

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

Official V-022 remainingAcceptance stays exactly:
重复receipt发放=1次；撤销后不新发额度；隐私声明与网络追踪一致；未获得账号/沙盒的测试留unvalidated，不伪填通过。

## Decision

1. Add a new web-safe package `packages/studio_release_compliance`
   (zero `dart:io`) rather than rewriting I-053, I-054, or I-058.
2. `PrivacyManifestChecker` compares declared runtime capabilities
   (SDK, connector, telemetry, model pack, store entitlement) with
   Apple / Google Play / Microsoft / Web privacy manifests. Undeclared
   collection is `PRIVACY_UNDECLARED_CAPABILITY`. Missing required-reason
   APIs are `PRIVACY_REQUIRED_REASON_MISSING`. Export-encryption drift
   is `PRIVACY_EXPORT_ENCRYPTION_MISMATCH`. Missing IAP or store
   entitlements are `STORE_ENTITLEMENT_MISMATCH`.
3. Artifacts with `licenseStatus` `unknown` / `missing` / `restricted`
   or `licenseDisposition` `allow_with_warning` (for example GPL FFmpeg
   or ungranted weights) can never set `storeReviewPassed: true`
   (`COMMERCIAL_RISK_BLOCKS_STORE_PASS`). A clean local preflight still
   cannot claim a live review (`STORE_COMPLIANCE_UNVERIFIED_IN_STORE`).
4. `CrashReporterPort` plus `InMemoryFakeCrashReporter` redact Bearer
   tokens, API keys, home-directory paths, emails, and phone numbers,
   default `crashTelemetryOptIn` to false (opt-out drops events), keep
   an offline ring buffer, and hold `liveVendorConnected: false` with
   `networkRequestCount: 0`.
5. `RegionPolicyCatalog` covers US, EU/GDPR, UK, JP, and a CN
   restricted/excluded store: telemetry defaults stay opt-out, cloud
   AI is unavailable and store distribution is restricted in CN, and
   right-to-delete / export hooks are recorded locally without a
   vendor submission. `storeDistributionReady` stays false.
6. Wire `EditorComplianceController` and `ReleaseCompliancePanel`
   (badge: “code-layer preflight / not submitted to live stores”) into
   FoundationApp and WebStudioApp.
7. Official V-022 remains `blocked`. I-058 `v022Claimed` stays false.

## Consequences

- Manifest consistency, crash redaction, and region policy can be
  exercised in Linux and Web builds without a store account.
- No live store, crash vendor, paid API, or V-022 pass is claimed.
