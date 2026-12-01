# S10 store-release compliance and crash ports (Increment 4.82)

This supplement binds V-022 privacy-statement consistency, store
preflight, and unverified-sandbox honesty to a code layer. Official
V-022 stays `blocked`. SQLite `user_version` stays 9. Official I-054
and I-058 sources are not rewritten.

## Privacy manifests

Declarative models exist for Apple App Store (`PrivacyInfo.xcprivacy`
required-reason APIs), Google Play Data Safety, Microsoft Store
capabilities, and Web permissions. Every runtime capability (SDK,
connector, telemetry, model pack, IAP entitlement) must appear in the
manifest, including collected categories, required-reason APIs, and
export-encryption flags.

Error codes:

- `PRIVACY_UNDECLARED_CAPABILITY`
- `PRIVACY_REQUIRED_REASON_MISSING`
- `PRIVACY_EXPORT_ENCRYPTION_MISMATCH`
- `STORE_ENTITLEMENT_MISMATCH`
- `STORE_COMPLIANCE_UNVERIFIED_IN_STORE`
- `COMMERCIAL_RISK_BLOCKS_STORE_PASS`

`storeReviewPassed` is never true in this layer. Commercial risk
(`licenseStatus` unknown / missing / restricted, or
`allow_with_warning`, including GPL FFmpeg and ungranted weights)
blocks any attempt to mark a store pass.

## Crash reporting

`CrashReporterPort` accepts crash, ANR, breadcrumb, and fatal events.
PII redaction covers Bearer tokens, API keys, `/home` `/Users`
`C:\Users` paths, emails, and phone numbers. `crashTelemetryOptIn`
defaults to false and drops events. Opted-in events stay in an
offline ring buffer. `InMemoryFakeCrashReporter` keeps
`liveVendorConnected: false` and `networkRequestCount: 0`. `flush()`
is a no-op.

## Region policy

Fixtures for US, EU/GDPR, UK, JP, and CN (restricted / excluded
store). Telemetry default opt-in is false in every region. Cloud AI
and store distribution are restricted in CN
(`REGION_CLOUD_AI_UNAVAILABLE`, `REGION_STORE_RESTRICTED`). Other
regions still cannot claim distribution readiness
(`STORE_COMPLIANCE_UNVERIFIED_IN_STORE`). Right-to-delete and
right-to-export hooks are recorded locally and are not submitted to a
vendor.

## UI

`ReleaseCompliancePanel` shows the preflight badge, consistency
results, a crash opt-in toggle, a redacted preview, a region selector,
and the honest refusal to mark a live store pass.
