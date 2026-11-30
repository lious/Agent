# s1b per-frame LaMa is not already-implemented temporal inpainting DEV API v1 (Increment 4.37)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base b812aa1fc190ab2f5c24f79fb43d239764d5ce7f was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「本轮不扩展承诺其他V2/V3」 is already
complete and is not officialized or re-qualified here.
Increment 4.23 `PRIOR_VERSION_EVIDENCE_NOT_INHERITED`
already refuses treating a prior version's license evidence
as automatically covering a later or derived version.
Increment 4.25 `API_LICENSE_DOES_NOT_TRANSFER_TO_OTHER_WEIGHTS`
already refuses transferring an API license to other weight
packs. Increment 3.35 `MODEL_NAME_NOT_HASH` already refuses
substituting a model or series name for a file hash;
Increment 4.24 already recorded that 「不能按系列名启用」 is
complete under that bound. Officializing “this round does
not extend the commitment to other V2/V3 variants” would
only wrap those already-official “evidence, license, and
series-name commitments do not transfer to other versions
or weights” bounds. Same-row 「Skywork Community非系列统一Apache」
and 「具体权重依赖未冻结」 are the same 3.35 series-name /
unfrozen-weight bound and are not taken.

This fills the missing component-interface contract for s1b
「逐帧LaMa不能冒充已实现时序补全」. Source: s1b ProPainter /
E2FGVI官方 / AnimeGANv2受限配置 row. Increment 4.35
`VariantCapabilityAdmission` officializes only that official
variants of the same product, including ACE-Step 1.5
official base, sft, and turbo, must not be treated as
having interchangeable capabilities. I-058
`FIXTURES_UNQUALIFIED` officializes only that fixtures do
not qualify unverified capabilities, and Increment 4.26
already recorded that 「不代表手机性能已验证」 is complete
under that standing non-claim. Neither bound admits or
refuses treating per-frame LaMa, a different technique,
as already-implemented temporal inpainting such as
ProPainter or E2FGVI temporal completion. Same-row
「API授权事实另评」 is not officialized, because that would
invent a paid API or vendor-offer verification runtime.
Same-row 「供应商真实拒绝/鉴权失败或接口能力不存在仍不可执行」
is not officialized, because that would wrap s1c 「不覆盖」
and the Increment 4.36 first-check. 「可凭另授商业许可按范围重评」
is not officialized, because that would invent a paid-
licensing path or wrap Increment 4.23. A capability
catalog runtime is not invented. This is not a
`CommercialUseContext` evaluator.

The official entry is
`packages/studio_lama_temporal_probe/lib/lama_temporal_admission.dart`.
`lamaTemporalIsolation` is admitted only when per-frame
LaMa is not treated as already-implemented temporal
inpainting (`frameLamaIsTemporalInpainting=false`). An
unknown kind is `LAMA_TEMPORAL_KIND_UNKNOWN`. Treating
per-frame LaMa as already-implemented temporal inpainting
is `FRAME_LAMA_NOT_TEMPORAL_INPAINTING`. This is not a
re-qualification of Increment 4.36
WeightLicenseScopeAdmission, Increment 4.35
VariantCapabilityAdmission, Increment 4.34
LeaderboardLicenseAdmission, Increment 4.33
UnknownFailureAdmission, Increment 4.32
LicenseFactsEpochAdmission, Increment 4.31
UnknownExtensionAdmission, Increment 4.30 workbench
chrome and semantic-tree contracts, Increment 4.25,
Increment 4.23, Increment 3.35, I-058, I-010 / C.5
typography, or I-033 「不代表许可grant」. A typography
runtime, packing runtime, secret-store, billing runtime,
paid API, second-account runtime, alternate-endpoint
runtime, auth-bypass runtime, capability catalog runtime,
and CommercialUseContext evaluator are not invented.
I-013 stays partial. I-010 stays partial after C.5.
Complete OpenType shaping is not claimed. I-033
「真实资金对账仍未打开」 is not cleared. Schema v10 and
`edit_proposals` are not merged. Project `user_version`
stays 9. InversePatch kind stays `restoreSnapshot`.
FoundationApp is not rewritten into a four-zone product
UI. Cross-device v1.6 is left intact; v1.7 and v1.8 are
not started.
