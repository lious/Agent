# ADR 0293 — Official s5b in-generation resources must not mint a revision, forge a ready Asset, or recopy weights (I-012 leftover)

Status: accepted Increment 3.99 plan plus DEV-PURE admission implementation.
Base `b52769c1cecef5b02fcadaeabcdcaffacf96aea4` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s5b in-generation resource DEV API v1](../studio/spec/s5b-generation-resource-v1.md).

s5b already writes that long video, music, and analysis tasks write
their own progress in the workspace outbox or candidate table and
must not mint a project revision or recopy weights; that
in-progress candidates must not forge a ready Asset; that planned
shots may be Shot+Gap; that unfinished tasks record only logicalId
and stateAtFreeze in the archive description, never a resumable
remote token; that export of unreadied sources is PENDING_MEDIA;
and that project save is allowed and must clearly show unfinished
shots. I-040, I-033, I-004 attach, I-024 ExportService, and I-013
packMode / job archival do not already complete that row. This
increment fills that missing admission contract and does not
invent attach, a job-archival coordinator, a generation runtime,
or a pending enum, and does not re-qualify Increment 2.50 or the
s5c PENDING_MEDIA complete-archive sentence.

## Decision

1. Admit long-task progress only when it is written in the
   workspace outbox or candidate table and does not mint a
   revision, recopy weights, or forge a ready Asset.
2. Admit a planned Shot+Gap. Admit an unfinished-task archive
   description that records only logicalId and stateAtFreeze. A
   resumable remote token is `RESUME_TOKEN_FORBIDDEN`.
3. 成片导出 of unreadied sources is `PENDING_MEDIA`. Admit a
   project save that discloses unfinished shots. Do not
   officialize the s5c complete-archive sentence or Increment
   2.50 packMode / sourceCompleteness. Do not open I-004 attach.
4. Do not reopen Increments 3.97, 3.19, 3.10, or 3.11, or
   ADR 0098. I-012, I-013, I-024, I-033, and I-040 remain partial.
   Existing I-012 remainingAcceptance wording is not silently
   rewritten. `user_version` stays 9. InversePatch kind stays
   `restoreSnapshot`.

## Consequences

A later official I-004 or I-013 slice may open attach or job
archival after those surfaces are officially opened and the user
consents. This increment does not open them, download production
weights, or mark I-012 complete.
