# s1c fact, policy, decision, warning, gate, and job events must remain separate DEV API v1 (Increment 4.40)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base e02efedcd5b0c7fd8879f27189988cd220bdc8b9 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「第三方转换包另验」 is already complete
and is not officialized or re-qualified here. Increment 4.17
`SharedObligationAdmission` already requires declared SBOM /
rights verification for itemized kinds including `weights`,
and each must retain its own license. A third-party
conversion package is a separate artifact and must be
verified on its own; the official Qwen3 / Whisper / SAM2.1 /
BiRefNet Apache or MIT license does not automatically cover
it. Increment 4.23 `PRIOR_VERSION_EVIDENCE_NOT_INHERITED`
already refuses automatically inheriting license evidence.
Increment 3.35 `UPSTREAM_CONDITIONS_WASHED` already refuses
letting a quantize, LoRA, merge, or rename drop upstream
conditions, so a conversion cannot wash those conditions
or stand in for a separate verification. Officializing
“verify a third-party conversion package separately” would
only wrap those already-official itemized-verification,
non-inheritance, and upstream-conditions bounds. Same-row
「许可E不证明qwen_image_edit_2511_q6p iPhone离线已跑，也不证明所有语义提示/追踪模式支持」
was already recorded as complete under I-058
`FIXTURES_UNQUALIFIED` in Increment 4.26 and is not taken.

This fills the missing component-interface contract for s1c
「事实评估、策略版本、执行决定、warnings、非许可门禁、job/plan/revision分别记事件」.
Source: s1c 审计/依赖 row. Increment 3.22
AuditJournalAdmission officializes only that an optional
audit journal is CommandArchive metadata only, must not be
replayed on import, must not execute an old undo as-is, and
a new project's undo stack starts empty. Increment 4.39
officializes only that portrait, voice, or privacy
revocation still takes effect immediately. Increment 3.32
officializes only that a license-fact-only change must not
cancel a running job, drop candidates, or trigger a paid
retry. None of those bounds admits or refuses collapsing
fact-assessment, policy-version, execution-decision,
warning, non-license-gate, and job/plan/revision records
into a single event. Adjacent s1a
「下载/submit/发行/归档/输出均记录事实+执行决定」 is a
separate leftover and is not officialized here; its
trailing 「不能把warning当供应商鉴权」 is already complete
under the Increment 4.27 wrap. Same-row
「不回写grantRef/verified」 and 「晚到/账单继续原流程」
were already recorded as wraps in Increment 4.39 and are
not taken. I-013 job archival is not invented. This is
not a packing, secret-store, or billing runtime and is
not a `CommercialUseContext` evaluator.

The official entry is
`packages/studio_audit_event_separation_probe/lib/audit_event_separation_admission.dart`.
`auditEventSeparation` is admitted only when those event
kinds are not collapsed (`auditEventsCollapsed=false`). An
unknown kind is `AUDIT_EVENT_SEPARATION_KIND_UNKNOWN`.
Collapsing those event kinds is
`AUDIT_EVENTS_MUST_REMAIN_SEPARATE`. This is not a
re-qualification of Increment 4.39
ConsentRevocationAdmission, Increment 4.38
PersonalOutputRightAdmission, Increment 4.37
LamaTemporalAdmission, Increment 4.36
WeightLicenseScopeAdmission, Increment 4.35
VariantCapabilityAdmission, Increment 4.34
LeaderboardLicenseAdmission, Increment 4.33
UnknownFailureAdmission, Increment 4.32
LicenseFactsEpochAdmission, Increment 4.31
UnknownExtensionAdmission, Increment 4.30 workbench
chrome and semantic-tree contracts, Increment 3.22,
Increment 3.32, Increment 4.17, Increment 4.23,
Increment 3.35, I-010 / C.5 typography, or I-033
「不代表许可grant」. A typography runtime, packing
runtime, secret-store, billing runtime, paid API,
job-archival runtime, second-account runtime,
alternate-endpoint runtime, auth-bypass runtime, and
CommercialUseContext evaluator are not invented. I-013
stays partial. I-010 stays partial after C.5. Complete
OpenType shaping is not claimed. I-033
「真实资金对账仍未打开」 is not cleared. Schema v10 and
`edit_proposals` are not merged. Project `user_version`
stays 9. InversePatch kind stays `restoreSnapshot`.
FoundationApp is not rewritten into a four-zone product
UI. Cross-device v1.6 is left intact; v1.7 and v1.8 are
not started.
