# ADR 0573 · Phase 40 commercial visual UI interaction tests (t413u)

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.7)
- Depends on: ADR 0572
- Tip at authoring: post-`35b4ff48`

## Context

User t412u asked whether visual UI interaction tests were included; parent said only
partly (many chains session-plan then assert keys). User t413u: **要做** — add real
clicks, text input, and panel switching.

## Audit (honest)

| Kind | Examples |
| --- | --- |
| (a) UI-driven | caption-full enterText/taps; AI writeback taps; new `commercial_ui_interaction_linux_test.dart` |
| (b) Session-seeded then key find | closer-to-cold (non-widget); older import-edit **before** upgrade used `selectClip/scrubTo/splitAtPlayhead` before pump |
| (c) L0 inventory | `every phase title reachable` |

## Decision

1. Add `commercial_ui_interaction_linux_test.dart`:
   - Timeline: select clip → ruler **tap** scrub (product `onTapDown`) → `分割` → bake → `pro-queue-enqueue-h264` → `pro-queue-run`.
   - Tab switches + media-bin tab + `media-bin-search` enterText + silence/title + recovery diff.
   - media-insert + prefab lane/card apply when cards load (no fake `applyPrefab` if empty).
   - Color/motion/duck plans then queue enqueue/run via buttons.
2. Upgrade CHAIN-import-edit-export-reopen and L2 bake to UI edit/queue paths; upgrade
   proxy-qa-prefab to UI prefab cards.
3. Matrix status `covered_commercial_e2e_ui_interaction` for UI-driven surfaces.
4. Honest gaps: `workbench-rail-search` is EditingBay-only (not on DesktopWorkbenchShell);
   most of 114 still L0; reopen still not cold OS; I-010/I-023 unmarked; no tester.drag.

## Consequences

Commercial suite grows; Web encode still unavailable; Android AVD not retried.
