# ADR 0462 — Multicam timecode and audio-envelope sync engine

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 19.01

## Context

Phase 19 targets multicam alignment, highlight editing, and delivery
budgets. Multi-camera cuts need a deterministic planner that can
align 2–8 camera tracks from SMPTE start timecode, from
audio-envelope normalized cross-correlation, or from both, then
compile an FFmpeg 7.1.5 `adelay` / `amix` graph that can be executed
outside the workbench. The work belongs in `packages/studio_audio_dsp`
plus a local E2E script, stays Web-safe in `lib/` (no `dart:io`, no
dart2js-unsupported 64-bit integer literals), must not claim a
reserved ADR number in the originating clone, and must not wire the
default workbench (reserved for a later assembly increment).

## Decision

1. **`MulticamSyncConfig`** exposes three strategies via
   `MulticamSyncStrategy`:

   - `timecode_first` — prefer SMPTE start-timecode offsets and fall
     back to audio NCC when a camera has no usable timecode
   - `audio_waveform_xcorr` — always estimate the delay from a mono
     RMS envelope
   - `hybrid_verify` (default) — compute both when available, report
     the audio NCC alignment, and emit a drift warning when
     timecode and audio (or the first and second halves of the
     overlap) disagree by more than `driftWarningThresholdMs`
     (default 40 ms)

   Defaults also include a 5000 ms search window, a 0.55 minimum
   NCC confidence, and a 5 ms envelope hop. The camera count is
   limited to 2–8. A missing `referenceCameraId` defaults to the
   first track.

2. **`SmpteTimecode`** parses and formats non-drop-frame and
   drop-frame text (including 29.97 DF frame-number skipping) and
   converts signed offsets. **`NormalizedCrossCorrelation`** builds
   a mono RMS envelope (stereo PCM is mixed down), searches a
   delay window, and refines the peak with parabolic interpolation.
   Offset sign: a secondary camera that started 650 ms later than
   the reference has `relativeOffsetMs = +650`. The unified
   timeline is shifted so the earliest camera starts at `0.0` ms;
   `timelineStartMs` is the FFmpeg `adelay` in milliseconds.

3. **`MulticamSyncEngine`** returns a `MulticamSyncPlan` with
   per-camera `CameraSyncAlignment` rows, a `CommonOverlapWindow`,
   drift warnings, and a deterministic `adelay` / `anull` /
   `amix=normalize=0` filter graph. Plans and nested models
   round-trip through lexicographic canonical JSON. The engine
   never touches the filesystem and never runs FFmpeg.

4. **`tools/local_render_ai/multicam_audio_sync_e2e.sh`** (mode
   `100755`) synthesizes three 48 kHz mono 6.000 s WAV clap tracks
   with known `cam_b = +650.0 ms` and `cam_c = -350.0 ms` delays,
   runs the engine, mixes aligned and unaligned buses with FFmpeg
   7.1.5, and checks offset error, NCC confidence, and coherent
   peak boost. Temporary files stay under
   `/tmp/studio_p19_multicam_sync_e2e`.

   Independent E2E, observed 2026-12-04 (Asia/Shanghai): FFmpeg
   7.1.5; three 48 kHz mono `6.000000 s` WAV inputs; audio NCC
   `cam_b = 650.08789302 ms` (error `0.088 ms`, confidence
   `0.9975576`), `cam_c = -349.91459048 ms` (error `0.085 ms`,
   confidence `0.99750916`); aligned mix peak `-2.700 dB` versus
   unaligned `-9.700 dB`, coherent boost `7.000 dB`. Script
   printed `E2E OK`.

## Consequences

- `packages/studio_audio_dsp/lib/` stays zero `dart:io`. New
  `lib/src/multicam_sync/` sources contain no `0x7fff…` or
  `1 << 63` literals. The only `studio_audio_dsp.dart` change is one
  appended `export 'src/multicam_sync/multicam_sync.dart';`. The
  E2E script and the package test may import `dart:io`; that does
  not ship in `lib/`.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p19-multicam-sync` @
  `0d08256faa1a49c14b3dedd3b4c16c92944832e8` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **248/248** (existing 224
    + 24 new `multicam_sync_test.dart` cases)
  - `bash tools/local_render_ai/multicam_audio_sync_e2e.sh`:
    **E2E OK** (metrics above)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_audio_dsp/lib/src/multicam_sync/`
  - E2E media stayed under `/tmp/`; none was left in the repo
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. The source clone was left untouched. The E2E
    script mode is `100755`.
