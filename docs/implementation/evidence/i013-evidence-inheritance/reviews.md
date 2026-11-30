# Increment 4.23 reviews

## Review 1 — plan binding
Increment 3.35 LicenseProvenanceAdmission already refuses
substituting a model name for a file hash
(MODEL_NAME_NOT_HASH). That is an identity bound. s1b
「CosyVoice3不自动继承2的证据」 is a lineage bound: even when
both versions are pinned by file hash, license evidence for
version 2 does not automatically cover version 3. Officializing
this sentence would not only wrap that 3.35 code. A caller
could use real hashes and still treat prior-version evidence as
inherited. SkyReels 「不能按系列名启用」 is not officialized
here and should be first-checked later against
MODEL_NAME_NOT_HASH. Illustrious 「派生版本逐个核验」 is the
same lineage class and is covered by this admission.

This admission does not evaluate CosyVoice or Illustrious
licenses, and does not invent a model-pack, training, or
generation runtime.

## Review 2 — acceptance gates
evidenceInheritance is admitted only when the caller does not
treat a prior version's license evidence as automatically
covering a later or derived version
(priorVersionEvidenceInherited stays false, even when
pinnedByHash is true). An unknown kind is
EVIDENCE_INHERITANCE_KIND_UNKNOWN. Treating prior-version
evidence as automatically inherited is
PRIOR_VERSION_EVIDENCE_NOT_INHERITED. user_version stays 9.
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
Increment 3.35, Increment 4.22, Increment 4.17, Increment 4.13,
Increment 4.21, Increment 4.20, Increment 4.11, Increment 4.18,
Increment 4.14, Increment 4.19, Increment 4.15, Increment 4.16,
and I-033 grant wording are not re-qualified.
「Kokoro权重Apache不覆盖eSpeak GPL」, 「本地不等于非商业」,
「OpenVoice可商用不使串接F5预训练变成可商用」,
「§2(d)输出可商业使用不等于商业运行权重获准」, 「量化不绕过」,
「最终用户例外不解除发行方义务」, 「用户主动下载不自动免除发行方责任」,
「可信AppProfile商业角色不可被LLM/外部Skill/个人模式降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-037 remainingScope FTS sentence is
unchanged.
