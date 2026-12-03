# ADR 0422 — Multitrack playback frame budget and prefetcher

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 11.02 / @跨端

## Context

Realtime preview needs a Web-safe planner that can drop preview quality and
shape lookahead prefetch under frame-time and memory pressure, without
importing `dart:io` into `packages/studio_media_cache`.

## Decision

1. **`AdaptivePreviewQuality`** — `full` / `half` / `quarter` / `draft`
   (1.0 / 0.5 / 0.25 / 0.125) with scale/pixel/memory factors, `stepDown()` /
   `stepUp()` clamps, and stable wire keys.
2. **`PlaybackFrameBudgetEngine`** — 24/25/30/60 FPS budgets, EWMA frame-time
   smoothing, overlay-track pressure, consecutive-drop step-down and skip
   suggestions, prerender > proxy > master source preference, hysteresis /
   cooldown on step-up, immutable snapshots and canonical JSON.
3. **`MultiTrackFramePrefetcher`** — deterministic lookahead windows from
   playhead direction and J-K-L rate (forward/reverse/pause and high-speed
   stride), ordered by distance > track priority > frame > trackId, trimmed
   when over memory budget with reason codes.

## Consequences

- `lib/src/playback/`, the package export, and the new tests stay zero
  `dart:io`.
- Does not claim a real device playback clock or GPU frame timing from this
  increment.
