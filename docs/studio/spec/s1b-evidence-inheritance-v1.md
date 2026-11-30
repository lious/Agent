# s1b a later or derived version does not automatically inherit prior-version license evidence DEV API v1 (Increment 4.23)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 3621f4b7d40638ec6ef59c17fe80662ef89c913a was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover is this s1b sentence, not Increment
3.35's already-official model-name-is-not-hash bound. Increment
3.35 `LicenseProvenanceAdmission` already refuses substituting a
model name for a file hash (`MODEL_NAME_NOT_HASH`). That is an
identity bound. 「CosyVoice3不自动继承2的证据」 is a lineage
bound: even when both versions are pinned by file hash, license
evidence for version 2 does not automatically cover version 3.
Officializing this sentence would not only wrap that 3.35 code.
SkyReels 「不能按系列名启用」 is not officialized here; it should
be first-checked later against `MODEL_NAME_NOT_HASH`.

This fills the missing component-interface contract for s1b
「CosyVoice3不自动继承2的证据」. Source: s1b Kokoro-82M v1.0 /
CosyVoice2-0.5B / OpenVoiceV2 row. The same class of bound
includes Illustrious 「派生版本逐个核验」: a derived or later
version must not inherit prior-version evidence automatically.
This admission does not evaluate CosyVoice or Illustrious
licenses, and does not invent a model-pack, training, or
generation runtime. Declared flags are labels only.

This increment does not re-qualify Increment 3.35, Increment
4.22, Increment 4.17, Increment 4.13, Increment 4.21, Increment
4.20, Increment 4.11, Increment 4.18, Increment 4.14, Increment
4.19, Increment 4.15, Increment 4.16, or I-033
「不代表许可grant」. 「Kokoro权重Apache不覆盖eSpeak GPL」,
「本地不等于非商业」, 「OpenVoice可商用不使串接F5预训练变成可商用」,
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
runtime, a paid API, a packing runtime, a training runtime, or
a store-terms runtime, downloading production weights, or
claiming real-device, paid-API, or store-release acceptance.

`EvidenceInheritanceAdmission.admit()`:

- admits `evidenceInheritance` only when the caller does not
  treat a prior version's license evidence as automatically
  covering a later or derived version
  (`priorVersionEvidenceInherited` stays false, even when
  `pinnedByHash` is true)
- an unknown kind is `EVIDENCE_INHERITANCE_KIND_UNKNOWN`
- treating prior-version evidence as automatically inherited is
  `PRIOR_VERSION_EVIDENCE_NOT_INHERITED`

`licenseProvenanceRequalified`, `localNoncommercialRequalified`,
`sharedObligationRequalified`, `subjectClassificationRequalified`,
`chainImplicationRequalified`, `operationImplicationRequalified`,
`personalRevenueObligationRequalified`, `unknownDefaultRequalified`,
`restrictionDisclosureRequalified`, `endUserExceptionRequalified`,
`publisherResponsibilityRequalified`, `i033GrantRequalified`,
`paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`, and
`affiliateRevenueAggregated` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-evidence-inheritance/`.
ADR 0307.
