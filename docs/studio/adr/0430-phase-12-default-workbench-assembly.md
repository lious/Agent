# ADR 0430 — Phase 12 default workbench assembly

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 12.05

## Context

Increments 12.01–12.04 delivered Web-safe contracts for a multichannel bus
mixer and loudness compliance auditor, a multicam sync planner and angle
switcher, a compound-clip / nested-timeline manager, and FCPXML / OTIO / EDL
round-trip diff audit plus stress running. The default workbench needed honest
entry points on the same clean assembly pattern used in Phase 10 (ADR 0419)
and Phase 11 (ADR 0425), without introducing `dart:io` on Web or overflowing
the 1280 / 1440 / 1600 desktop shells or the 400 px compact shell.

## Decision

1. **混音 tab** — `LoudnessStandardPreset` chips cover EBU R128, ATSC A/85,
   YouTube, Apple Podcasts, and short-form vertical. `MultiChannelBusMixer`
   exposes Dialog / Music / SFX / Master mute and solo plus a dialog
   side-chain ducking toggle, then mixes a short deterministic demo buffer
   (not a live capture). `LoudnessComplianceAuditor` grades canned programme
   measurements (the same order of magnitude as the 12.01 FFmpeg E2E input:
   −8.65 LUFS / −4.41 dBTP) and prints a compliance badge, bilingual
   violations, and a `loudnorm` gain-correction preview. The chrome does not
   claim that a platform or broadcast authority has reviewed the programme
   (`LoudnessComplianceReport.platformReviewClaimed` remains false).
2. **时间线检查器** — `MulticamSyncPlanner` offers timecode / audio-peak /
   clap-marker modes and a sync-quality badge. `MulticamAngleSwitcher` exposes
   A / B / C angle chips, audio-follow-video versus locked-master-audio, and a
   one-click `flattenToTimeline()` preview that does not rewrite the session
   timeline. `CompoundClipManager` packs a reusable demo selection, shows a
   step-in edit propagation summary (including source-trim warnings when the
   definition shortens), decomposes in place, and reports a cycle-guard status
   (`COMPOUND_CLIP_CYCLE_DETECTED` plus the cycle path).
3. **渲染队列 / 工程互通** — `InterchangeRoundtripProfile` selects FCPXML,
   OTIO, or EDL. One-click `RoundtripStressRunner` / `RoundtripDiffAuditor`
   runs a modest deterministic scenario (24 clips) through the real codecs and
   reports the frame-drift budget, degraded / missing items, and bilingual
   unsupported-feature warnings. EDL limitations are reported honestly rather
   than forged as a perfect pass.

## Consequences

- Default workbench surfaces stay Web-safe (no new `dart:io` in
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`).
- Loudness, multicam, compound-clip, and interchange panels are planner /
  engine demos driven by deterministic fixtures; they do not spawn FFmpeg,
  rewrite the user's timeline, or claim a platform review.
- New Phase 12 controls live in already-scrollable inspector and dialog
  columns (chips use `Wrap`) so they do not grow the top bar or timeline dock
  on compact widths. Existing 11.05 overflow mitigations for the HUD, top
  bar, and prefab pane are left unchanged.
