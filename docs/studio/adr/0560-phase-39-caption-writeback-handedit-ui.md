# ADR 0560 · Phase 39.02 ASR writeback merge + hand-edit cue label

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-39-caption-asr-reapply-locks-v1.md`
- Depends on: ADR 0559

## Context

`EditorAiWritebackController` refused any ASR cue that overlapped **any** existing caption, which blocked gap fills beside hand-edits. Cue ListTiles did not show `manualFields`, so the workbench did not surface which rows re-ASR must preserve.

## Decision

- Route ASR subtitle writeback through `CaptionAsrReapplyPlanner` in `appendNonOverlapping` mode. If no proposed cue can append, keep throwing `AI_WRITEBACK_MANUAL_CAPTION_PROTECTED` (overwrite / pure-overlap / id clash with nothing to write).
- Label hand-edited cues in the existing Plain captions list as `· hand-edited` (no new tab; no shell changes).

## Consequences

- Re-ASR can land in timeline gaps without rewriting locked cues.
- Formal I-010 acceptance remains open (real-device typography / frozen status).
- Optional LockedCue sample bridge (0561) still unused unless a caller needs it next.
