# ADR 0440 — Speed-ramp retime and optical-flow planner

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 14.01 / @音频

## Context

Phase 14 needed a Web-safe planner that compiles timeline speed ramps,
freeze / reverse segments, and frame interpolation (including optical
flow) into deterministic FFmpeg 7.1.5 `-vf` / `-af` graphs — without
importing `dart:io` into `packages/studio_nle_ops`, and without the
planner itself running FFmpeg.

## Decision

1. **`SpeedRampPoint`** / **`SpeedRampCurve`** accept playback rates in
   `[0.05, 64.0]`. Linear segments integrate `dt = ds / v(s)` in closed
   form as `Δs · ln(v₁/v₀) / (v₁ − v₀)`, degenerating to `Δs / v₀` when
   the two rates are nearly equal. `step` holds `v₀`; `easeInOut` uses
   an adaptive Simpson integral of a smoothstep speed and a strictly
   monotonic bisection for the inverse. Source↔output time mapping is
   high-precision and invertible.
2. **`RetimeFrameInterpMode`** compiles the post-`setpts` interpolator
   verified against this box's FFmpeg 7.1.5: `nearest` (`fps=<fps>`),
   `frameBlend` (`minterpolate=fps=<fps>:mi_mode=blend`), and
   `opticalFlow` (`minterpolate=fps=<fps>:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1`).
   **`FreezeFrameSegment`** / **`ReverseSegment`** validate bounds,
   overlaps, and durations, and compile `tpad` / `apad` / `adelay` /
   `reverse` / `areverse`. **`AtempoChain`** splits any in-range rate
   into `[0.5, 2.0]` `atempo` factors whose product matches the request
   within `1e-6`; a rate of `1.0` emits `anull`.
3. **`SpeedRampRetimePlanner`** compiles a validated spec into
   deterministic `videoFilterGraph` / `audioFilterGraph` strings, a
   segment plan, and a monotonic sample table, with canonical JSON
   (stable key order, byte-identical re-serialization).
4. **E2E** `tools/local_render_ai/speed_ramp_retime_e2e.sh` (mode
   `100755`) synthesizes a 2.000 s 30 fps 320×240 `h264`+`aac`/48 kHz
   fixture, compiles a 0.5× `opticalFlow` graph and a 2.0× `nearest` +
   `atempo=2.0` graph, and runs both through this box's FFmpeg 7.1.5.
   Temporary files stay under `/tmp/`.

## Consequences

- `packages/studio_nle_ops/lib/` stays zero `dart:io`. The Dart planner
  does not itself run FFmpeg.
- The E2E certifies the compiled graphs on this box. It does not claim
  cinema-grade optical-flow quality, and the engine is not yet wired
  into the default workbench chrome.
