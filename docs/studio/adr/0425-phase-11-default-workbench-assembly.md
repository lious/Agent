# ADR 0425 — Phase 11 default workbench assembly

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 11.05

## Context

Increments 11.01–11.04 delivered Web-safe contracts for adaptive hardware
encoder planning, multitrack playback frame budgeting and prefetch, color-space
transforms with shot matching, and caption compliance QA plus non-destructive
autofix. The default workbench needed honest entry points on the same clean
assembly pattern used in Phase 9 (ADR 0414) and Phase 10 (ADR 0419), without
introducing `dart:io` on Web.

## Decision

1. **渲染队列** — `AdaptiveEncoderPlanner` is wired as a Linux catalog demo
   (`TargetPlatformKind.linux` plus a canned `ffmpeg -encoders` /
   `ffmpeg -hwaccels` probe). The operator can prefer hardware or software.
   Prefer-hardware with an empty failed set selects `h264_nvenc` without
   fallback. Prefer-software marks `h264_nvenc` / `h264_qsv` / `h264_vaapi` as
   failed so the planner falls back to `libx264` with bilingual reasons. The
   workbench does not claim a live GPU encode from the chrome itself.
2. **Playback performance HUD** — `PlaybackFrameBudgetEngine` and
   `MultiTrackFramePrefetcher` live on `DesktopWorkbenchSession`. J-K-L chips
   and 24 / 25 / 30 / 60 FPS chips re-run the budget and prefetch plan. High
   shuttle rates inject over-budget dropped-frame samples so adaptive quality
   steps down (`full` → `half` / `quarter` / `draft`); pause restores
   in-budget `full`. The HUD shows quality, drop-frame / skip advice, and
   prefetch window count.
3. **调色 tab** — `ColorSpaceTransformSpec` chips cover Rec.709, sRGB,
   Display P3, Rec.2020 HLG → Rec.709, Rec.2020 PQ → Rec.709, and
   Log-to-Rec.709, surfacing `gamutCompressionRequired` and
   `hdrToneMappingRequired`. `ShotColorMatcher` applies a deterministic
   cool-to-warm demo pair with a 0 / 50 / 100% strength slider and prints
   Lift / Gamma / Gain / Saturation (`strength == 0` is identity).
4. **动态字幕 tab** — `CaptionQaEngine` exposes Netflix / YouTube / short-form
   vertical presets and an error / warning / hash summary.
   `CaptionAutoFixer` runs one-click non-destructive repair and reports
   fixed vs skipped `userEdited` counts.

## Consequences

- Default workbench surfaces stay Web-safe (no new `dart:io` in
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`).
- Hardware codec, color match, and caption QA are planner / engine demos
  driven by canned inventories and deterministic stats; they do not spawn
  FFmpeg, apply vendor LUTs, or rewrite the user's hand-edited cues.
- Playback HUD quality is derived from the same 11.02 engines used by
  runtime callers, so J-K-L and FPS changes are visible without a real
  compositor clock in widget tests.
- The HUD stays a single horizontally scrollable row so added quality /
  prefetch / FPS chips do not grow the timeline dock vertically on
  800×720 shells. The top bar scales trailing actions on a 400 px compact
  width, and the prefab media pane hides non-essential headers when its
  leftover height is too small to fit them.
