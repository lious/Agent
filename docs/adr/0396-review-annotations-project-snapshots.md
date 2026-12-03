# ADR 0396 — Review Annotations & Project Snapshot Diff / Rollback (6.06)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 6.06
- Source replay: `178c3e226a673a2195955f796f42f8b9b8f4a548` (`@跨端` / `/workspace/studio-p6-review-snapshots`)

## Context

Creators need frame-accurate review notes and lightweight project version
compare/rollback without claiming full media-pack archival. This slice lands a
**core engine** in `packages/studio_interchange` only (Web-safe, zero `dart:io`,
zero third-party deps). Default workbench UI wiring remains later.

## Decision

1. `ReviewAnnotationStore`: timecode-anchored notes (`InterchangeTime` /
   `FrameRate` / SMPTE), open/resolved state, SHA-256 attachment hash checks,
   sorted/filterable immutable views, deterministic JSON + Markdown checklist
   round-trips.
2. `ProjectSnapshotManager`: immutable lightweight snapshots, canonical
   structured Diff (tracks/clips/transitions/gaps/markers/timeline fields /
   recursive `proConfig` key paths), one-click rollback of timeline + pro
   config, and an honest `requiresMediaRelink` boundary for external media.
3. Isolate-replay onto `feat/studio-foundation-20261125` without modifying the
   teammate source clone.

## Consequences

- Engine suite grows interchange tests to 68 (baseline 48 + 20 new).
- Rollback restores document structure/config; **external media may still need
  Offline Relink** — never implied as a full media archive restore.
- Redlines and ledger counts stay untouched.

## Verification (parent, Asia/Shanghai)

`dart analyze packages/studio_interchange` 0 issues; `dart test` 68/68; files
byte-identical to source commit; source clone HEAD unchanged.
