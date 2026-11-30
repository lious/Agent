# Increment 4.41 reviews

## Review 1 — plan binding
The first-check leftover
「构建完整性仍固定sourceRevision、文件SHA256与依赖SBOM」
is already complete under s1c 「不覆盖」 (模型签名/hash完整性
still wait/block and is not relaxed by the 1C license-gap
default), Increment 3.35 MODEL_NAME_NOT_HASH (a model name
must not replace a file hash, so the file SHA256 pin
stays), and Increment 4.17 SharedObligationAdmission
(declared SBOM / rights verification, which is the
dependency-SBOM pin). Officializing “build integrity still
pins sourceRevision, file SHA256, and dependency SBOM”
would only wrap those already-official “independent
integrity, hash, and SBOM gates still apply; the 1C
license-gap default does not exempt them” bounds, and
would invent a packing or build runtime. Same-paragraph
「许可条款/主体/地域/有效期缺口记风险清单，不再因未审定商业许可禁止项目执行/打包」
is the 1C allow_with_warning default and is not taken.
「带风险产物不能标“已获授权/已通过商店审核”」 is a separate
leftover and is not officialized here. Previously
officialized leftovers from 4.10–4.40 are not officialized
again.

The still-missing leftover is the s1a comment
「下载/submit/发行/归档/输出均记录事实+执行决定」. Same-comment
「不能把warning当供应商鉴权」 is already complete under the
Increment 4.27 wrap and is not officialized again.
Increment 4.40 officializes only that fact assessment,
policy version, execution decision, warnings, non-license
gates, and job/plan/revision must remain separate event
kinds and must not be collapsed into one record. That
bound is not this operation-level interface: download,
submit, release, archive, and output operations must
record both license facts and the execution decision, and
must not omit either. Existing 8D evidence records are
reused. I-013 job archival and a packing runtime are not
invented. A CommercialUseContext evaluator is not
invented. This leftover remains a missing
component-interface.

## Review 2 — acceptance gates
operationFactDecisionRecording is admitted only when a
download, submit, release, archive, or output operation
does not omit the facts or the execution decision
(factsOrDecisionOmitted stays false). An unknown kind is
OPERATION_FACT_DECISION_KIND_UNKNOWN. Omitting the facts
or the execution decision on those operations is
OPERATION_MUST_RECORD_FACTS_AND_DECISION. user_version
stays 9. InversePatch kind stays restoreSnapshot.

## Review 3 — non-claims
I-013 stays partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-001
「两App同asset字节但session不可互读」 is unchanged. I-003
「namespace越界读写=0」 is unchanged. I-005 remainingAcceptance
is unchanged. I-006 and I-007 remainingAcceptance stay empty.
I-012 remainingAcceptance is unchanged. I-025 remainingAcceptance
stays exactly 「恢复最后durable编辑；导出通过I-024。」. I-010
stays partial after C.5; its remainingAcceptance prefix is
unchanged, and complete OpenType shaping, lossless arbitrary
ASS round-trip, real-device, or bit-identical GPU acceptance
is not claimed. I-055 and I-061 stay planned. I-033
「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed
and are not re-qualified. I-014, I-024, I-026, I-040, I-042,
I-053, and I-054 stay partial. Counts stay 0/62/12/13. No paid
API, no billing runtime, no quote/apply, no fund
reconciliation, no job archival, no secret-store, no packing
runtime, no store-terms runtime, no revenue-aggregation
runtime, no training runtime, no typography runtime
(FreeType/HarfBuzz/FriBidi/GSUB/GPOS/ligatures/bidi/SDF/MSDF/
stroke/blur/shadows), no capability catalog runtime, no
second-account runtime, no alternate-endpoint runtime, no
auth-bypass runtime, no real-device qualification runtime,
and no CommercialUseContext evaluator. Store-release,
real-device, screen-reader, and real-inference acceptance
are not claimed. FoundationApp is not rewritten into a
four-zone product UI. Schema v10 and edit_proposals are not
merged. ADR 0229 is not reopened. Increment 4.40, Increment
4.39, Increment 4.38, Increment 4.37, Increment 4.36,
Increment 4.35, Increment 4.34, Increment 4.33, Increment
4.32, Increment 4.31, Increment 4.30, Increment 4.17,
Increment 3.35, Increment 3.22, I-058, I-033, I-010, and
C.5 typography are not re-qualified. Cross-device v1.6 is
left intact; v1.7 and v1.8 are not started.
「构建完整性仍固定sourceRevision、文件SHA256与依赖SBOM」,
「分别记事件」,
「第三方转换包另验」,
「肖像/声音/隐私撤销仍即时失效/阻断」,
「不继承工具仓许可」,
「不能把warning当供应商鉴权」,
and already-landed sentences from Increments 4.10–4.40 are not
officialized again. I-037 remainingScope FTS sentence is
unchanged.
