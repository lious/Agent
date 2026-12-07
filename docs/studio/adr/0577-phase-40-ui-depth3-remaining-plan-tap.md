# ADR 0577 · Phase 40 UI depth-3: remaining plan-tap promotions (t415u)

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.11)
- Depends on: ADR 0576
- Prior tip: `f3556bb105df36a2835a42188b231fe6df95d8fe`

## Context

48 titles remained `covered_commercial_e2e_ui_plan_tap` after ADR 0576. Continue
deepening coherent subsets under the strictest bar; do not inflate single-button
plans.

## Decision

1. Add `commercial_ui_depth3_linux_test.dart` with motion/mixer/delivery/color/
   caption/relink multi-step flows (≥2 UI actions + visible results; bake where
   honest).
2. Promote **40** titles to `covered_commercial_e2e_ui_interaction`.
3. Leave **8** as plan-tap when the product surface is still a single plan/run/
   compile button without a second honest control: `p6-reframe`, `p9-scene-cut`,
   `p9-caption-translate`, `p6-filtergraph`, `p9-ai-pipeline`,
   `p10-delivery-matrix`, `p20-health`, `p21-review`.
4. Separate-process flutter reopen harness stays Linux-only.
5. Official launch blockers remain unmet (plan v1.11).

## Counts

| Status | Before | After |
| --- | --- | --- |
| `covered_commercial_e2e_ui_interaction` | 66 | 106 |
| `covered_commercial_e2e_ui_plan_tap` | 48 | 8 |

## Consequences

Near-complete multi-step UI coverage on Linux widget tests; residual 8 need
product UI affordances or deeper chains; launch checklist still red.
