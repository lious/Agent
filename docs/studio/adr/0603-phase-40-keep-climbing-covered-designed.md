# ADR 0603 — Keep climbing covered + designed (v3)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `24388b0e` (ADR 0602)
- **Owner bars**: t421u + t422u + t423u (floor **10000**/platform)
- **Counting**: **v3** (no raw enum/Key inflation; no param grids)

## Decision

1. Cover more hard **EXC** gap and uncovered **BEHAVIOR** rows with real fixtures — prioritize hundreds+ `coveredDistinct` movement.
2. Grow **designed** from planned production surfaces still missing from the catalog (probe admissions, NLE multicam, document luma/proxy APIs, workbench session chrome, feature entries), each with a one-line distinctness reason.
3. Still **no** enum/Key scrape padding, **no** param grids, **no** invented features outside plan.
4. Update inventory + ADR + push. **`densityBarMet=false`**.

## New tests (Linux)

| Suite | Focus |
| --- | --- |
| `commercial_distinct_close_exc_linux_test` | CloseCheckpointAdmission EXCs |
| `commercial_distinct_conflict_exc_linux_test` | ConflictReplanAdmission EXCs |
| `commercial_distinct_output_assurance_exc_linux_test` | OutputAssuranceAdmission EXCs |
| `commercial_distinct_package_update_exc_linux_test` | PackageAutoUpdateAdmission EXCs |
| `commercial_distinct_gltf_exc_linux_test` | UntrustedGltfAdmission EXCs |
| `commercial_distinct_render_node_exc_linux_test` | RenderNodeGraphAdmission EXCs |
| `commercial_distinct_release_exc_linux_test` | ReleaseQualifier EXCs |
| `commercial_distinct_nle_exc_linux_test` | MulticamAudioSync EXC/status |
| `commercial_distinct_exc_doc_batch3_linux_test` | paste/audio/fingerprint EXCs |
| `commercial_distinct_doc_api_behavior_linux_test` | luma wipe / proxy / opacity APIs |
| `commercial_distinct_session_ops5_linux_test` | workbench chrome/proxy/session ops |
| **New distinct tests** | **~110** |

## Inventory after 0603

| Metric | Value |
| --- | --- |
| Floor | **10000** / platform |
| designedDistinctApprox | **~8325** |
| Linux coveredDistinctApprox | **~4994** |
| Linux gapToFloor | **~5006** |
| EXC covered / designed | **708 / 1033** (gap **325**) |
| mined BEHAVIOR.* rows | **~1350** (covered **~1076**) |
| densityBarMet | **false** |

### Delta vs ADR 0602

| Metric | 0602 | 0603 |
| --- | --- | --- |
| designed | ~8057 | ~8325 |
| Linux covered | ~4691 | ~4994 |
| Linux gap | ~5309 | ~5006 |
| +tests | ~52 | ~110 |

### Honest designed ceiling

After mining named non-mega tests + production EXC codes + planned-surface BEHAVIOR rows (probe admissions, NLE, document APIs, session chrome, feature entries) under v3, designed ≈ **8325**, still **below** 10000. Further growth needs additional product-testable surface — **not** enum/Key/param padding.

Remaining hard EXC (~325) still concentrate in store/sdk/document/harness/peer/media/ffmpeg/identity paths.

## Consequences

Formal acceptances unmarked. `densityBarMet=false` until covered≥10000 under counting v3.
