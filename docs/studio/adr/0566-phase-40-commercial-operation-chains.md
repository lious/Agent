# ADR 0566 · Phase 40 commercial operation chains (Linux / Web / Android)

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.1)
- Depends on: ADR 0565
- Tip at authoring: post-`1ba352ee`

## Context

After raising the full-coverage bar (t404u), Phase 40 needed executable L0 inventory of all 114 phase surfaces and L2 chains, plus Web/Android maximal honest coverage without claiming emulator or Web encode success.

## Decision

1. Add `packages/studio_editor_ui/test/commercial/commercial_operation_chains_linux_test.dart`:
   - L0: every phase title reachable via pro-tabs, render-queue dialog, or shell media pane (assert count **114**).
   - L2: finisher bake plan→enqueue→execute filter capture; caption+mixer cross-tab plans.
   - Matrix JSON contract check (v2).
2. Add `apps/studio_web/test/commercial_operation_paths_web_test.dart` (encode refuse + drafts storage).
3. Add `apps/studio_android_harness/test/commercial_operation_paths_android_test.dart` (harness boot + physical E2E unclaimed; no AVD required).

## Consequences

Directed 311 assembly suite remains the L1 depth evidence; commercial tests add full L0 inventory + named chains. I-010/I-023/device/store stay unmarked. Web encode and Android AVD remain launch gaps.
