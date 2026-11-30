# s1a download, submit, release, archive, and output must record facts and the execution decision DEV API v1 (Increment 4.41)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 6ad6480035656b963c0a99c469ee2889b2562ae6 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「构建完整性仍固定sourceRevision、文件SHA256与依赖SBOM」
is already complete and is not officialized or re-qualified here.
s1c 「不覆盖」 already keeps 模型签名/hash完整性 as an independent
wait/block gate that a license-gap default does not relax.
Increment 3.35 `MODEL_NAME_NOT_HASH` already refuses using a
model name in place of a file hash, so the file SHA256 pin
stays required. Increment 4.17 `SharedObligationAdmission`
already requires declared SBOM / rights verification for
itemized components, which is the dependency-SBOM pin.
Officializing “build integrity still pins sourceRevision,
file SHA256, and dependency SBOM” would only wrap those
already-official “independent integrity, hash, and SBOM
gates still apply; the 1C license-gap default does not
exempt them” bounds, and would invent a packing or build
runtime. Same-paragraph 「许可条款/主体/地域/有效期缺口记风险清单，不再因未审定商业许可禁止项目执行/打包」
is the 1C allow_with_warning default and is not taken.
「带风险产物不能标“已获授权/已通过商店审核”」 is a separate
leftover and is not officialized here.

This fills the missing component-interface contract for s1a
「下载/submit/发行/归档/输出均记录事实+执行决定」. Source: s1a
comment block (复用8D证据记录). Increment 4.40
`AuditEventSeparationAdmission` officializes only that fact
assessment, policy version, execution decision, warnings,
non-license gates, and job/plan/revision must remain
separate event kinds and must not be collapsed into one
record (`AUDIT_EVENTS_MUST_REMAIN_SEPARATE`). That bound
does not admit or refuse omitting the facts or the
execution decision on a download, submit, release, archive,
or output operation. The same comment's
「不能把warning当供应商鉴权」 is already complete under the
Increment 4.27 wrap and is not officialized again. Existing
8D evidence records are reused; a new evidence store, a
`CommercialUseContext` evaluator, I-013 job archival, and a
packing runtime are not invented. This is not a secret-
store or billing runtime.

The official entry is
`packages/studio_operation_fact_decision_probe/lib/operation_fact_decision_admission.dart`.
`operationFactDecisionRecording` is admitted only when a
download, submit, release, archive, or output operation
does not omit the facts or the execution decision
(`factsOrDecisionOmitted=false`). An unknown kind is
`OPERATION_FACT_DECISION_KIND_UNKNOWN`. Omitting the facts
or the execution decision on those operations is
`OPERATION_MUST_RECORD_FACTS_AND_DECISION`. This is not a
re-qualification of Increment 4.40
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
chrome and semantic-tree contracts, Increment 4.17,
Increment 3.35, Increment 3.22, I-010 / C.5 typography,
or I-033 「不代表许可grant」. A typography runtime, packing
runtime, secret-store, billing runtime, paid API,
job-archival runtime, second-account runtime,
alternate-endpoint runtime, auth-bypass runtime, and
CommercialUseContext evaluator are not invented. I-013
stays partial. I-010 stays partial after C.5. Complete
OpenType shaping is not claimed. I-033
「真实资金对账仍未打开」 is not cleared. Schema v10 and
`edit_proposals` are not merged. Project `user_version`
stays 9. InversePatch kind stays `restoreSnapshot`.
FoundationApp is not rewritten into a four-zone product
UI. Cross-device v1.6 is left intact; v1.7 and v1.8 are
not started.
