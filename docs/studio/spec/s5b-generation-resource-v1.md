# s5b in-generation resource DEV API v1 (Increment 3.99)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base b52769c1cecef5b02fcadaeabcdcaffacf96aea4 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the
already-written s5b 「生成中的资源」 rules. Source: s5b row
「生成中的资源」.

I-040 officializes only VideoGenerationProvider (Increment 2.57)
and GeneratedOutputAdmission (Increment 3.00). I-033 officializes
billing idempotency and unknown-no-blind-retry; project outbox
persistence is not opened. I-004 attach stays unopened. I-024
officializes ExportService smart-render and related refusals, not
this unreadied-source bound. I-013 officializes packMode manifests
(Increment 2.50) and later archive admissions; 「运行job归档固定rev
并报告pending」 remains unopened, and the s5c PENDING_MEDIA
complete-archive sentence is not taken here because it would
re-qualify Increment 2.50.

This increment does not invent attach, a job-archival coordinator,
a generation runtime, or a StoragePort runtime, and does not
download production weights. I-012, I-013, I-024, I-033, and I-040
stay partial and are not marked complete. Existing I-012
remainingAcceptance wording is not silently rewritten.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize inventing attach,
downloading production weights, opening a generation runtime, or
claiming real-device, paid-API, or store-release acceptance.

`GenerationResourceAdmission.admit()`:

- admits long-task progress only when it is written in the
  workspace outbox or candidate table, does not mint a project
  revision, does not recopy weights, and does not forge a ready
  Asset
- admits a planned shot expressed as Shot+Gap
- admits an unfinished-task archive description that records only
  logicalId and stateAtFreeze. A resumable remote token is refused.
  This does not invent an I-013 job-archival coordinator
- refuses 成片导出 of unreadied sources with `PENDING_MEDIA`
- admits a project save that discloses unfinished shots. The s5c
  PENDING_MEDIA complete-archive / packMode / sourceCompleteness
  sentence is not officialized here
- does not open I-004 attachArtifacts
- does not invent a pending enum
- does not reopen Increments 3.97, 3.19, 3.10, or 3.11, or
  ADR 0098 / `save_test.dart`
- does not write ProjectDocument. `user_version` stays 9.
  InversePatch kind stays `restoreSnapshot`

## P2 — errors

- `GENERATION_MUST_NOT_MINT_REVISION` — a long-running task mints
  a project revision
- `WEIGHTS_RECOPY_FORBIDDEN` — a long-running task recopies
  weights
- `CANDIDATE_NOT_READY_ASSET` — an in-progress candidate is
  presented as a ready Asset
- `RESUME_TOKEN_FORBIDDEN` — an unfinished-task archive
  description contains a resumable remote token
- `PENDING_MEDIA` — 成片导出 is claimed complete for unreadied
  sources
- `UNFINISHED_SHOTS_UNDISCLOSED` — a project save does not clearly
  show unfinished shots
- `ATTACH_NOT_OPENED` — attachArtifacts is requested
- `PENDING_ENUM_NOT_INVENTED` — a new pending enum is invented
- `GENERATION_RESOURCE_KIND_UNKNOWN` — the kind is not recognized

## P3 — tests

1. Long-task progress that stays in the outbox or candidate table
   is admitted; minting a revision, recopying weights, or forging
   a ready Asset is refused.
2. A planned Shot+Gap is admitted. An archive description with
   only logicalId and stateAtFreeze is admitted; a resume token is
   refused. Export of unreadied sources is `PENDING_MEDIA`. A
   project save that discloses unfinished shots is admitted;
   an undisclosed save is refused.
3. I-004 attach, a pending enum, I-013 job archival, Increment
   2.50 packMode, I-040 / I-033 / I-024 official suites, and
   Increments 3.97 / 3.19 / 3.10 / 3.11 stay closed. No generation
   runtime or production weights. `user_version` stays 9. Frozen
   Increment 3.97 suites are re-run and not rewritten.

## P4 — landing

I-012 remains partial and is not marked complete. Existing I-012
remainingAcceptance wording is not silently rewritten. I-005
remainingAcceptance is unchanged. I-006 and I-007 remainingAcceptance
stay empty. I-008 remainingAcceptance is unchanged. I-013, I-024,
I-033, and I-040 remain partial; job archival and attach stay
unopened. I-025, I-026, and I-038 remain partial. The I-037
remainingScope sentence 「签名包导入与 FTS 召回仍未打开」 is kept.
Counts stay 0/62/12/13.
