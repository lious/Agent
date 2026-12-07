# ADR 0576 · Phase 40 UI depth-2: promote plan-tap titles (t415u)

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.10)
- Depends on: ADR 0575
- Prior tip: `94ee859867a2e04c6ea956c983d93f77028ad699`

## Context

After ADR 0575 honesty relabel, 89 titles remained `covered_commercial_e2e_ui_plan_tap`.
t415u requires deepening coherent subsets into real multi-step UI, not another
plan-tap sweep. Separate-process flutter harness stays **Linux-only**.

## Decision

1. Add `commercial_ui_depth2_linux_test.dart`: mixer repair, motion finish, color
   finish, delivery transforms, caption/brand, inspector/queue batches.
2. Each promoted title uses **≥2 UI actions** (preset/secondary control →
   plan/run/compile/analyze/autofix) plus visible result; many chains end in
   bake enqueue/run.
3. Promote only those titles to `covered_commercial_e2e_ui_interaction`.
4. Official blockers remain unmet (plan v1.10 checklist).

## Counts

| Status | Before | After |
| --- | --- | --- |
| `covered_commercial_e2e_ui_interaction` | 25 | 66 |
| `covered_commercial_e2e_ui_plan_tap` | 89 | 48 |

## Consequences

Commercial suite grows; remaining 48 plan-tap titles still need depth; launch
checklist still red; no Windows-unsafe Process.run(flutter).
