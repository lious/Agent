# ADR 0433 — Audio dynamics FX chain and FFmpeg filtergraph E2E

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 13.01 / @音频

## Context

Phase 13 needed a Web-safe planner that compiles an ordered voice /
narration dynamics chain — parametric EQ, noise gate, compressor,
de-esser, and an optional safety limiter — into a deterministic FFmpeg
7.1.5 `-af` filtergraph, without importing `dart:io` into
`packages/studio_audio_dsp`.

## Decision

1. **Stage specs** expose Dart-facing dB / Hz / ms parameters and compile
   to the linear units required by this box's FFmpeg 7.1.5 filters:
   `ParametricEqBand` (`highpass` / shelves / `equalizer` / `lowpass`,
   Q as `width_type=q`), `NoiseGateSpec` (`agate`),
   `DynamicsCompressorSpec` (`acompressor`), `DeEsserSpec` (`deesser`,
   with user-facing `centerFrequencyHz` preserved in JSON while `f` is
   the 0..1 keep-blend), and `AudioFxLimiterSpec` (`alimiter`,
   `latency=true` by default so lookahead does not change duration).
   Per-stage `bypass` omits that fragment.
2. **`AudioFxChainSpec`** / **`AudioFxChainPlanner`** compile stages in
   list order into a comma-separated `-af` graph. An empty or fully
   bypassed chain emits `anull`. Four catalogued starting points are
   `Podcast Voice` / `Cinematic Dialogue` / `Clean Narration` /
   `Bright Vocal` (stable kebab-case ids). Specs, compiled graphs, and
   presets have canonical JSON round-trips.
3. **E2E** `tools/local_audio_ai/audio_fx_chain_e2e.sh` (mode `100755`)
   synthesizes a 48 kHz stereo fixture, runs the `Podcast Voice`
   filtergraph through this box's FFmpeg 7.1.5, and checks duration
   and level metrics. Temporary files stay under `/tmp/`.

## Consequences

- `packages/studio_audio_dsp/lib/` stays zero `dart:io`. The Dart planner
  does not itself run FFmpeg.
- The E2E certifies the compiled filtergraph on this box. It does not
  claim a mastering-house review, and it is not yet wired into the
  default workbench chrome.
