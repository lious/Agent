# ADR 0445 — Sidechain auto-ducking planner, dialogue balance auditor, and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 15.01 / @音频

## Context

Phase 15 needed a Web-safe planner that ducks a music bed under a
speech sidechain: validated attack / hold / release envelopes,
deterministic FFmpeg 7.1.5 `sidechaincompress` and `volume` graphs,
and a dialogue / music loudness-balance auditor. The work must not
import `dart:io` into `packages/studio_audio_dsp`, must not use
Dart2JS-unsafe int64-max sentinels, and must not replace the existing
sample-accurate `AutoDuckingProcessor` in `src/ducking.dart`.

## Decision

1. **`AutoDuckingSpec`** stores `duckAmountDb` in `[0.5, 36]` dB
   (target gain is the negative of that amount), `thresholdDb`,
   `attackMs` / `holdMs` / `releaseMs`, an optional
   `sidechainHighPassHz`, and ratio / knee (explicit or derived).
   Four catalogued bilingual presets have stable snake_case ids:
   `podcast_dialogue` (播客对白), `vlog_voiceover` (Vlog 口播),
   `cinematic_subtle` (电影轻闪避), and `aggressive_broadcast`
   (广播强压). Specs have canonical JSON round-trips.
2. **`DuckingSpeechRegion`** / **`DuckingEnvelopeSegment`** /
   **`SidechainDuckingPlanner`** sort and merge speech intervals,
   then emit a continuous `idle` / `attack` / `hold` / `release`
   envelope over the music duration (re-attacks resume from the
   in-flight release gain so there is no jump). The planner compiles
   a two-input FFmpeg 7.1.5 `sidechaincompress` graph that pads with
   `apad=pad_dur=1.0` and trims with `atrim` to work around the 7.1.5
   `sidechaincompress` FIFO tail drop, plus a single-input
   `volume=…:eval=frame` automation graph. Plans have canonical JSON
   round-trips.
3. **`DialogueMusicBalanceAuditor`** grades unducked / ducked music
   loudness against active-dialogue loudness. It reports ducked SNR
   (dialogue-to-music headroom), continuous-duck duration ratio, and
   envelope gain continuity (jumps above 0.05 dB fail). Overall
   status is `pass` / `warn` / `fail`, with a canonical JSON report.
4. **E2E** `tools/local_render_ai/auto_ducking_e2e.sh` (mode `100755`)
   synthesizes a 48 kHz stereo fixture, runs the compiled
   `sidechaincompress` graph through this box's FFmpeg 7.1.5, and
   checks pre-duck, in-duck, and post-release levels. Temporary files
   stay under `/tmp/`.

## Consequences

- `packages/studio_audio_dsp/lib/` stays zero `dart:io`. The Dart
  planner does not itself run FFmpeg, and the pre-existing
  `AutoDuckingProcessor` symbol remains distinct.
- The E2E certifies the compiled filtergraph on this box. It does not
  claim a broadcast-chain review, and it is not yet wired into the
  default workbench chrome (reserved for Increment 15.05).
