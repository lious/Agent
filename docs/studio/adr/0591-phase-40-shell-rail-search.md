# ADR 0591 — Mount workbench-rail-search on commercial DesktopWorkbenchShell

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Prior tip**: `e9ffa237073bde444366786d61100c336f60867f` (ADR 0590)
- **Closes honesty gap**: `workbench-rail-search` EditingBay-only / 本壳未挂载

## Why this gap

Phase 40 plan and `uiInteractionPolicy.editingBayRailSearchOnDesktopShell=false`
documented that EditingBay had `Key('workbench-rail-search')` while the
commercial `DesktopWorkbenchShell` did not. Media bin already had
`media-bin-search` and prefab browser had `prefab-search-field`, but the
unified rail-search key/contract was missing on the launch shell — a real
product surface gap (same class as ADR 0588 slip/slide), not a density mega.

Other candidates deferred:
- plan_tap 8 remaining titles are Text-only (no secondary controls) — no inflation
- Agent dense/mega suites already cover multi-turn writeback; EditAgent remains
  suggestion-only (no new caller for deeper contract this turn)
- I-023 cloud ceiling after ADR 0589; LockedCue still no caller (no 0561)
- OS cold reopen / Web encode / 真机 / store / paid remain non-cloud or blocked

## Decision

1. Add `railQuery` / `setRailQuery` / `railMatchingMedia` / `railMatchingClips`
   on `DesktopWorkbenchSession` (UI chrome; **not** project JSON).
2. Mount `Key('workbench-rail-search')` at the top of commercial `_MediaPane`
   with a results strip (`workbench-rail-search-results`, hit keys, empty state).
3. AND-filter `MediaBinPanel` rows by `session.railQuery` when set.
4. Commercial UI tests with real enterText / match / miss / select / clear asserts.
5. Flip `editingBayRailSearchOnDesktopShell` to true; keep all formal
   acceptancePolicy flags false.

## Verified

| Suite | Result |
| --- | --- |
| `commercial_shell_rail_search_ui_test.dart` | **6/6** |
| Key present | `Key(workbench-rail-search)` on DesktopWorkbenchShell |

## Not claimed

I-010 / I-023 / 真机 / store / paid / Web encode / XD formal / OS cold reopen.

## Consequences

Honesty notes that said rail-search was shell-absent are obsolete. Remaining
launch blockers are device/store/paid/encode/formal acceptance — not this key.
