# ADR 0424 — Caption compliance QA and non-destructive autofix

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 11.04 / @字幕导出

## Context

Batch caption delivery needed industry-style QA (Netflix / YouTube / vertical
short-form) and a non-destructive autofix that never rewrites user-edited
cues, without importing `dart:io` into `packages/studio_document`.

## Decision

1. **`CaptionQaPreset`** supplies three conservative rule sets (Netflix,
   YouTube, vertical short-form).
2. **`CaptionQaEngine`** emits a graded `error` / `warning` violation list
   with affected caption IDs and a canonical hash.
3. **`CaptionAutoFixer`** non-destructively repairs timing overlaps, too-short
   gaps, and over-long CJK/Latin lines; it skips and counts `userEdited`
   cues, and round-trips as canonical JSON.

## Consequences

- `packages/studio_document/lib/` stays zero `dart:io`.
- Does not claim official platform certification or a rewrite of already
  hand-edited captions.
