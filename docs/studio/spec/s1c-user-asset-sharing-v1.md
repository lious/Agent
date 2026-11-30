# s1c the 1C policy does not grant sharing rights over user source materials, portraits, or voice DEV API v1 (Increment 4.29)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 3700e257e9c14196654f0881d860d23673331506 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftovers 「不以缺证据另名硬阻断」 and
「不因缺许可资料退回block」 are already complete and are not
officialized or re-qualified here. ADR 0001 already records the
standing project rule that unknown license facts default to
`allow_with_warning`, and that this default is not extended to
privacy, budget, or permission gates. Increment 3.32
LicenseExecutionAdmission officializes related 1C execution
bounds (a license gap must not auto-switch models; an HTTP 403
must not be relabeled as a license warning; a license-fact-only
change must not cancel a job, drop candidates, or trigger a
paid retry), and ADR 0231 explicitly does not re-state the
ADR 0001 `allow_with_warning` default as a new default. s1a
「不以缺证据另名硬阻断」 and s1c 「不因缺许可资料退回block」
are that same license-gap-is-warning-not-block bound: missing
license evidence or materials stay a warning, must not fall
back to block, and must not be smuggled through as a hard
block under another name. Officializing those sentences would
only wrap that already-official bound. Adjacent
「许可资料缺失归missing/unknown，不抛执行阻断」 is the same
bound and is also not taken.

This fills the missing component-interface contract for s1c
「归档/资产」 leftover 「用户源素材/肖像/voice不因本策略获共享权」.
Source: s1c row 「归档/资产」. I-033 officializes only that fees,
upload, and portrait consent cannot be exempted by a license
warning. I-053 `WARNING_DOES_NOT_EXEMPT` officializes only that
a license warning or subscription does not lift cloud fees or
YuE, portrait, or voice rights. Those bounds refuse using a
warning to *waive* an independent gate. This leftover is that
the 1C policy itself does not *grant* sharing rights over user
source materials, portraits, or voice. ADR 0229 packing /
session / omitted-history is not reopened, and no packing or
collection runtime is invented. Declared flags are labels only.

This increment does not re-qualify Increment 4.28, Increment
4.27, Increment 4.26, Increment 4.25, Increment 4.24, Increment
4.23, Increment 3.35, Increment 4.22, Increment 4.17, Increment
4.13, Increment 4.21, Increment 4.20, Increment 4.11, Increment
4.18, Increment 4.14, Increment 4.19, Increment 4.15, Increment
4.16, Increment 4.10, Increment 3.32, Increment 3.41, I-058,
I-053, I-001, I-010, or I-033 「不代表许可grant」.
「未实现策略的旧App标不支持，不能伪称当前App已执行」,
「也不是宣称所有Illustrious输出禁商用」, 「不能把warning当供应商鉴权」,
Increment 4.26 PolicyRebaseReceipt, 「不代表手机性能已验证」,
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
silently rewritten. I-010 stays partial; its remainingAcceptance
prefix is not rewritten, and complete OpenType shaping is not
claimed. I-033 「真实资金对账仍未打开」 and 「不代表许可grant」
stay listed.

## P1 — scope and non-claims

t170u, t169u, t155u, and t158u permit officializing this
already-planned leftover as a Linux/Web interface. They do not
authorize inventing a packing runtime, a secret-store, a
billing runtime, a quote/apply path, a paid API, a
CommercialUseContext evaluator, a typography runtime, a
training runtime, a store-terms runtime, or a real-device
qualification runtime, downloading production weights, opening
fund reconciliation, or claiming real-device, paid-API,
real-inference, or store-release acceptance. Typography,
FreeType, HarfBuzz, GSUB/GPOS, ligatures, bidi, SDF/MSDF,
stroke, blur, and shadows are not implemented in this slice.

`UserAssetSharingAdmission.admit()`:

- admits `userAssetSharing` only when the caller does not treat
  the 1C policy as granting sharing rights over user source
  materials, portraits, or voice (`sourceSharingGranted`,
  `portraitSharingGranted`, and `voiceSharingGranted` stay
  false, even when `policyInvoked` is true)
- an unknown kind is `USER_ASSET_SHARING_KIND_UNKNOWN`
- treating the policy as granting sharing rights over user
  source materials is `POLICY_DOES_NOT_GRANT_SOURCE_SHARING`
- treating the policy as granting sharing rights over portraits
  is `POLICY_DOES_NOT_GRANT_PORTRAIT_SHARING`
- treating the policy as granting sharing rights over voice is
  `POLICY_DOES_NOT_GRANT_VOICE_SHARING`

`licenseExecutionRequalified`, `oldAppPolicyRequalified`,
`i033ConsentExemptRequalified`, `i033GrantRequalified`,
`i053WarningExemptRequalified`, `packingClusterReopened`,
`paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`,
`affiliateRevenueAggregated`, `trainingRuntimeInvented`,
`realDeviceClaimed`, `realDeviceQualificationInvented`,
`fundReconciliationOpened`, `typographyRuntimeInvented`, and
`i010Requalified` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 and `edit_proposals` are not
merged. Production FTS/RAG is not opened.

## Evidence

`docs/implementation/evidence/i013-user-asset-sharing/`.
ADR 0313.
