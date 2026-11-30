# s1c a missing old policy record must be explicitly filled with allow_with_warning on migration DEV API v1 (Increment 4.42)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 9b3cf70a5c10e277f71f2f6cc9ef54194ae0514d was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「带风险产物不能标“已获授权/已通过商店审核”」
is already complete and is not officialized or re-qualified here.
I-033 「不代表许可grant」 already states that continuing under
allow_with_warning does not represent obtaining a license
grant. Increment 4.14 already recorded that 「不伪造grant」
is complete under that I-033 bound and Increment 3.78
`assessModelPackLicense` (a commercial-license gap must not
fabricate a grant). s1c UI already presents “允许执行（有许可风险，非已获授权）”.
I-058 ReleaseQualifier already refuses a paid store release
without V-022 and I-053 (`V022_GATE_UNMET`, `I053_REQUIRED`),
keeps `storeReleaseAccepted` false, and does not invent a
store-submission path. s1c Planner already states
「允许生成/构建/打包，但不自动取得服务访问或商店审核通过」.
Officializing “a risk-bearing product must not be labeled
already authorized or already store-reviewed” would only
wrap those already-official grant-is-not-obtained and
store-release-is-not-claimed bounds. Same-paragraph
「许可条款/主体/地域/有效期缺口记风险清单，不再因未审定商业许可禁止项目执行/打包」
is the 1C default and is not taken. 「构建完整性仍固定sourceRevision、文件SHA256与依赖SBOM」
was already recorded as complete in Increment 4.41 and is
not taken.

This fills the missing component-interface contract for s1c
「缺旧策略记录时迁移显式填该值」. Source: s1c 审批/多App row.
Increment 4.29 already recorded that
「不因缺许可资料退回block」 is complete under the 1C
`allow_with_warning` default in ADR 0001 and Increment 3.32
license-execution bounds; that sentence is not officialized
again. The 1C default officializes only the warning-not-block
value. Increment 4.26 `PolicyRebaseAdmission` officializes
only that a PolicyRebaseReceipt may be issued for a
same-scope license fact or policy-hash change, reusing the
original approval without altering its signature. Neither
bound admits or refuses leaving a missing old policy record
implicit on migration instead of explicitly filling
allow_with_warning. Same-row 「执行用目标App支持的同合同策略」
and 「跨App不带密钥/预算批准」 were already recorded as wraps
and are not taken. A schema migrator, packing runtime, and
`CommercialUseContext` evaluator are not invented.

The official entry is
`packages/studio_policy_migration_fill_probe/lib/policy_migration_fill_admission.dart`.
`policyMigrationExplicitFill` is admitted only when a
missing old policy record is not left implicit
(`missingOldPolicyLeftImplicit=false`). An unknown kind is
`POLICY_MIGRATION_FILL_KIND_UNKNOWN`. Leaving a missing old
policy record implicit on migration is
`MISSING_POLICY_RECORD_MUST_BE_EXPLICITLY_FILLED`. This is
not a re-qualification of Increment 4.41
OperationFactDecisionAdmission, Increment 4.40
AuditEventSeparationAdmission, Increment 4.39
ConsentRevocationAdmission, Increment 4.38
PersonalOutputRightAdmission, Increment 4.37
LamaTemporalAdmission, Increment 4.36
WeightLicenseScopeAdmission, Increment 4.35
VariantCapabilityAdmission, Increment 4.34
LeaderboardLicenseAdmission, Increment 4.33
UnknownFailureAdmission, Increment 4.32
LicenseFactsEpochAdmission, Increment 4.31
UnknownExtensionAdmission, Increment 4.30 workbench
chrome and semantic-tree contracts, Increment 4.29,
Increment 4.26, Increment 3.32, I-058, I-010 / C.5
typography, or I-033 「不代表许可grant」. A typography
runtime, packing runtime, secret-store, billing runtime,
paid API, job-archival runtime, schema migrator,
second-account runtime, alternate-endpoint runtime,
auth-bypass runtime, and CommercialUseContext evaluator
are not invented. I-013 stays partial. I-010 stays
partial after C.5. Complete OpenType shaping is not
claimed. I-033 「真实资金对账仍未打开」 is not cleared.
Schema v10 and `edit_proposals` are not merged. Project
`user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. FoundationApp is not rewritten into a
four-zone product UI. Cross-device v1.6 is left intact;
v1.7 and v1.8 are not started.
