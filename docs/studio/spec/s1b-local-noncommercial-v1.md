# s1b a local or on-device run is not automatically non-commercial DEV API v1 (Increment 4.22)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 4bc500cc743c1026d198b3564cc9603ab76e1970 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「Kokoro权重Apache不覆盖eSpeak GPL」 is
already complete and is not officialized or re-qualified here.
Increment 4.17 `SharedObligationAdmission` already requires
declared SBOM / rights verification for `weights` and
`phonemizer` as separate itemized kinds, and each must retain
its own public license text, NOTICE, modification notice,
attribution, and AUP. Admitting Kokoro weights therefore does
not admit eSpeak, and the phonemizer admission must retain the
phonemizer's own license, not the weights' Apache license.
Officializing that sentence would only wrap that 4.17 code.
The same Kokoro row's 「voice rights及依赖/字典/phonemizer单查」
is the same itemized bound and is not taken. 「GPL可商用但闭源App分发需履约/合规前端」
is not officialized here, because that would re-qualify
Increment 4.16 link/source-obligation checks or invent a
store-terms / packing runtime.

This fills the missing component-interface contract for s1b
「本地不等于非商业」. Source: s1b LaMa big checkpoint / 未核实声库或转换包 row.
Increment 4.13 `SubjectClassificationAdmission` already refuses
treating *free acquisition* as automatically non-commercial
(`FREE_ACQUISITION_NOT_AUTOMATICALLY_NONCOMMERCIAL`). A local
or on-device run is a different fact, and 4.13 does not admit
or refuse treating locality as automatically non-commercial.
The same LaMa row's 「代码Apache不自动证明选中LaMa checkpoint范围」
and 「Piper当前GPL-3与每个voice分别核验，未选声库unknown」 are
not officialized, because those would wrap Increment 4.17
(code vs weights, and voiceLibrary itemization). This admission
does not evaluate actual commercial use, and does not invent a
`CommercialUseContext` evaluator. Declared flags are labels only.

This increment does not re-qualify Increment 4.17, Increment
4.13, Increment 4.21, Increment 4.20, Increment 4.11, Increment
3.35, Increment 4.18, Increment 4.14, Increment 4.19, Increment
4.15, Increment 4.16, or I-033 「不代表许可grant」.
「OpenVoice可商用不使串接F5预训练变成可商用」,
「§2(d)输出可商业使用不等于商业运行权重获准」, 「量化不绕过」,
「最终用户例外不解除发行方义务」, 「用户主动下载不自动免除发行方责任」,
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

`LocalNoncommercialAdmission.admit()`:

- admits `localNoncommercial` only when the caller does not
  treat a local or on-device run as automatically non-commercial
  (`localTreatedAsNonCommercial` stays false, even when
  `runsLocally` is true)
- an unknown kind is `LOCAL_NONCOMMERCIAL_KIND_UNKNOWN`
- treating a local or on-device run as automatically
  non-commercial is `LOCAL_DOES_NOT_MEAN_NONCOMMERCIAL`

`subjectClassificationRequalified`, `sharedObligationRequalified`,
`chainImplicationRequalified`, `operationImplicationRequalified`,
`licenseProvenanceRequalified`, `personalRevenueObligationRequalified`,
`unknownDefaultRequalified`, `restrictionDisclosureRequalified`,
`endUserExceptionRequalified`, `publisherResponsibilityRequalified`,
`i033GrantRequalified`, `paidApiCalled`, `jobArchivalInvented`,
`quoteApplyStarted`, `secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`, and
`affiliateRevenueAggregated` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-local-noncommercial/`.
ADR 0306.
