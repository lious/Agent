# ADR 0605 — Continue climb (v3)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `8688d111` (ADR 0604)
- **Owner bars**: t421u + t422u + t423u (floor **10000**/platform)
- **Counting**: **v3** (no raw enum/Key inflation; no param grids)

## Decision

1. Cover more **EXC** / uncovered **BEHAVIOR** gaps with real fixtures.
2. Grow **designed** from planned production surfaces (DEV-PURE probe Admission/Request/Receipt contracts), each with a one-line distinctness reason.
3. Still **no** enum/Key scrape padding, **no** param grids, **no** invented features outside plan.
4. Update inventory + ADR + push. **`densityBarMet=false`**.

## New tests (Linux)

Large probe-admission batch (**122** distinct tests / 122 pass) across:

- fixed revision archive / audit journal / offline capability / license provenance
- operation implication / restriction disclosure / session export / package staging
- archive limit consent / future major / save-as named version / session navigation
- cross-app recheck / unknown default / history availability / user asset sharing
- policy rebase / distribution compatibility / subject classification
- unknown failure / package projection / personal exception scope / checkpoint identity

## Inventory after 0605

| Metric | Value |
| --- | --- |
| Floor | **10000** / platform |
| designedDistinctApprox | **~8981** |
| Linux coveredDistinctApprox | **~5645** |
| Linux gapToFloor | **~4355** |
| EXC covered / designed | **708 / 1033** (gap **325**) |
| mined BEHAVIOR.* rows | **~1774** (covered **~1383**) |
| densityBarMet | **false** |

### Delta vs ADR 0604

| Metric | 0604 | 0605 |
| --- | --- | --- |
| designed | ~8859 | ~8981 |
| Linux covered | ~5476 | ~5645 |
| Linux gap | ~4524 | ~4355 |
| +tests | ~110 | ~122 |

### Honest designed ceiling

After mining named non-mega tests + production EXC codes + planned-surface BEHAVIOR rows under v3, designed ≈ **8981**, still **below** 10000. Further growth needs additional product-testable surface — **not** enum/Key/param padding.

## Consequences

Formal acceptances unmarked. `densityBarMet=false` until covered≥10000 under counting v3.
