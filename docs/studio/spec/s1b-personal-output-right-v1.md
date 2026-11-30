# s1b a personal exception must not erase the personal commercial output right DEV API v1 (Increment 4.38)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base e0763e175ceefa94fdcb5a95a0d59d206edafc89 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「商业/安全审核备案及完整条款须按目标地域/用途闭合」
is already complete and is not officialized or re-qualified here.
Increment 4.14 already requires known territory, non-commercial,
revenue, and competition restrictions to be disclosed as-is and
not rewritten as allowed. Increment 4.16 already requires D or R
to declare that App Store terms, link/source-obligation, and
weight-redistribution compatibility were checked, and is not a
store-terms or filing runtime. Increment 4.18
`TERRITORY_MUST_NOT_BE_EMPTY` already refuses an empty territory.
Increment 4.10 already requires a cross-app recheck of the
target region and operation. Increment 4.27
`UNCLOSED_CHAIN_DOES_NOT_BAN_ALL_OUTPUTS` already keeps an
unclosed license chain unknown and forbids treating it as
closed or rewriting it as a blanket output ban. Officializing
“commercial/security review filings and complete terms must be
closed for the target territory and use” would only wrap those
already-official disclosure, declared-compatibility, territory,
target-region/use recheck, and unclosed-chain-closure bounds,
and would invent a store-terms or regulatory-filing runtime.
Same SkyReels-V2-row 「Skywork Community非系列统一Apache」,
「具体权重依赖未冻结」, and 「本轮不扩展承诺其他V2/V3」 were
already recorded as complete under Increment 3.35 / 4.23 /
4.25 in Increment 4.37 and are not taken.

This fills the missing component-interface contract for s1b
「不抹掉个人商业输出权」. Source: s1b YuE2个人附加许可 footnote.
Increment 4.24 `PersonalExceptionScopeAdmission` officializes
only that a personal-creation, client-work, or sell-output
exception does not derive commercial App hosting or commercial
weight-redistribution authorization
(`PERSONAL_EXCEPTION_DOES_NOT_DERIVE_HOSTING`,
`PERSONAL_EXCEPTION_DOES_NOT_DERIVE_REDISTRIBUTION`).
Increment 4.27 officializes only that an unclosed license
chain must not be rewritten as a blanket commercial output
ban. Increment 3.41 officializes only that output does not
guarantee exclusivity, copyrightability, or non-infringement.
None of those bounds admits or refuses treating the personal
exception itself as erasing the personal commercial output
right that remains for personal users, content creators, and
musicians acting in an individual capacity. Same-footnote
「也不推导托管运营权」 is already complete under Increment
4.24 and is not officialized again. This is not a
`CommercialUseContext` evaluator.

The official entry is
`packages/studio_personal_output_right_probe/lib/personal_output_right_admission.dart`.
`personalOutputRightPreservation` is admitted only when a
personal exception is not treated as erasing the personal
commercial output right
(`personalCommercialOutputRightErased=false`). An unknown
kind is `PERSONAL_OUTPUT_RIGHT_KIND_UNKNOWN`. Treating a
personal exception as erasing the personal commercial
output right is `PERSONAL_COMMERCIAL_OUTPUT_RIGHT_NOT_ERASED`.
This is not a re-qualification of Increment 4.37
LamaTemporalAdmission, Increment 4.36
WeightLicenseScopeAdmission, Increment 4.35
VariantCapabilityAdmission, Increment 4.34
LeaderboardLicenseAdmission, Increment 4.33
UnknownFailureAdmission, Increment 4.32
LicenseFactsEpochAdmission, Increment 4.31
UnknownExtensionAdmission, Increment 4.30 workbench
chrome and semantic-tree contracts, Increment 4.27,
Increment 4.24, Increment 3.41, I-010 / C.5 typography,
or I-033 「不代表许可grant」. A typography runtime, packing
runtime, secret-store, billing runtime, paid API,
store-terms runtime, second-account runtime,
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
