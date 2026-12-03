# ADR 0395 — Text-Based Editing: Word-Delete Ripple Engine (6.02)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 6.02
- Source replay: `a94227e0ced8af35ccef1a0933fff53b2034be9a` (`@字幕导出` / `/workspace/studio-p6-text-edit`)

## Context

Phase 6 plans text-based editing so creators can delete spoken words and have the
timeline ripple accordingly. This slice lands only the **core engine** inside
`packages/studio_document` (Web-safe, zero `dart:io`). It is not yet wired into
the default workbench UI.

## Decision

1. Add `TextBasedEditEngine.deleteWords` with `WordLevelCaptionBinding` /
   `WordDeletionSpec`, merge adjacent/overlapping ranges into ripple-delete
   intervals, remap leftover word/cue timestamps, and restore a canonical
   `contentHash` (JCS) on undo.
2. Missing or wordless captions degrade with stable codes
   (`TEXT_EDIT_NO_CAPTIONS`, `TEXT_EDIT_EMPTY_CAPTIONS`,
   `TEXT_EDIT_NO_WORD_TIMESTAMPS`) and **never invent ASR or guess word timings**.
3. Isolate replay onto `feat/studio-foundation-20261125` without modifying the
   teammate source clone; keep Author/Committer as
   `Grok Bot <grok-bot@example.invalid>`.

## Consequences

- Engine tests cover happy path, merge/ripple, undo hash restore, and honest
  no-caption degradation (18 new cases; package suite 595).
- Default workbench UI integration remains a later Increment.
- Redlines (`LICENSE.core`, SQLite v9, ledger `0/62/12/13`, XD `0/8/1/1`, frozen
  tests) stay untouched.

## Verification (parent, Asia/Shanghai)

Recorded before push: `dart analyze packages/studio_document` 0 issues;
`dart test packages/studio_document` 595/595; `flutter analyze` editor/demo/web
0; Python guards 46/46; Web/Linux debug builds exit 0; source clone HEAD
unchanged; replayed files byte-identical to `a94227e`.
