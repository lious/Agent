# s1b an unclosed license chain does not ban all outputs as commercially forbidden DEV API v1 (Increment 4.27)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 51971e554bba7552bb444c0cefcdeb5ff5f87afb was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「不能把warning当供应商鉴权」 is already
complete and is not officialized or re-qualified here. I-033
already officializes that fees, upload, and portrait consent
cannot be exempted by a license warning. I-053
`WARNING_DOES_NOT_EXEMPT` already refuses treating a license
warning as exempting cloud fees or YuE, portrait, or voice
rights. I-058 already refuses treating a license warning as a
release hard-block or as a V-022 exemption. Increment 3.32
`HTTP_403_NOT_LICENSE_WARNING` already refuses relabeling a
vendor HTTP 403 as a license warning. 「不能把warning当供应商鉴权」
is that same already-official pattern: a license warning does
not satisfy or stand in for an independent non-license gate,
and vendor authentication is already in the s1c 「不覆盖」 list
with those gates and is already protected by the HTTP 403
relabel bound. Officializing that sentence would only wrap
those bounds.

This fills the missing component-interface contract for s1b
「也不是宣称所有Illustrious输出禁商用」. Source: s1b
Illustrious-xl-early-release-v0 / v0.1 row, which keeps an
unclosed license chain as unknown and defaults execution to
allow_with_warning. The adjacent clause 「不是宣称已获授权」 is
not officialized, because that would wrap I-033
「不代表许可grant」. Same-row 「派生版本逐个核验」 is not
officialized, because that would wrap Increment 4.23
EvidenceInheritanceAdmission. Increment 3.41 officializes only
that output does not guarantee exclusivity, copyrightability,
or non-infringement. Increment 4.14 officializes only that
*known* restrictions must be disclosed and must not be hidden
or rewritten as allowed. Neither admits or refuses treating an
unclosed or unknown chain as a blanket commercial ban on all
outputs. This admission does not evaluate Illustrious licenses,
and does not invent a `CommercialUseContext` evaluator.
Declared flags are labels only.

This increment does not re-qualify Increment 4.26, Increment
4.25, Increment 4.24, Increment 4.23, Increment 3.35, Increment
4.22, Increment 4.17, Increment 4.13, Increment 4.21, Increment
4.20, Increment 4.11, Increment 4.18, Increment 4.14, Increment
4.19, Increment 4.15, Increment 4.16, Increment 3.32, Increment
3.41, I-058, I-053, or I-033 「不代表许可grant」. Increment 4.26
PolicyRebaseReceipt, 「不代表手机性能已验证」,
「不把Wan2.6 API许可倒推其他权重」,
「面向用户的商业App托管与商业权重再分发授权不从此推导」,
「不能按系列名启用」, 「CosyVoice3不自动继承2的证据」,
「Kokoro权重Apache不覆盖eSpeak GPL」, 「本地不等于非商业」,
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
runtime, a quote/apply path, a paid API, a packing runtime, a
training runtime, a store-terms runtime, or a real-device
qualification runtime, downloading production weights, opening
fund reconciliation, or claiming real-device, paid-API, or
store-release acceptance.

`UnknownOutputBanAdmission.admit()`:

- admits `unknownOutputBan` only when the caller does not treat
  an unclosed license chain as a blanket commercial ban on all
  outputs (`allOutputsCommerciallyForbidden` stays false, even
  when `unclosedChain` is true)
- an unknown kind is `UNKNOWN_OUTPUT_BAN_KIND_UNKNOWN`
- treating an unclosed chain as a blanket commercial ban on all
  outputs is `UNCLOSED_CHAIN_DOES_NOT_BAN_ALL_OUTPUTS`

`policyRebaseRequalified`, `outputAssuranceRequalified`,
`restrictionDisclosureRequalified`, `licenseExecutionRequalified`,
`i033GrantRequalified`, `i053WarningExemptRequalified`,
`i058WarningRequalified`, `paidApiCalled`, `jobArchivalInvented`,
`quoteApplyStarted`, `secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`,
`affiliateRevenueAggregated`, `trainingRuntimeInvented`,
`realDeviceClaimed`, `realDeviceQualificationInvented`, and
`fundReconciliationOpened` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-unknown-output-ban/`.
ADR 0311.
