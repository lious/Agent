# ADR 0574 · Phase 40 commercial strict UI batch + launch checklist (t415u)

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.8)
- Depends on: ADR 0573
- Prior tip: `1bcd6558f6ca5fae4b31e9ae07337e5aa578b11c` (ADR 0573 CI green)

## Context

User t415u: keep testing until the package is launch-ready under the **strictest**
bar. Cloud / emulator / Actions must not mark 真机, store, paid, I-010, or I-023.
No Web encode executor. No merge to main. Wait for ADR 0573 CI (esp. Android
`cancel-in-progress`) before pushing.

## Decision

1. After CI success (desktop `47835377779`, iOS `47835377846`, Android
   `47835377954`), land `commercial_ui_strict_batch_linux_test.dart`:
   - Real `tap` / `ensureVisible` on tab, render-queue, shell, and inspector hosts.
   - Plan/run/compile/detect/audit actions for remaining inventory titles.
   - Assert at least one **visible** result key (note / filter / summary / missing / …).
2. Residual three partials (brand apply, loudness-bus audit, deliverable matrix plan)
   covered in the same file.
3. Separate-OS-process reopen: parent writes project JSON, `Process.run(flutter test
   project_reopen_probe_harness_test.dart)` restores in a new process. **Not** cold
   desktop-app relaunch; **not** device restart.
4. Matrix: Linux `covered_commercial_e2e_ui_interaction` for all **114** titles at
   plan-tap depth. Harsh policy: this is **not** launch acceptance; depth, paid
   APIs, 真机, store, I-010/I-023, Web encode, box AVD remain blockers.
5. Plan v1.8 adds an explicit **launch-readiness checklist** with every official
   blocker still unmet.

## Honest limits

| Claim | Status |
| --- | --- |
| UI plan/run taps for 114 titles | Done (Linux widget tests) |
| Full per-feature commercial E2E depth | **Not** claimed |
| Cold OS / app relaunch | **Not** claimed (subprocess harness only) |
| I-010 / I-023 / 真机 / store / paid | **Unmet** |
| Web local encode | **UnavailableRenderExecutor** stays |
| Box AVD | **KVM_HOST_BUG** — no retry |
| `tester.drag` | Not used (no product drag in these flows) |
| `workbench-rail-search` | EditingBay-only — still absent on DesktopWorkbenchShell |

## Consequences

Commercial suite grows; next backlog is deeper chains, real-device gates, and
honest launch blockers — not relabeling inventory.
