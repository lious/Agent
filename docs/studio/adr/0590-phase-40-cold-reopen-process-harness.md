# ADR 0590 — Cold reopen cloud process harness (honest ≠ OS relaunch)

- **Status**: Accepted (cloud harness only; cold OS reopen still open)
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Prior tip**: `e5f68dae1eb04c6d36b6a079e06b45e332d5384c` (ADR 0589)
- **Label**: `covered_cloud_process_reopen`

## Decision

1. Inventory existing reopen / restore / round-trip harnesses (see
   `docs/implementation/evidence/cold-reopen-process-harness/inventory.md`).
2. Add a directed harness that simulates a process boundary: serialize
   `DesktopWorkbenchSession` to disk JSON, dispose it, and restore it in a
   **separate `flutter test` OS process** fresh session.
3. Assert timeline clips including slip-relevant `sourceInUs` and slide
   timing, selection, track mute, media types video/audio/image/prefab,
   markers, keyframes, playhead, in/out marks.
4. Undo policy: project JSON carries no history; `restoreProjectJson` clears
   undo/redo. Documented as intentional.
5. Corrupt paths: missing required keys, wrong types, negative start/source/
   in-point/marker, zero duration, duplicate clip id, invalid enum names,
   truncated JSON → refused; existing state unchanged.
6. Add `acceptancePolicy.markColdReopenComplete=false`. GAP-reopen-not-cold
   stays `documented_gap`.

## Cloud proved

| Suite | Result |
| --- | --- |
| `commercial_cold_reopen_process_harness_test.dart` | 4/4 (incl. separate-process spawn) |
| `process_reopen_probe_child_test.dart` (child) | 2/2 when driven; skipped standalone |
| `packages/studio_editor_ui/test/commercial` | 3480 passed, 3 skipped |

## Not claimed

- OS-level cold start / desktop app relaunch
- 真机, I-010, I-023, store, paid, Web encode, XD formal

## Consequences

Cloud process-boundary reopen coverage is deeper (full project state + corrupt
refusal) but the product gap "reopen ≠ cold OS/app relaunch" remains open.
