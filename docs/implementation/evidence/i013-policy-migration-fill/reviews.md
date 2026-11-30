# Increment 4.42 reviews

## Review 1 — plan binding
The first-check leftover
「带风险产物不能标“已获授权/已通过商店审核”」
is already complete under I-033 「不代表许可grant」
(continuing under allow_with_warning does not represent
obtaining a license grant), Increment 4.14's recording that
「不伪造grant」 is complete under that bound and Increment
3.78 assessModelPackLicense (a commercial-license gap must
not fabricate a grant), I-058 ReleaseQualifier
(V022_GATE_UNMET, I053_REQUIRED, store-release acceptance
is not claimed, and a store-submission path is not
invented), and s1c Planner
「允许生成/构建/打包，但不自动取得服务访问或商店审核通过」.
s1c UI already presents “允许执行（有许可风险，非已获授权）”.
Officializing “a risk-bearing product must not be labeled
already authorized or already store-reviewed” would only
wrap those already-official grant-is-not-obtained and
store-release-is-not-claimed bounds. Same-paragraph
「构建完整性仍固定sourceRevision、文件SHA256与依赖SBOM」 was
already recorded as complete in Increment 4.41 and is not
taken. Previously officialized leftovers from 4.10–4.41 are
not officialized again.

The still-missing leftover is the s1c 审批/多App row
「缺旧策略记录时迁移显式填该值」. Same-row
「不因缺许可资料退回block」 is already complete under the 1C
allow_with_warning default in ADR 0001 and Increment 3.32,
as recorded in Increment 4.29, and is not officialized
again. Increment 4.26 officializes only PolicyRebaseReceipt
for a same-scope license fact or policy-hash change. Those
bounds are not this explicit-fill interface: when an old
policy record is missing during migration, the 1C
allow_with_warning default must be filled explicitly and
must not be left implicit. A schema migrator is not
invented. This leftover remains a missing
component-interface.

## Review 2 — acceptance gates
policyMigrationExplicitFill is admitted only when a
missing old policy record is not left implicit
(missingOldPolicyLeftImplicit stays false). An unknown
kind is POLICY_MIGRATION_FILL_KIND_UNKNOWN. Leaving a
missing old policy record implicit on migration is
MISSING_POLICY_RECORD_MUST_BE_EXPLICITLY_FILLED.
user_version stays 9. InversePatch kind stays
restoreSnapshot.

## Review 3 — non-claims
I-013 stays partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-001
「两App同asset字节但session不可互读」 is unchanged. I-003
「namespace越界读写=0」 is unchanged. I-005 remainingAcceptance
is unchanged. I-006 and I-007 remainingAcceptance stay empty.
I-012 remainingAcceptance is unchanged. I-025 remainingAcceptance
stays exactly 「恢复最后durable编辑；导出通过I-024。」. I-010
stays partial after C.5; its remainingAcceptance prefix is
unchanged, and complete OpenType shaping, lossless arbitrary
ASS round-trip, real-device, or bit-identical GPU acceptance
is not claimed. I-055 and I-061 stay planned. I-033
「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed
and are not re-qualified. I-014, I-024, I-026, I-040, I-042,
I-053, and I-054 stay partial. Counts stay 0/62/12/13. No paid
API, no billing runtime, no quote/apply, no fund
reconciliation, no job archival, no secret-store, no packing
runtime, no store-terms runtime, no revenue-aggregation
runtime, no training runtime, no typography runtime
(FreeType/HarfBuzz/FriBidi/GSUB/GPOS/ligatures/bidi/SDF/MSDF/
stroke/blur/shadows), no capability catalog runtime, no
second-account runtime, no alternate-endpoint runtime, no
auth-bypass runtime, no schema migrator, no real-device
qualification runtime, and no CommercialUseContext
evaluator. Store-release, real-device, screen-reader, and
real-inference acceptance are not claimed. FoundationApp is
not rewritten into a four-zone product UI. Schema v10 and
edit_proposals are not merged. ADR 0229 is not reopened.
Increment 4.41, Increment 4.40, Increment 4.39, Increment
4.38, Increment 4.37, Increment 4.36, Increment 4.35,
Increment 4.34, Increment 4.33, Increment 4.32, Increment
4.31, Increment 4.30, Increment 4.29, Increment 4.26,
Increment 3.32, I-058, I-033, I-010, and C.5 typography are
not re-qualified. Cross-device v1.6 is left intact; v1.7
and v1.8 are not started.
「带风险产物不能标“已获授权/已通过商店审核”」,
「下载/submit/发行/归档/输出均记录事实+执行决定」,
「构建完整性仍固定sourceRevision、文件SHA256与依赖SBOM」,
「分别记事件」,
「不能把warning当供应商鉴权」,
「不因缺许可资料退回block」,
and already-landed sentences from Increments 4.10–4.41 are not
officialized again. I-037 remainingScope FTS sentence is
unchanged.
