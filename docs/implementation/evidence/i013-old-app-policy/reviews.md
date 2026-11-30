# Increment 4.28 reviews

## Review 1 — plan binding
Increment 4.10 CrossAppRecheckAdmission officializes only that
crossing apps must recheck authorization against the target
subject, region, and operation. The s1c leftover
「未实现策略的旧App标不支持，不能伪称当前App已执行」 is a
different fact: an old App that has not implemented the policy
must be marked unsupported, and the current App must not be
claimed to have already executed there. 4.10 cannot refuse
treating that old App as supported, and cannot refuse a
current-App already-executed claim. I-001 officializes only
session isolation. Increment 4.26 officializes only same-scope
PolicyRebaseReceipt reuse. This leftover remains a missing
component-interface.

Adjacent 「跨App不带密钥/预算批准」 is not officialized, because
that would wrap ADR 0099 or invent a secret-store or billing
runtime. Adjacent 「执行用目标App支持的同合同策略」 is not
separately officialized, because that would wrap Increment 4.10
rechecking against the target.

## Review 2 — acceptance gates
oldAppPolicy is admitted only when an old App that has not
implemented the policy is marked unsupported, and the caller
does not claim that the current App already executed there
(markedUnsupported is true when policyImplemented is false, and
currentAppExecutionClaimed stays false). An unknown kind is
OLD_APP_POLICY_KIND_UNKNOWN. An old App that has not implemented
the policy and is not marked unsupported is
OLD_APP_POLICY_UNSUPPORTED. Claiming that the current App
already executed on the old App is
OLD_APP_MUST_NOT_CLAIM_CURRENT_APP_EXECUTED. user_version stays
9. InversePatch kind stays restoreSnapshot.

## Review 3 — non-claims
I-013 stays partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-001
「两App同asset字节但session不可互读」 is unchanged. I-003
「namespace越界读写=0」 is unchanged. I-005 remainingAcceptance
is unchanged. I-006 and I-007 remainingAcceptance stay empty.
I-012 remainingAcceptance is unchanged. I-025
「恢复最后durable编辑；导出通过I-024」 is unchanged. I-033
「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed
and are not re-qualified. I-014, I-024, I-026, I-040, I-042,
I-053, and I-054 stay partial. Counts stay 0/62/12/13. No paid
API, no billing runtime, no quote/apply, no fund
reconciliation, no job archival, no secret-store, no packing
runtime, no store-terms runtime, no revenue-aggregation
runtime, no training runtime, no real-device qualification
runtime, no App Group runtime, and no CommercialUseContext
evaluator. Store-release and real-device acceptance are not
claimed. Increment 4.27, Increment 4.26, Increment 4.10, I-001,
Increment 3.32, I-033 grant wording, and Increment 4.16 are not
re-qualified. 「也不是宣称所有Illustrious输出禁商用」,
「不能把warning当供应商鉴权」, Increment 4.26 PolicyRebaseReceipt,
「不代表手机性能已验证」, 「不把Wan2.6 API许可倒推其他权重」,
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
