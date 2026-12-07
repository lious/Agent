# ADR 0579 · Phase 40 Web workbench depth + honest gap asserts (t415u)

- Status: Accepted
- Date: 2026-12-08 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.13)
- Depends on: ADR 0578
- Prior tip: `6f89a6c5831914d2bfd326ee44addd7d0b9b985e`

## Context

ADR 0578 left 8 single-button plan-tap titles unpromoted and started Web
workbench widget tests. Continue under the strictest launch bar: deepen Web
paths; document Linux gaps; do not inflate plan-tap; do not implement Web
encode or marks-restore product fixes.

## Decision

1. **Do not promote** the remaining 8 plan-tap titles.
2. Add `commercial_workbench_ui_web_depth_test.dart`: cross-tab
   silence→cleanup preset→color match→bake refuse; brand apply + media
   search + split/undo; marks cleared by `restoreProjectJson` (honest gap).
3. Extend `commercial_operation_paths_web_test.dart`: bake graphs in draft do
   not unlock encode; multi-clip draft reopen keeps Unavailable barrier.
4. Add `commercial_ui_gap_asserts_linux_test.dart`: marks not in project JSON;
   Linux-only separate-process reopen contract; matrix acceptancePolicy all
   false; plan-tap count stays 8.
5. `UnavailableRenderExecutor` remains; no Web local encode executor.
6. Official launch blockers remain unmet (plan v1.13).

## Counts

| Status | Before | After |
| --- | --- | --- |
| `covered_commercial_e2e_ui_interaction` | 106 | 106 |
| `covered_commercial_e2e_ui_plan_tap` | 8 | 8 |

## Consequences

Web commercial UI depth grows without encode fiction; launch checklist still
red; marks restore and cold OS relaunch remain explicit gaps.
