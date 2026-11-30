# s1b a weight-pack license is not an API subscription contract DEV API v1 (Increment 4.36)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 84aa58648dc7d049d4cd5e30ce15b2fd2dd43ce4 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「provider因许可拒绝的事实仍providerRefusal，不绕其鉴权/另接口/另一账号」
is already complete and is not officialized or re-qualified here.
s1c 「不覆盖」 already keeps 供应商真实拒绝/鉴权 as a wait/block
gate, forbids bypassing a tool or platform check, and forbids
relabeling HTTP 403 as a license warning and retrying.
Increment 3.32 `HTTP_403_NOT_LICENSE_WARNING` already refuses
relabeling an HTTP 403 as a license warning.
Increment 3.32 `LICENSE_GAP_NO_AUTO_SWITCH` already refuses
auto-switching to another model because of a license gap.
The Increment 4.27 wrap already recorded that
「不能把warning当供应商鉴权」 is complete under I-033, I-053
`WARNING_DOES_NOT_EXEMPT`, I-058 `WARNING_IS_NOT_HARD_BLOCK` /
`WARNING_DOES_NOT_EXEMPT`, and Increment 3.32
`HTTP_403_NOT_LICENSE_WARNING`. Officializing that sentence
would only wrap those already-official “a provider refusal
stays a provider refusal, and a license warning or license
gap must not bypass vendor authentication or switch path”
bounds. A second-account, alternate-endpoint, or auth-bypass
runtime is not invented.

This fills the missing component-interface contract for s1b
「不是API订购合同」. Source: s1b FLUX §2(a)(b)(d) footnote
on the FLUX.1-dev NC License v1.1.1. Increment 4.25
`ApiLicenseScopeAdmission` officializes only that an API
license for one model must not be used to infer rights over
other weight packs (`API_LICENSE_DOES_NOT_TRANSFER_TO_OTHER_WEIGHTS`).
Increment 4.11 `A_DOES_NOT_IMPLY_SELF_HOSTING` officializes
only that an admitted A does not imply self-hosting rights
for that same admitted surface. Neither bound admits or
refuses treating a weight-pack license document itself as
an API subscription contract. Same-row
「合法获授权API输出独立核验」 is not officialized, because
that would invent a paid API or vendor-offer verification
runtime. 「§2(d)输出可商业使用不等于商业运行权重获准」 and
「量化不绕过」 are already-landed and are not officialized
again. This is not a paid API and is not a
`CommercialUseContext` evaluator.

The official entry is
`packages/studio_weight_license_scope_probe/lib/weight_license_scope_admission.dart`.
`weightLicenseNotApiContract` is admitted only when a
weight-pack license is not treated as an API subscription
contract (`weightLicenseIsApiSubscription=false`). An
unknown kind is `WEIGHT_LICENSE_SCOPE_KIND_UNKNOWN`.
Treating a weight-pack license as an API subscription
contract is `WEIGHT_LICENSE_IS_NOT_API_SUBSCRIPTION`.
This is not a re-qualification of Increment 4.35
VariantCapabilityAdmission, Increment 4.34
LeaderboardLicenseAdmission, Increment 4.33
UnknownFailureAdmission, Increment 4.32
LicenseFactsEpochAdmission, Increment 4.31
UnknownExtensionAdmission, Increment 4.30 workbench
chrome and semantic-tree contracts, Increment 4.25,
Increment 4.11, Increment 4.23, Increment 3.35, Increment
3.32, I-010 / C.5 typography, or I-033 「不代表许可grant」.
A typography runtime, packing runtime, secret-store,
billing runtime, paid API, second-account runtime,
alternate-endpoint runtime, auth-bypass runtime,
capability catalog runtime, and CommercialUseContext
evaluator are not invented. I-013 stays partial. I-010
stays partial after C.5. Complete OpenType shaping is not
claimed. I-033 「真实资金对账仍未打开」 is not cleared.
Schema v10 and `edit_proposals` are not merged. Project
`user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. FoundationApp is not rewritten into a
four-zone product UI. Cross-device v1.6 is left intact;
v1.7 and v1.8 are not started.
