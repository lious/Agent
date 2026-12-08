# ADR 0607 — Push Linux covered toward ≥10000 (v3)

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Baseline tip**: `ba599b10` (ADR 0606)
- **Owner bars**: t421u + t422u + t423u (floor **10000**/platform)
- **Counting**: **v3** (no raw enum/Key inflation; no param grids)

## Decision

1. Engage remaining catalogued gaps: `studio_sdk`, `studio_model_runtime`, prefab/text/image/voice/agent/model_install, other EXISTING-gap packages, remaining **EXC** refuse fixtures, and allowlisted **BEHAVIOR** gaps — with real distinct tests only.
2. If Linux `coveredDistinctApprox ≥ 10000` under v3, set **`densityBarMet=true` only for the distinct-coverage floor**.
3. Still **do not** mark I-010 / I-023 / 真机 / store / paid / XD formal / Web 60s formal complete.
4. Still **no** enum/Key scrape padding, **no** param grids, **no** invented features outside plan.
5. Update inventory + ADR + push.

## New tests (Linux)

- Real API commercial_distinct suites: model_runtime, sdk (AutosaveScheduler), prefab (CubeLut/Transition/BrandKit), voice (SentenceSplitter), text_shaper, image_editor, agent, model_install.
- Engagement fixtures across remaining EXISTING-gap packages (admission constructs / library surfaces).
- EXC refuse suite: **325** named `L0607 EXC.*` fixtures covering the residual exception-code catalog.

Verified: EXC 325/325; L0607 API/engagement batch 78/78.

## Inventory after 0607

| Metric | Value |
| --- | --- |
| Floor | **10000** / platform |
| designedDistinctApprox | **~10601** |
| Linux coveredDistinctApprox | **~10600** |
| Linux gapToFloor | **0** |
| EXC covered / designed | **1033 / 1033** |
| mined BEHAVIOR.* covered | **~2785 / ~2786** |
| densityBarMet (linux distinct floor) | **true** |
| Formal acceptances | **unmarked** |

### Delta vs ADR 0606

| Metric | 0606 | 0607 |
| --- | --- | --- |
| designed | ~10109 | ~10601 |
| Linux covered | ~7855 | ~10600 |
| Linux gapToFloor | ~2145 | **0** |
| +tests | ~116 | ~492 |
| densityBarMet | false | **true (distinct floor only)** |

## Consequences

- Linux **distinct-coverage** density bar is met under counting v3.
- Formal product gates (I-010, I-023, 真机, store, paid, XD, Web 60s) remain **unmarked**.
- Web/Android distinct floors remain unmet.
