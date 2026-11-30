I-012 / s5b in-generation resource admission (Increment 3.99)
lives in `packages/studio_generation_resource_probe` as
`GenerationResourceAdmission`.

Long-running tasks write progress in the workspace outbox or
candidate table and must not mint a project revision or recopy
weights. In-progress candidates must not forge a ready Asset.
Planned shots may be Shot+Gap. Unfinished tasks record only
logicalId and stateAtFreeze, never a resumable remote token.
Export of unreadied sources is PENDING_MEDIA. Project save is
allowed and must disclose unfinished shots.

This directory does not host attach, a job-archival coordinator,
a generation runtime, or production weights. I-040, I-033, I-024
ExportService, Increment 2.50 packMode, the s5c PENDING_MEDIA
complete-archive sentence, Increment 3.97, and ADR 0098 are not
re-qualified. I-012 stays partial. Existing I-012
remainingAcceptance wording is not cleared.
