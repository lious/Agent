# ADR 0580 · Phase 40 full directed+commercial verification (t415u)

- Status: Accepted
- Date: 2026-12-08 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.14)
- Depends on: ADR 0579
- Prior tip: `493fad3692b9337db2c8446915140b5d049d2b11`

## Context

Cloud-automatable UI coverage is near its honest ceiling. Remaining 8
plan-tap titles stay single-button. Owner t415u continues under the
strictest launch bar; this increment verifies the **full** directed +
commercial suite (not the narrower assembly-only 161) and documents
still-unmet launch blockers. No shallow leftover test sweep.

## Decision

1. Do **not** promote the remaining 8 plan-tap titles.
2. Do **not** implement Web encode or marks-restore product fixes.
3. Re-run full directed set per plan recipe (`test/workbench`,
   `professional`, `prefab`, `phase10_workflow_workbench_test.dart`,
   phase11–37 assemblies, `proxy_prerender_workbench_test`,
   `qa_erase_workbench_panel_test`, `ai_workbench_action_ui_test`,
   `ai_project_writeback_test`) **plus** `test/commercial`.
4. Record exact suite counts; distinguish from assembly-only subset.
5. Official launch blockers remain unmet (plan v1.14 checklist).

## Verified counts (Asia/Shanghai, this tip’s parent)

| Suite | Result |
| --- | --- |
| full directed + commercial | **372/372 (+1 skipped)** |
| commercial only (prior ADR 0579) | **54/54 (+1 skipped)** |
| web commercial combined | **14/14** |
| directed-assembly + commercial (narrow) | 161 — **not** used as the full-suite number |

Historical baseline directed was **311**; current plan-path directed
declarations ≈ **307** (suite drift). Combined measured pass count with
current commercial is **372 + 1 skip**.

## Consequences

Launch checklist still red. Next honest progress needs authorization for
真机 / store / paid / I-010 / I-023 / Web encode / cold OS reopen — not
more plan-tap inventory.

## CI (0579 tip, before this docs push)

| Run | Outcome |
| --- | --- |
| desktop `47868092442` | Linux+Windows **success**; macOS **cancelled** (empty steps / starvation; rerun also cancelled) — not product fail |
| android `47868092323` | Initial APK **Maven 429**; harness unit tests green; in-place `--failed` rerun → **success** (APK+emulator) |
| ios `47868092125` | **success** |

