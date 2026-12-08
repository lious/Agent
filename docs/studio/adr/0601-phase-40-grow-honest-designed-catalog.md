# ADR 0601 — Grow honest designed catalog + cover (v3)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `2e967cf8` (ADR 0600)
- **Owner bars**: t421u + t422u + t423u (floor **10000**/platform)
- **Counting**: **v3** (no raw enum/Key inflation)

## Decision

1. Mine **real distinct product behaviors** not yet catalogued, each with a one-line qualitative reason:
   - `EditOperation` subclasses (distinct applyEdit branches)
   - workbench session public ops
   - `DesktopShortcutId` / `StudioFeatureEntry` (distinct UI→work paths — curated product surfaces, not Key scrapes)
   - planner/request/engine/store product types
   - document validate/apply/resolve APIs
   - action-like store/media/assets APIs
2. Add Linux distinct tests covering new + previously uncovered IDs.
3. Keep enums/literal Key scrapes in `candidatesMine` only.
4. `densityBarMet=false` until covered≥10000 under v3.
5. If designed remains below 10000 after exhaustive mining of the current product surface, **document the honest ceiling** — do not invent fake features or param grids.

## New tests

| Suite | Result |
| --- | --- |
| `commercial_distinct_edit_ops2_linux_test` | **20/20** |
| `commercial_distinct_nest_caption_store_linux_test` | **8/8** |
| `commercial_distinct_session_ops4_linux_test` | **21/21** |
| **New distinct tests** | **~49** |

## Inventory after 0601

| Metric | Value |
| --- | --- |
| Floor | **10000** / platform |
| designedDistinctApprox | **~7277** |
| Linux coveredDistinctApprox | **~4053** |
| Linux gapToFloor | **~5947** |
| mined BEHAVIOR.* rows | **~464** (with reasons) |
| densityBarMet | **false** |

### Honest designed ceiling

After mining named non-mega tests + all production EXC codes + EditOperations + session/shortcut/feature surfaces + planner/engine types + document/package action APIs (v3 rules), designed ≈ **7277**, still **below** 10000. Further designed growth requires additional product-testable surface (new authorized features/flows) or finer distinct behaviors that are not double-counts — **not** enum/Key/param padding.

## Consequences

Formal acceptances unmarked. Continue covering gap EXC (~352) and uncovered BEHAVIOR rows with real fixtures.
