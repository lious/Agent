# ADR 0596 — Expand Linux distinct-behavior coverage (t421u + t422u)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `744d7dd0cf9f0fc64d663436f98f3657a076ff98` (ADR 0597 on tip)
- **Owner bars**: t421u (mutually distinct; no mega param counting); t422u (**per-platform** ≥5000)

## Decision

1. Expand `phase40-distinct-coverage-inventory.json` (v2) from **real code**:
   - Credit existing **non-mega** named tests (exclude mega/dense/residual and `$param` titles).
   - Catalog production `StudioException` / `MediaCacheException` codes as designed refuse branches.
   - Catalog commercial shell `Key(...)` chrome paths.
2. Land a new Linux distinct batch (focused files, no `for (frames…)` grids):
   - shortcuts session handlers
   - session chrome/state
   - media roles
   - timeline edit ops
   - document EditOperation paths
3. Recount Linux coveredDistinct / gap. **Do not claim bar met.**
4. If designed surface remains ≪5000, document the **real ceiling** discovered — stop filling with parameter grids.

## Verification (this ADR)

| Suite | Result |
| --- | --- |
| editor_ui distinct batch (shortcuts+chrome+media+edit+refuse) | **117/117** |
| document `commercial_distinct_edit_algebra_ops_test` | **14/14** |

## Inventory after 0596

| Platform | coveredDistinctApprox | gapToFloor (5000) | densityBarMet |
| --- | --- | --- | --- |
| Linux | ~2518 | ~2482 | **false** |
| Web | ~63 | ~4937 | **false** |
| Android | 0 | 5000 | **false** |

Designed catalog rows ≈3037 (existing named + exception codes + shell keys). Still below 5000; remaining gap needs more real product branches / ports, not mega loops.

## Consequences

Formal acceptances unmarked. Mega files remain regression-only. Web/Android floors untouched this ADR.
