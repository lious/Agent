# s1c portrait, voice, or privacy revocation still takes effect immediately DEV API v1 (Increment 4.39)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 8b9e4db5983e21e695b8ee60ff64ef3f053284d3 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「不继承工具仓许可」 is already complete
and is not officialized or re-qualified here. Increment 4.17
`SharedObligationAdmission` already requires declared SBOM /
rights verification for `code` and `weights` as separate
itemized kinds, and each must retain its own public license
text, NOTICE, modification notice, attribution, and AUP.
Admitting a tool-repository license therefore does not admit
bundled third-party weights or components such as UVR,
BS-RoFormer, SCUNet, or ncnn, and each must be verified on
its own license. Increment 4.23
`PRIOR_VERSION_EVIDENCE_NOT_INHERITED` already refuses
automatically inheriting license evidence. Officializing
“do not inherit the tool-repository license” would only
wrap those already-official itemized code-versus-weights
and non-inheritance bounds. The same pattern was already
recorded for SkyReels-V1 「仓库自有部分Apache不覆盖所有Hunyuan派生限制」
as a wrap of Increment 4.17. Same-row 「UVR/BS-RoFormer第三方权重、SCUNet、ncnn各查」
is the same itemized bound and is not taken.

This fills the missing component-interface contract for s1c
「肖像/声音/隐私撤销仍即时失效/阻断」. Source: s1c 审计/依赖 row.
Increment 3.32 `LICENSE_FACT_NO_JOB_CANCEL` /
`LICENSE_FACT_NO_DROP_CANDIDATE` /
`LICENSE_FACT_NO_PAID_RETRY` officializes only that a
license-fact-only change must not cancel a running job,
drop candidates, or trigger a paid retry. Increment 4.32
`LICENSE_FACTS_MUST_NOT_BUMP_INDEPENDENT_EPOCHS` /
`LICENSE_WARNING_MUST_NOT_REBLOCK_VIA_LEGACY_RIGHTS_EPOCH`
officializes only that license-fact changes must not bump
independent privacy/portrait/voice/sourceConsent epochs
and must not re-block via a legacy rightsEpoch. I-033
officializes only that a license warning does not exempt
fees, upload, or portrait consent. None of those bounds
admits or refuses deferring a portrait, voice, or privacy
revocation itself, including by extending the license-fact
no-job-cancel bound to a consent revocation. Same-row
「晚到/账单继续原流程」 is not officialized, because that
would wrap Increment 3.32 and I-033 late-cancel settlement.
「不回写grantRef/verified」 is not officialized, because
that would wrap Increment 3.78 and I-033 「不代表许可grant」.
This is not a privacy, consent-store, or billing runtime
and is not a `CommercialUseContext` evaluator.

The official entry is
`packages/studio_consent_revocation_probe/lib/consent_revocation_admission.dart`.
`consentRevocationImmediacy` is admitted only when a
portrait, voice, or privacy revocation is not deferred
(`consentRevocationDeferred=false`). An unknown kind is
`CONSENT_REVOCATION_KIND_UNKNOWN`. Deferring a portrait,
voice, or privacy revocation is
`CONSENT_REVOCATION_STILL_IMMEDIATE`. This is not a
re-qualification of Increment 4.38
PersonalOutputRightAdmission, Increment 4.37
LamaTemporalAdmission, Increment 4.36
WeightLicenseScopeAdmission, Increment 4.35
VariantCapabilityAdmission, Increment 4.34
LeaderboardLicenseAdmission, Increment 4.33
UnknownFailureAdmission, Increment 4.32
LicenseFactsEpochAdmission, Increment 4.31
UnknownExtensionAdmission, Increment 4.30 workbench
chrome and semantic-tree contracts, Increment 3.32,
I-033, I-010 / C.5 typography, or I-033 「不代表许可grant」.
A typography runtime, packing runtime, secret-store,
billing runtime, paid API, second-account runtime,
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
