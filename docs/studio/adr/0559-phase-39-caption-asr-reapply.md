# ADR 0559 · Phase 39.01 Caption ASR re-apply merge contract

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-39-caption-asr-reapply-locks-v1.md`

## Context

I-010 already has format goldens, ASS loss warnings, `CAPTION_OVERLAP`, `AssFontLayoutPolicy`, cue `manualFields`, and `SetCaptions(automatic: true)`. I-046 can skip sample-domain `LockedCue` windows when building a **proposal**, but nothing in `studio_document` turned “existing store + automatic cues” into a merge that is safe to feed back through `SetCaptions(automatic: true)`.

## Decision

Add web-safe `CaptionAsrReapplyPlanner` (`studio.captionAsrReapply.v1`) in `packages/studio_document/lib/src/caption_asr_reapply.dart`:

- Lock = non-empty `manualFields` (aligned with automatic omit/change refusal in `edit_algebra`).
- Modes: `replaceUnlocked` (default re-ASR) and `appendNonOverlapping` (writeback-friendly).
- Overlapping proposed vs locked/existing → skip with coverage notes; do not rewrite hand-edit text/timing.
- Failure (`proposedSelfOverlap` / store constructor errors) → `ok=false`, `merged=null`; `toSetCaptions()` throws `CAPTION_ASR_REAPPLY_FAILED`.

## Consequences

- Callers can prove “re-ASR does not overwrite hand-edited cues” with unit tests without claiming formal I-010 pass or real-device typography.
- Writeback / LockedCue sample bridge remain follow-on increments (0560 / 0561).
- I-010 stays `planned`.
