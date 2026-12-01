# Increment 4.82 reviews

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

Official V-022 remainingAcceptance stays exactly:
重复receipt发放=1次；撤销后不新发额度；隐私声明与网络追踪一致；未获得账号/沙盒的测试留unvalidated，不伪填通过。

## 1. Contract / domain

A dedicated `packages/studio_release_compliance` package was added so
that official I-053 `EntitlementLedger`, I-054 `PermissionBroker` /
`PrivacyService`, and I-058 `ReleaseQualifier` were not rewritten.
Privacy-manifest models cover Apple, Google Play, Microsoft, and Web.
A local preflight can be consistent and still leave
`storeReviewPassed: false`, `liveStoreSubmitted: false`, and
`v022Claimed: false`. Commercial-risk artifacts (`licenseStatus`
unknown or `allow_with_warning`, including GPL FFmpeg and ungranted
weights) raise `COMMERCIAL_RISK_BLOCKS_STORE_PASS`. Official V-022
stays `blocked`.

## 2. Edge-cases / redaction / region policy

Undeclared collection, missing required-reason APIs, export-encryption
drift, and missing IAP or store entitlements are explicit findings.
A clean preflight without commercial risk still cannot claim a live
review (`STORE_COMPLIANCE_UNVERIFIED_IN_STORE`). The crash port
redacts Bearer tokens, API keys, home-directory paths, emails, and
phone numbers; opt-out drops events; a capacity-3 ring buffer evicts
the oldest event; `flush()` does not open a network path.
`liveVendorConnected` stays false and `networkRequestCount` stays 0.
CN is store-restricted and cloud-AI unavailable; US/EU/UK/JP still
cannot claim distribution readiness. Delete and export hooks are
recorded locally only.

## 3. Redlines / static-analysis

`dart analyze packages/studio_release_compliance` reported 0 issues.
`flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`
reported 0 issues. `dart test packages/studio_release_compliance`
passed 10/10. Combined with existing `studio_cloud_ports` and
`studio_billing` tests, 38/38 Dart tests passed. `flutter test` of
`release_compliance_panel_test.dart` passed 3/3. The new Python
guardrail covers counts, remainingAcceptance, LICENSE.core,
user_version=9, frozen I-053 / I-054 / I-058 / ASR / gateway sources,
and prior guardrails vs base
`f95fafb3a3489420b92ae476e245214e6ccabb82`. Official 87-task counts
stay 0/62/12/13. Official XD counts stay 0/8/1/1. V-022 stays
blocked. Typography, schema v10, and I-004 attach were not started.
Weight files and build outputs were not committed. No live store,
crash vendor, or paid API call was made.
