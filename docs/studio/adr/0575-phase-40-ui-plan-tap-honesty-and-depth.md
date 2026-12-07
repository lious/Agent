# ADR 0575 · Phase 40 UI plan-tap honesty + depth batch (t415u)

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.9)
- Depends on: ADR 0574
- Prior tip: `f5076eafc8a9c659ae388e9f84a6f447a9bde3b0`

## Context

ADR 0574 marked all 114 titles `covered_commercial_e2e_ui_interaction`, but the
strict batch only clicked plan/run/detect-style controls and asserted a note.
Under t415u’s strictest bar that **inflates** coverage. ADR 0574 Windows CI also
failed: `Process.run(flutter)` → Win32 “not a valid Win32 application”.

## Decision

1. **Honesty relabel**: plan-tap-only coverage → `covered_commercial_e2e_ui_plan_tap`.
   Keep/promote `covered_commercial_e2e_ui_interaction` only for multi-step UI
   (ADR 0573 flows + ADR 0575 depth: preset+plan, transport/edit, enqueue/run,
   enterText, undo/redo, bus mute, dispose-restore re-export, etc.).
2. Add `commercial_ui_depth_linux_test.dart` — depth over more title relabels.
3. Separate-process flutter harness: **Linux-only** (`Platform.isLinux` skip on
   Windows/macOS). Still **not** cold OS/app relaunch.
4. Official blockers remain unmet (I-010/I-023/真机/store/paid/Web encode/box AVD/
   plan-tap≠depth/reopen≠cold/`workbench-rail-search`).

## Counts (Linux matrix)

| Status | Count |
| --- | --- |
| `covered_commercial_e2e_ui_interaction` | 25 |
| `covered_commercial_e2e_ui_plan_tap` | 89 |

## Consequences

Commercial suite grows; Windows CI unblocked by skip; launch checklist still red.
