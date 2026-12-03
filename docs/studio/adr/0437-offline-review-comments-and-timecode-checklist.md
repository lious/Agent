# ADR 0437 — Offline review comments and timecode checklist exports

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 14.04 / @字幕导出

## Context

Phase 14 needed a Web-safe, offline document model for Frame.io-style
review comments: threads anchored to a timeline point or range, optional
on-picture annotations, status workflow, and deterministic checklist
exports — without importing `dart:io` into `packages/studio_document`,
and without claiming a live collaboration or cloud review service.

## Decision

1. **`ReviewCommentItem`** / **`ReviewCommentThread`** record an
   immutable note (or reply) with a point or closed-range timecode
   anchor. Optional `NormalizedAnnotationPoint` coordinates must be
   finite and in `[0, 1]`. Threads keep ordered replies and a status
   history. Duplicate comment ids, negative times, and reversed ranges
   throw stable `ReviewCommentsCodes`.
2. **`ReviewCommentStatus`** is `open` / `inProgress` / `resolved` /
   `wontFix`. `open` and `inProgress` are unresolved; `resolved` and
   `wontFix` are closed. Legal transitions (including reopen) are
   recorded on the thread.
3. **`ReviewChecklistManager`** is an immutable store. It filters by
   status, author (root or reply), and overlapping time range, always
   returning canonical order (`startMs` → `endMs` → `createdAtMs` →
   `threadId`). Stats cover per-status and per-author unresolved
   counts. Deterministic exports are Markdown (checklist with
   checkboxes and replies), RFC 4180 CSV (one row per thread, escaped
   commas / quotes / newlines), and CMX 3600 style EDL marker text
   (`TITLE:`, `FCM: NON-DROP FRAME`, point and range timecodes).
   Documents, stats, and threads have canonical JSON round-trips and a
   canonical hash. Schema id is `studio.reviewComments.v1`.

## Consequences

- `packages/studio_document/lib/` stays zero `dart:io`.
- This is a document-layer planner and exporter. It does not persist a
  review journal itself, does not provide multi-user realtime sync, and
  is not yet wired into the default workbench chrome.
