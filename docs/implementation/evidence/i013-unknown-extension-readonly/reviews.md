# Increment 4.31 reviews

## Review 1 — plan binding
The first-check leftovers 「不要求逐次上传凭证或额外风险勾选才能继续」
and 「默认不是隐性needsReview排队」 are already complete under
the 1C allow_with_warning default recorded in ADR 0001 and
I-058 WARNING_IS_NOT_HARD_BLOCK. The 1C default already means
a license gap is a warning, not a block, wait, or hidden
queue, and the user may continue. I-058 already refuses
treating a commercial-license warning as a hard block.
Requiring a credential upload or an extra risk checkbox before
continuing, or silently queueing the user into needsReview,
would convert that warning into a hard block or wait.
Officializing those sentences would only wrap that
warning-is-not-a-hard-block bound. Adjacent
「按钮仅因非许可硬门禁置灰，明确列独立原因」 is the same bound
applied to button enablement and is not taken. Adjacent
「同时显示“许可：受限/缺证据”和“本项目：允许执行（有许可风险，非已获授权）”」
is not officialized, because that would wrap I-033
「不代表许可grant」 plus the 1C allow_with_warning display of
risk. 「不以缺证据另名硬阻断」, 「不因缺许可资料退回block」,
and 「用户源素材/肖像/voice不因本策略获共享权」 are not
officialized again.

The still-missing leftover is s1a comment
「旧端未知时只读呈现」. Increment 4.28 officializes only that
an old App that has not implemented the license-execution
policy must be marked unsupported and must not be claimed as
already executed by the current App. That is a
policy-implementation bound, not this unknown-extension
presentation bound. Adjacent
「不向additionalProperties:false对象塞新字段」 is not
officialized, because that would wrap existing
additionalProperties:false schema validation. Adjacent
「授权私密证明不进入可移植工程包」 is not officialized, because
that would wrap ADR 0099. Project 2.0.0 root schema is not
changed. Schema v10 and edit_proposals are not merged.
Increment 4.30 workbench chrome and semantic-tree contracts
are left intact and are not re-qualified. This leftover
remains a missing component-interface.

## Review 2 — acceptance gates
unknownExtensionReadOnly is admitted only when an unrecognized
extension is not treated as writable (readOnly is true when
extensionRecognized is false). An unknown kind is
UNKNOWN_EXTENSION_KIND_UNKNOWN. Treating an unrecognized
extension as writable is UNKNOWN_EXTENSION_MUST_BE_READ_ONLY.
user_version stays 9. InversePatch kind stays restoreSnapshot.

## Review 3 — non-claims
I-013 stays partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-001
「两App同asset字节但session不可互读」 is unchanged. I-003
「namespace越界读写=0」 is unchanged. I-005 remainingAcceptance
is unchanged. I-006 and I-007 remainingAcceptance stay empty.
I-012 remainingAcceptance is unchanged. I-025 remainingAcceptance
stays exactly 「恢复最后durable编辑；导出通过I-024。」. I-010
stays partial; its remainingAcceptance prefix is unchanged, and
complete OpenType shaping is not claimed. I-055 and I-061 stay
planned. I-033 「真实资金对账仍未打开」 and 「不代表许可grant」
stay listed and are not re-qualified. I-014, I-024, I-026,
I-040, I-042, I-053, and I-054 stay partial. Counts stay
0/62/12/13. No paid API, no billing runtime, no quote/apply,
no fund reconciliation, no job archival, no secret-store, no
packing runtime, no store-terms runtime, no revenue-aggregation
runtime, no training runtime, no typography runtime
(FreeType/HarfBuzz/GSUB/GPOS/ligatures/bidi/SDF/MSDF/stroke/
blur/shadows), no real-device qualification runtime, and no
CommercialUseContext evaluator. Store-release, real-device,
screen-reader, and real-inference acceptance are not claimed.
FoundationApp is not rewritten into a four-zone product UI.
Schema v10 and edit_proposals are not merged. ADR 0229 is not
reopened. Increment 4.30, Increment 4.29, Increment 4.28,
Increment 3.32, I-058, I-033 grant wording, and I-010 are not
re-qualified. 「不要求逐次上传凭证或额外风险勾选才能继续」,
「默认不是隐性needsReview排队」, 「不以缺证据另名硬阻断」,
「不因缺许可资料退回block」, 「用户源素材/肖像/voice不因本策略获共享权」,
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
「可信AppProfile商业角色不可被LLM/外部Skill/个人模式降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-037 remainingScope FTS sentence is
unchanged.
