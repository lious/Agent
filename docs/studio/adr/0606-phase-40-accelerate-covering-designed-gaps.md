# ADR 0606 — Accelerate covering existing designed gaps (v3)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `7d155bff` (ADR 0605)
- **Owner bars**: t421u + t422u + t423u (floor **10000**/platform)
- **Counting**: **v3** (no raw enum/Key inflation; no param grids)

## Decision

1. Prioritize **covering already-catalogued but uncovered EXISTING** rows with real distinct fixtures — cheaper than mining — then allowlist the packages so named non-mega tests count under v3.
2. Still grow **designed** past 10000 from planned/production surfaces (needed so covered can eventually hit the floor).
3. Still **no** enum/Key scrape padding, **no** param grids, **no** invented features outside plan.
4. Update inventory + ADR + push. **`densityBarMet=false`**.

## New tests (Linux)

Honest `commercial_distinct_*_api_linux_test.dart` batches (~116 named tests) that exercise real product APIs:

- `studio_motion_fx` — KeyframeEvaluator / CubicBezierEasing / SpeedRampCurve / TimeRemapEvaluator / ShapeMask / MaskStack / WCAG / PlatformSafeZoneSpec
- `studio_color_hdr` — St2084Pq / HlgAribB67 / ToneMapEvaluator / HdrColorPipeline / CubeLut3D / ColorLut3d / ThreeStageLutPipeline / curves
- `studio_interchange` — FrameRate / InterchangeTime / EdlCodec / OtioCodec / FcpxmlCodec / ExportPreset / WarningSink / timeline model

Then allowlist those three packages so their catalogued EXISTING named non-mega tests flip to `covered_distinct` on Linux (~1583 rows).

## Inventory after 0606

| Metric | Value |
| --- | --- |
| Floor | **10000** / platform |
| designedDistinctApprox | **~10109** |
| Linux coveredDistinctApprox | **~7855** |
| Linux gapToFloor | **~2145** |
| EXC covered / designed | **708 / 1033** (gap **325**) |
| mined BEHAVIOR.* rows | **~2786** (covered **~1894**) |
| densityBarMet | **false** |

### Delta vs ADR 0605

| Metric | 0605 | 0606 |
| --- | --- | --- |
| designed | ~8981 | ~10109 |
| Linux covered | ~5645 | ~7855 |
| Linux gapToFloor | ~4355 | ~2145 |
| +tests | ~122 | ~116 |
| EXISTING gaps flipped | — | ~1583 |

### What blocked a still-larger covered delta

- Remaining EXISTING gaps sit in packages without honest commercial_distinct engagement yet (`studio_sdk`, `studio_model_runtime`, `studio_prefab_assets`, …).
- EXC gap **325** still needs per-code refuse fixtures (probe admissions).
- BEHAVIOR gaps outside the unlocked packages stay uncovered until real fixtures exist.
- No enum/Key/param-grid fill under counting v3.

### Honest designed ceiling

Designed now **exceeds** 10000 via mined production type/surface rows with one-line distinctness reasons (plus EXISTING + EXC). Covered still below floor; `densityBarMet=false`.

## Consequences

Formal acceptances unmarked. `densityBarMet=false` until covered≥10000 under counting v3.
