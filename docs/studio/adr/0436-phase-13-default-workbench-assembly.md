# ADR 0436 — Phase 13 default workbench assembly

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 13.05

## Context

Increments 13.01–13.04 delivered Web-safe contracts for an audio dynamics
FX-chain planner with FFmpeg 7.1.5 unit mapping, vector masks and a
tracked-mask planner, a cubic-Bezier keyframe easing evaluator, and a
project snapshot diff plus crash-recovery planner. The default workbench
needed honest entry points on the same clean assembly pattern used in
Phase 10 (ADR 0419), Phase 11 (ADR 0425), and Phase 12 (ADR 0430), without
introducing `dart:io` on Web or overflowing desktop or compact shells,
including the 800×600 persistence reopen path fixed in ADR 0431.

## Decision

1. **混音 tab** — `AudioFxChainPlanner` exposes the four catalogued voice
   presets (`Podcast Voice`, `Cinematic Dialogue`, `Clean Narration`,
   `Bright Vocal`) plus per-kind bypass chips for EQ, gate, compressor,
   de-esser, and limiter. The compiled `-af` graph is shown live. A fully
   bypassed chain emits `anull`. The chrome is a planner preview; it does
   not spawn FFmpeg inside the workbench.
2. **动效 tab** — `VectorMaskShape` chips select rectangle, ellipse, or a
   closed cubic-Bezier path. `MaskBooleanOp` (`add` / `subtract` /
   `intersect`), feather, and invert compose a two-layer stack.
   `TrackedMaskPlanner` evaluates a subject-follow pose at mid-time
   (center interpolates 0.40 → 0.60). `KeyframeEasingPreset` and
   `KeyframeCurveEvaluator` show a live value and speed readout at 0 / 50 /
   100 percent of a one-second opacity curve.
3. **渲染队列 / 工程互通** — placed below existing enqueue / start / pause
   and interchange actions so prior finders stay on-screen.
   `ProjectSnapshotDiffEngine` reports added / removed / modified counts
   and a canonical hash. `CrashRecoveryPlanner` inspects a mixed
   autosave journal, shows a health badge, and previews a non-destructive
   plan that first preserves the dirty state on an independent backup
   branch, with bilingual summaries. No snapshot is fabricated.

## Consequences

- Default workbench surfaces stay Web-safe (no new `dart:io` in
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`).
- Phase 13 panels are engine demos driven by deterministic fixtures; they
  do not run FFmpeg, rewrite the user's timeline, or persist a journal.
