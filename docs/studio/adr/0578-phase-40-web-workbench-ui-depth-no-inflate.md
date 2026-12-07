# ADR 0578 · Phase 40 Web workbench UI depth + honest leftover plan-tap (t415u)

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.12)
- Depends on: ADR 0577
- Prior tip: `7d6fee88d97c913caeb3bae7c8f66b0ceb21ba00`

## Context

After ADR 0577, 8 titles remain `covered_commercial_e2e_ui_plan_tap`. Owner
t415u continues under the strictest launch bar. Prefer depth over shallow
inventory; do not inflate single-button surfaces.

## Decision

1. **Do not promote** the remaining 8 plan-tap titles. Product UI audit:
   - `p6-reframe`, `p9-scene-cut`, `p9-caption-translate`, `p9-ai-pipeline`,
     `p10-delivery-matrix`: single plan/run/compile only.
   - `p6-filtergraph`: compile + Text results (`compiled`/`complex`/`executor`);
     executor is Text, not a control.
   - `p20-health`, `p21-review`: plan + Text score/stats/markdown; no apply/
     resolve secondary control on those surfaces.
2. Add Web workbench widget interaction tests with
   `UnavailableRenderExecutor` (encode still refused; no Web local encode
   executor implemented).
3. Add `commercial_ui_depth4_linux_test.dart`: tighter bake/operation-chain
   asserts; stronger dispose→restore→UI reopen re-export (marks not in
   project JSON — re-applied after restore; still ≠ cold OS/app relaunch);
   Linux-only separate-process reopen harness retained.
4. Tighten CHAIN-finisher-bake-export request asserts (inputs, fingerprint,
   preset).
5. Official launch blockers remain unmet (plan v1.12 checklist).

## Counts

| Status | Before | After |
| --- | --- | --- |
| `covered_commercial_e2e_ui_interaction` | 106 | 106 |
| `covered_commercial_e2e_ui_plan_tap` | 8 | 8 |

## Consequences

Web path gains real widget depth without encode fiction; leftover 8 stay
honest until product grows secondary controls; launch checklist still red.
