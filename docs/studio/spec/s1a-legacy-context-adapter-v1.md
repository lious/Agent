# s1a the old 8D context is only an adapter layer and must not allow alone DEV API v1 (Increment 4.43)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 614930602deadf3a4e78852c5db06cbfdd7c5843 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「API条款/竞争归类/商业报价未核实不编造」
is already complete and is not officialized or re-qualified here.
Increment 4.18 `UnknownDefaultAdmission` already refuses treating
unknown competition as false (`UNKNOWN_COMPETES_TREATED_AS_FALSE`)
and treating unknown revenue as 0 (`UNKNOWN_REVENUE_TREATED_AS_ZERO`).
I-033 「不代表许可grant」 and Increment 3.78 `assessModelPackLicense`
already refuse fabricating a grant or verified license terms when
those facts have not been verified. Officializing “unverified API
terms, competition classification, or commercial quotes must not be
fabricated” would only wrap those already-official unknown-must-not-
be-filled-in and grant-must-not-be-fabricated bounds. Officializing
unverified commercial quotes as a quote admission would invent a
billing runtime; Increment 4.18 already declined
「营收按许可证affiliate范围聚合」 for that reason, and a paid API or
billing runtime is not invented here. Same-paragraph
「带风险产物不能标“已获授权/已通过商店审核”」 was already recorded as
complete in Increment 4.42 and is not taken.
「缺旧策略记录时迁移显式填该值」 was officialized in Increment 4.42
and is not officialized again. 「不伪造grant」 is not officialized
again.

This fills the missing component-interface contract for s1a
「旧8D ctx只是适配层，不能单独allow」. Source: s1a comment above
the commercial-use context. Same-line
「经营角色由可信配置签发，不允许请求自己选个人豁免」 and
「可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级」
are already complete under Increment 3.35 `ROLE_NOT_TRUSTED_CONFIG`
and `PERSONAL_EXEMPTION_SELF_SELECTED`, as recorded in Increment
4.18 and Increment 4.07, and are not officialized again. Increment
3.35 officializes only that an LLM or external Skill is not trusted
AppProfile configuration and that a self-selected personal exemption
must not downgrade the commercial role. Those bounds do not admit or
refuse treating the old 8D context object itself as sufficient to
allow. This leftover is that the old 8D context is only an adapter
layer and must not allow alone. A `CommercialUseContext` evaluator
is not invented. Adjacent 「旧context缺许可字段由可信适配器显式归unknown」
is not officialized here.

The official entry is
`packages/studio_legacy_context_adapter_probe/lib/legacy_context_adapter_admission.dart`.
`legacyContextAdapterOnly` is admitted only when the old 8D
context is not treated as a standalone allow
(`legacyEightDContextAllowedAlone=false`). An unknown kind is
`LEGACY_CONTEXT_ADAPTER_KIND_UNKNOWN`. Treating the old 8D
context as sufficient by itself to allow is
`LEGACY_8D_CONTEXT_MUST_NOT_ALLOW_ALONE`. This is not a
re-qualification of Increment 4.42
PolicyMigrationFillAdmission, Increment 4.41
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
chrome and semantic-tree contracts, Increment 4.18
UnknownDefaultAdmission, Increment 3.35, Increment 3.78,
I-058, I-010 / C.5 typography, or I-033 「不代表许可grant」.
A typography runtime, packing runtime, secret-store,
billing runtime, paid API, job-archival runtime, schema
migrator, second-account runtime, alternate-endpoint
runtime, auth-bypass runtime, and CommercialUseContext
evaluator are not invented. I-013 stays partial. I-010
stays partial after C.5. Complete OpenType shaping is not
claimed. I-033 「真实资金对账仍未打开」 is not cleared.
Schema v10 and `edit_proposals` are not merged. Project
`user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. FoundationApp is not rewritten into a
four-zone product UI. Cross-device v1.6 is left intact;
v1.7 and v1.8 are not started.
