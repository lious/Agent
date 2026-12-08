# ADR 0604 — Continue climb (v3)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `290c1df2` (ADR 0603)
- **Owner bars**: t421u + t422u + t423u (floor **10000**/platform)
- **Counting**: **v3** (no raw enum/Key inflation; no param grids)

## Decision

1. Cover more **EXC** / uncovered **BEHAVIOR** gaps with real fixtures — prioritize hundreds+ `coveredDistinct` movement.
2. Grow **designed** from planned production surfaces still missing (DEV-PURE probe Admission/Request/Receipt contracts and related planned surfaces), each with a one-line distinctness reason.
3. Still **no** enum/Key scrape padding, **no** param grids, **no** invented features outside plan.
4. Update inventory + ADR + push. **`densityBarMet=false`**.

## New tests (Linux)

Large probe-admission batch (~110 distinct tests) across commercial-system probes, including:

- shared obligation / library archive / model context / license execution
- consent revocation / error class / artifact kind / archive countdown / drop frame
- writer fence / original placeholder / VFR audio / legal self-contained
- audit event separation / publisher responsibility / policy migration fill
- prepared stage / unknown extension / local noncommercial / leaderboard license
- delete kind / explicit save / caption safe area
- SQL cloud side-effect / rotation-once / end-user exception / job cancel / command clamp

## Inventory after 0604

| Metric | Value |
| --- | --- |
| Floor | **10000** / platform |
| designedDistinctApprox | **~8859** |
| Linux coveredDistinctApprox | **~5476** |
| Linux gapToFloor | **~4524** |
| EXC covered / designed | **708 / 1033** (gap **325**) |
| mined BEHAVIOR.* rows | **~1774** (covered **~1383**) |
| densityBarMet | **false** |

### Delta vs ADR 0603

| Metric | 0603 | 0604 |
| --- | --- | --- |
| designed | ~8325 | ~8859 |
| Linux covered | ~4994 | ~5476 |
| Linux gap | ~5006 | ~4524 |
| +tests | ~110 | ~110 |

### Honest designed ceiling

After mining named non-mega tests + production EXC codes + planned-surface BEHAVIOR rows (probe admissions and related contracts) under v3, designed ≈ **8859**, still **below** 10000. Further growth needs additional product-testable surface — **not** enum/Key/param padding.

## Consequences

Formal acceptances unmarked. `densityBarMet=false` until covered≥10000 under counting v3.
