# Increment 4.22 reviews

## Review 1 — plan binding
The first-check leftover 「Kokoro权重Apache不覆盖eSpeak GPL」
is already complete under Increment 4.17
SharedObligationAdmission: weights and phonemizer are separate
itemized kinds, and each must retain its own license. Admitting
Kokoro weights does not admit eSpeak, and the phonemizer
admission must retain the phonemizer's license, not the
weights' Apache license. Officializing that sentence would only
wrap that 4.17 code. The same row's itemized voice-rights /
dependency sentence is the same bound and is not taken. The
GPL closed-source distribution sentence is not taken, because
that would re-qualify Increment 4.16 or invent a store-terms
or packing runtime.

Increment 4.13 already refuses treating free acquisition as
automatically non-commercial. s1b 「本地不等于非商业」 is a
different fact: a local or on-device run is not automatically
non-commercial. 4.13 does not admit or refuse that locality
implication. Same-row code-vs-checkpoint and per-voice Piper
sentences are not officialized, because those would wrap
Increment 4.17.

## Review 2 — acceptance gates
localNoncommercial is admitted only when the caller does not
treat a local or on-device run as automatically non-commercial
(localTreatedAsNonCommercial stays false, even when
runsLocally is true). An unknown kind is
LOCAL_NONCOMMERCIAL_KIND_UNKNOWN. Treating a local or
on-device run as automatically non-commercial is
LOCAL_DOES_NOT_MEAN_NONCOMMERCIAL. user_version stays 9.
InversePatch kind stays restoreSnapshot.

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
API, no billing runtime, no quote/apply, no job archival, no
secret-store, no packing runtime, no store-terms runtime, no
revenue-aggregation runtime, no training runtime, and no
CommercialUseContext evaluator. Store-release is not claimed.
Increment 4.17, Increment 4.13, Increment 4.21, Increment 4.20,
Increment 4.11, Increment 3.35, Increment 4.18, Increment 4.14,
Increment 4.19, Increment 4.15, Increment 4.16, and I-033 grant
wording are not re-qualified. 「OpenVoice可商用不使串接F5预训练变成可商用」,
「§2(d)输出可商业使用不等于商业运行权重获准」, 「量化不绕过」,
「最终用户例外不解除发行方义务」, 「用户主动下载不自动免除发行方责任」,
「可信AppProfile商业角色不可被LLM/外部Skill/个人模式降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-037 remainingScope FTS sentence is
unchanged.
