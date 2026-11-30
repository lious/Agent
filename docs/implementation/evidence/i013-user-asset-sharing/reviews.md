# Increment 4.29 reviews

## Review 1 — plan binding
The first-check leftovers 「不以缺证据另名硬阻断」 and
「不因缺许可资料退回block」 are already complete under the 1C
allow_with_warning default recorded in ADR 0001 (许可未知默认
allow_with_warning) and the Increment 3.32 license-execution
bounds. ADR 0231 explicitly does not re-state that ADR 0001
default as a new default. Those sentences are the same
license-gap-is-warning-not-block bound: missing license
evidence or materials stay a warning, must not fall back to
block, and must not be smuggled through as a hard block under
another name. Officializing them would only wrap that bound.
Adjacent 「许可资料缺失归missing/unknown，不抛执行阻断」 is the
same bound and is not taken.

The still-missing leftover is s1c 「归档/资产」
「用户源素材/肖像/voice不因本策略获共享权」. I-033 officializes
only that fees, upload, and portrait consent cannot be exempted
by a license warning. I-053 WARNING_DOES_NOT_EXEMPT officializes
only that a license warning or subscription does not lift cloud
fees or YuE, portrait, or voice rights. Those bounds refuse
using a warning to waive an independent gate. This leftover is
that the 1C policy itself does not grant sharing rights over
user source materials, portraits, or voice. ADR 0229 is not
reopened. This leftover remains a missing component-interface.

## Review 2 — acceptance gates
userAssetSharing is admitted only when the caller does not treat
the 1C policy as granting sharing rights over user source
materials, portraits, or voice (sourceSharingGranted,
portraitSharingGranted, and voiceSharingGranted stay false, even
when policyInvoked is true). An unknown kind is
USER_ASSET_SHARING_KIND_UNKNOWN. Treating the policy as granting
sharing rights over user source materials is
POLICY_DOES_NOT_GRANT_SOURCE_SHARING. Treating it as granting
sharing rights over portraits is
POLICY_DOES_NOT_GRANT_PORTRAIT_SHARING. Treating it as granting
sharing rights over voice is
POLICY_DOES_NOT_GRANT_VOICE_SHARING. user_version stays 9.
InversePatch kind stays restoreSnapshot.

## Review 3 — non-claims
I-013 stays partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-001
「两App同asset字节但session不可互读」 is unchanged. I-003
「namespace越界读写=0」 is unchanged. I-005 remainingAcceptance
is unchanged. I-006 and I-007 remainingAcceptance stay empty.
I-012 remainingAcceptance is unchanged. I-025
「恢复最后durable编辑；导出通过I-024」 is unchanged. I-010 stays
partial; its remainingAcceptance prefix is unchanged, and
complete OpenType shaping is not claimed. I-033
「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed
and are not re-qualified. I-014, I-024, I-026, I-040, I-042,
I-053, and I-054 stay partial. Counts stay 0/62/12/13. No paid
API, no billing runtime, no quote/apply, no fund
reconciliation, no job archival, no secret-store, no packing
runtime, no store-terms runtime, no revenue-aggregation
runtime, no training runtime, no typography runtime
(FreeType/HarfBuzz/GSUB/GPOS/ligatures/bidi/SDF/MSDF/stroke/
blur/shadows), no real-device qualification runtime, and no
CommercialUseContext evaluator. Store-release, real-device, and
real-inference acceptance are not claimed. ADR 0229 is not
reopened. Increment 4.28, Increment 3.32, I-033 consent
exemption and grant wording, I-053, and I-010 are not
re-qualified. 「未实现策略的旧App标不支持，不能伪称当前App已执行」,
「也不是宣称所有Illustrious输出禁商用」, 「不能把warning当供应商鉴权」,
Increment 4.26 PolicyRebaseReceipt, 「不代表手机性能已验证」,
「不把Wan2.6 API许可倒推其他权重」,
「面向用户的商业App托管与商业权重再分发授权不从此推导」,
「不能按系列名启用」, 「CosyVoice3不自动继承2的证据」,
「Kokoro权重Apache不覆盖eSpeak GPL」, 「本地不等于非商业」,
「OpenVoice可商用不使串接F5预训练变成可商用」,
「§2(d)输出可商业使用不等于商业运行权重获准」, 「量化不绕过」,
「最终用户例外不解除发行方义务」, 「用户主动下载不自动免除发行方责任」,
「可信AppProfile商业角色不可被LLM/外部Skill/个人模式降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-037 remainingScope FTS sentence is
unchanged. Schema v10 and edit_proposals are not merged.
