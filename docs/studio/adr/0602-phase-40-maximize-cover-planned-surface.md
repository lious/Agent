# ADR 0602 — Maximize cover + grow designed from planned surface

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `5d528b63` (ADR 0601)
- **Owner bars**: t421u + t422u + t423u (floor **10000**/platform)
- **Counting**: **v3** (no raw enum/Key inflation; no param grids)

## Decision

1. Cover remaining hard **EXC** gap and uncovered **BEHAVIOR/EXISTING** rows with real fixtures this slice — prioritize moving `coveredDistinct` by hundreds+.
2. Grow **designed** further by mining **planned but under-catalogued** Studio surfaces already in the four planning docs / implemented packages:
   - workbench chrome flows (`DesktopWorkbenchSession` public ops, rail search, proxy/prerender HUD)
   - collab / billing code paths
   - model pack gates
   - interchange import/export variants that are semantically different
   - preview/HUD painters and status bars
   - hardware codec probe outcomes
   - Web encode refuse vs success path codes
   - phase-6 workbench panel titles (phase-40 §2)
3. Each mined row carries a **one-line distinctness reason**. Still **no** enum/Key scrape padding, **no** param grids, **no** invented features outside plan.
4. Update inventory + ADR + push. **`densityBarMet=false`**.

## New tests (Linux)

| Suite | Result |
| --- | --- |
| `commercial_distinct_media_cache_exc2_linux_test` | **14/14** |
| `commercial_distinct_exc_doc_batch2_linux_test` | **pass** |
| `commercial_distinct_billing_exc_linux_test` | **10/10** |
| `commercial_distinct_collab_exc_linux_test` | **7/7** |
| `commercial_distinct_archive_exc4_linux_test` | **6/6** |
| `commercial_distinct_collab_exc2_linux_test` | **5/5** |
| **New distinct tests** | **~52** |

## Inventory after 0602

| Metric | Value |
| --- | --- |
| Floor | **10000** / platform |
| designedDistinctApprox | **~8057** |
| Linux coveredDistinctApprox | **~4691** |
| Linux gapToFloor | **~5309** |
| EXC covered / designed | **690 / 1033** (gap **343**) |
| mined BEHAVIOR.* rows | **~1192** (covered **~923**) |
| densityBarMet | **false** |

### Delta vs ADR 0601

| Metric | 0601 | 0602 |
| --- | --- | --- |
| designed | ~7277 | ~8057 |
| Linux covered | ~4053 | ~4691 |
| Linux gap | ~5947 | ~5309 |
| +tests | ~49 | ~52 |

### Honest designed ceiling

After mining named non-mega tests + all production EXC codes + prior BEHAVIOR rows + **planned-surface** classes/ops/panels/web-hw-model gates (v3 rules), designed ≈ **8057**, still **below** 10000. Further designed growth requires additional product-testable surface (new authorized features/flows) or finer distinct behaviors that are not double-counts — **not** enum/Key/param padding.

Remaining hard EXC (~343) concentrate in PROXY/PEER/FFMPEG/IDENTITY/PLAN/SDK-heavy paths that need heavier fixtures.

## Consequences

Formal acceptances unmarked. `densityBarMet=false` until covered≥10000 under counting v3.
