# ADR 0432 — Project snapshot diff and crash recovery planner

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 13.04 / @字幕导出

## Context

Phase 13 needed a Web-safe document engine for comparing offline project
snapshots and planning crash recovery from an autosave journal — without
importing `dart:io` into `packages/studio_document`, without fabricating
missing snapshots, and without rewriting the frozen document or
persistence tests.

## Decision

1. **`ProjectSnapshotRecord`** is an immutable, hashed snapshot of five
   domains: clips, captions, markers, tracks, and metadata. Entities are
   stored in deterministic id order. The record exposes canonical JSON,
   a `contentHash` / `canonicalHash`, and `verify()` that rejects a
   tampered hash. Illegal identities, ranges, and duplicate ids inside a
   domain throw stable `SNAPSHOT_*` codes.
2. **`ProjectSnapshotDiffEngine`** builds a deterministic structured
   `ProjectSnapshotDiff` from a base record to a target. The report lists
   added, removed, and modified entities (with field-level before/after
   changes), affected ids, and per-domain plus overall stats. Identical
   snapshots produce a zero-diff report. The report has a canonical JSON
   round-trip and a stable canonical hash.
3. **`CrashRecoveryPlanner`** inspects structured maps and raw JSON
   journal entries with the same classification rules (`valid`,
   `truncated`, `corrupted`) and reason codes such as
   `JOURNAL_TRUNCATED_JSON`, `JOURNAL_CORRUPTED_HASH`, and
   `JOURNAL_CORRUPTED_SEQUENCE`. It selects the latest valid recovery
   point by sequence, then `savedAtMs`, then entry id.
4. **Non-destructive plans.** Every `CrashRecoveryPlan` starts by
   preserving the current dirty state on an independent backup branch
   (`preserveDirtyStateToBackupBranch`). When a recovery point exists,
   the remaining steps restore it and verify the restored `contentHash`.
   A dirty-to-recovery diff is attached only when content actually
   changed. If no valid point exists, the outcome is
   `unrecoverableCreateSafeState`: the dirty state is still backed up,
   and a new safe project state must be created — no snapshot is
   invented. Plans and steps carry bilingual (zh/en) summaries and have
   a canonical JSON round-trip plus canonical hash. Schema id is
   `studio.projectSnapshot.v1`.

## Consequences

- `packages/studio_document/lib/` stays zero `dart:io`.
- This is a document-layer planner. It does not persist the journal
  itself, and it is not yet wired into the default workbench chrome.
