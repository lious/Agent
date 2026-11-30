# s1b one component being commercializable does not make a chained component or pipeline commercializable DEV API v1 (Increment 4.21)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 96df9577d8cd8dcf08d25b6fb98b90a34bfd2ab6 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover is this s1b sentence, not Increment
4.17's already-official per-component shared-obligation bound.
Increment 4.17 `SharedObligationAdmission` already requires
declared SBOM / rights verification for each of code, weights,
VAE, tokenizer, phonemizer, voice library, training data, and
reference material, and retention of public license text,
NOTICE, modification notice, attribution, and AUP. That admits
or refuses a *single* component's declared verification and
retention. It does not admit or refuse the implication that
one component being commercializable makes a chained or
composed component, or the pipeline, commercializable.
Officializing this sentence would not only wrap that 4.17 code.

This fills the missing component-interface contract for s1b
「OpenVoice可商用不使串接F5预训练变成可商用」. Source: s1b
F5-TTS预训练，含F5TTS_v1_Base row. The same row's 「代码MIT而预训练CC-BY-NC」
is an inventory fact, not officialized as a new admission.
「商业需另授权或合法自训并验全链」 is not officialized, because
that would invent a training runtime or a paid-licensing path.
This admission does not evaluate OpenVoice or F5 licenses, and
does not invent a generation runtime or a
`CommercialUseContext` evaluator. Declared flags are labels only.

This increment does not re-qualify Increment 4.17, Increment
4.20, Increment 4.11, Increment 3.35, Increment 4.18, Increment
4.14, Increment 4.19, Increment 4.15, Increment 4.16, Increment
4.13, or I-033 「不代表许可grant」. 「§2(d)输出可商业使用不等于商业运行权重获准」,
「量化不绕过」, 「最终用户例外不解除发行方义务」,
「用户主动下载不自动免除发行方责任」,
「可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-013 stays partial and is not marked
complete. Existing I-013 remainingAcceptance wording is not
silently rewritten. I-033 「真实资金对账仍未打开」 and
「不代表许可grant」 stay listed.

## P1 — scope and non-claims

t170u, t169u, t155u, and t158u permit officializing this
already-planned leftover as a Linux/Web interface. They do not
authorize inventing a CommercialUseContext evaluator, a billing
runtime, a paid API, a packing runtime, or a store-terms
runtime, downloading production weights, or claiming
real-device, paid-API, or store-release acceptance.

`ChainImplicationAdmission.admit()`:

- admits `chainImplication` only when the caller does not treat
  one component being commercializable as also making a chained
  or composed component, or the pipeline, commercializable
  (`chainedComponentMadeCommercial` stays false, even when
  `componentCommercializable` is true)
- an unknown kind is `CHAIN_IMPLICATION_KIND_UNKNOWN`
- treating a commercializable component as making the chain
  commercializable is
  `COMPONENT_COMMERCIAL_DOES_NOT_MAKE_CHAIN_COMMERCIAL`

`sharedObligationRequalified`, `operationImplicationRequalified`,
`licenseProvenanceRequalified`, `personalRevenueObligationRequalified`,
`unknownDefaultRequalified`, `restrictionDisclosureRequalified`,
`endUserExceptionRequalified`, `publisherResponsibilityRequalified`,
`subjectClassificationRequalified`, `i033GrantRequalified`,
`paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`, and
`affiliateRevenueAggregated` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-chain-implication/`.
ADR 0305.
