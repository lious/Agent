# ADR 0525 — Mains-hum notch planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 31.04

## Context

Phase 31 is a keystone, delivery-delogo, colorspace-matrix, and
mains-hum suite. Editors need a Web-safe planner that, given
sample rate / channel count / duration plus a 50/60 Hz
fundamental (optionally with odd harmonics), emits a
deterministic FFmpeg 7.1.5 narrow `bandreject` graph for
mains-hum notch, isolated from rumble, hiss, and dialogue
cleanup, and without calling `DialogueCleanupPlanner`, stems,
`voice_enhance`, `fx_chain`, `RumbleHighpassPlanner`, or
`HissLowpassPlanner`, and without reusing preset ids
`outdoor_wind_rumble`, `rumble_cut_*`, or `hiss_cut_*`. The
work belongs in
`packages/studio_audio_dsp/lib/src/mains_hum_notch/`.
`adeclip/`, `declick/`, `edit_join_smooth/`,
`dialogue_cleanup/`, `room_tone/`, `ducking/`,
`loudness_conform/`, `dub_conform/`, `silence_detect.dart`,
`stems/`, `voice_enhance/`, `multicam_sync/`,
`bookend_afade/`, `av_delay/`, `rumble_highpass/`,
`hiss_lowpass/`, and `fx_chain/` were left untouched.
Isolated replay kept dest barrel order (ending in
`hiss_lowpass` after 30.04) and only appended
`export 'src/mains_hum_notch/mains_hum_notch.dart';`. The
increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 31.05 / ADR 0526). Dest had already moved to
`2704e03796bcb7ca5f141f4651d87ce1aa6dc4a4` (31.02 / ADR 0523,
itself after 31.01 / ADR 0522 and 31.03 / ADR 0524) since the
clone's unique parent
`057ead22fbc9ba575885059d1ee98556243f04c2` (Phase 31 plan);
file contents were copied onto the current tip rather than
fast-forwarding the clone SHA.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) `bandreject`
defaults to `f=3000` and `width=0.5`. A default 3000 Hz
notch wrecks mids/highs and leaves 50 Hz almost untouched, so
the planner must always emit an explicit `f=50.0` or
`f=60.0` (or the documented odd-harmonic chain) with
`width_type=q:width=5.0:mix=1.0`. The output pad is `mhn_out`
and must never reuse `rhp_out` / `hlp_out`. `report_only`
must be an empty graph and must not change PCM. An invalid
frequency yields an empty graph plus a stable error.

## Decision

1. **`MainsHumNotchPlanner`** accepts a request (or
   `plan` / preset id) and compiles a `MainsHumNotchPlan`.
   The planner does not spawn FFmpeg, does not detect hum
   automatically, does not read the clock, and does not use a
   RNG. Compiled `bandreject` keys are always written in this
   order: short name `f`, then long names `width_type`,
   `width`, and `mix`. Apply graphs are labelled
   `[0:a]…[mhn_out]`. Width is locked to `5.0` (Q=5) and mix
   to `1.0`. The planner never emits a bare default
   `bandreject`, never emits `f=3000`, and never emits
   `enable=`. Frequency resolution is a pair of closed
   windows, not a single `[49, 61]` span: `[49, 51]` resolves
   to `50.0` and `[59, 61]` resolves to `60.0`, and the
   resolved value must also stay below Nyquist. Values
   outside those windows (including 55, 0, 3000, and
   non-finite) yield `invalid_mains_frequency` and an empty
   graph. Invalid sample rate / channel count / duration /
   input index likewise yield an empty graph plus a stable
   error (`invalid_sample_rate`, `invalid_channel_count`,
   `invalid_duration`, `invalid_input_index`). `report_only`
   emits an empty graph, stays successful, and records the
   warning `report_only_no_filter`.

2. **Five catalogued presets** (the plan required at least
   `hum_notch_50`, `hum_notch_60`,
   `hum_notch_50_harmonics`, and `report_only`; the extra
   `hum_notch_60_harmonics` is isolated and documented):

   - `hum_notch_50` —
     `[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0[mhn_out]`
   - `hum_notch_60` —
     `[0:a]bandreject=f=60.0:width_type=q:width=5.0:mix=1.0[mhn_out]`
   - `hum_notch_50_harmonics` —
     `[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0,bandreject=f=150.0:width_type=q:width=5.0:mix=1.0,bandreject=f=250.0:width_type=q:width=5.0:mix=1.0[mhn_out]`
   - `hum_notch_60_harmonics` —
     `[0:a]bandreject=f=60.0:width_type=q:width=5.0:mix=1.0,bandreject=f=180.0:width_type=q:width=5.0:mix=1.0,bandreject=f=300.0:width_type=q:width=5.0:mix=1.0[mhn_out]`
   - `report_only` — empty filter graph; warning
     `report_only_no_filter`

3. **`studio_audio_dsp.dart`** on dest keeps the existing
   order and appends only
   `export 'src/mains_hum_notch/mains_hum_notch.dart';`
   after `hiss_lowpass`. This module only **plans a
   standalone mains-hum `bandreject`**; it does not replace
   rumble highpass, hiss lowpass, dialogue cleanup, stems,
   voice enhance, or the FX chain.

4. **`tools/local_render_ai/mains_hum_notch_e2e.sh`**
   (mode `100755`) synthesizes 3.000 s / 48 kHz stereo beds
   (50+1000 Hz, 50+150+250+1000 Hz, and 60+1000 Hz), compiles
   `hum_notch_50`, `hum_notch_50_harmonics`, `hum_notch_60`,
   and `report_only` without launching FFmpeg from the
   planner, applies the graphs with `/usr/bin/ffmpeg` 7.1.5,
   and measures near-peak channel-mean
   `20*log10(src/out)` at the notch and 1 kHz, plus rate,
   channels, duration, and `report_only` PCM identity.
   Temporary media lives under
   `STUDIO_P31_MAINS_HUM_NOTCH_E2E_DIR` (default
   `/tmp/studio_p31_mains_hum_notch`) and is removed on exit.
   This replay set a unique directory so the shared default
   could not collide. The official script was not modified.

## Consequences

- New `lib/src/mains_hum_notch/` sources and
  `test/mains_hum_notch_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p31-mains-hum-notch` @
  `f3149e612dd74fab6de6f8f322ab800c4348a275` onto dest HEAD
  `2704e03796bcb7ca5f141f4651d87ce1aa6dc4a4` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_audio_dsp` test count
  before replay was **407**:

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **426/426**
    (live dest baseline 407 + **19/19** in
    `mains_hum_notch_test.dart`)
  - `STUDIO_P31_MAINS_HUM_NOTCH_E2E_DIR=/tmp/studio_p31_mains_hum_notch_parent_e2e.LBpyh6 bash tools/local_render_ai/mains_hum_notch_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified.
    Helpers used `python3`. Unique workdir cleaned on exit.
    Every applied path held 48000 Hz / 2 ch / 3.000000 s /
    144000 samples (duration error 0 samples).
    - `hum_notch_50` (50 Hz + 1 kHz bed): 50 Hz down
      **35.45 dB** (ratio **0.016889**); 1 kHz ratio
      **0.9999**
    - `hum_notch_50_harmonics` (50+150+250+1000): 50 Hz down
      **35.52 dB** (0.016743), 150 Hz **49.07 dB**
      (0.003520), 250 Hz **53.49 dB** (0.002116); 1 kHz
      ratio **0.9979**. Larger center-point attenuation than
      the plan's ~25 dB band-RMS probe is expected at Q=5.
    - `hum_notch_60` (60 Hz + 1 kHz): 60 Hz down **41.06 dB**
      (ratio **0.008849**); 1 kHz ratio **0.9999**
    - `report_only`: empty graph, warning
      `report_only_no_filter`; PCM bitwise identical to the
      50 Hz + 1 kHz source
    No default 3000 Hz graph was emitted, and 1 kHz was not
    pulled down. Temporary workdirs were removed; the repo
    had no leftover media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no default `f=3000` `bandreject`, pad name
  locked to `mhn_out` (never `rhp_out` / `hlp_out`), no
  reuse of rumble / hiss / dialogue-cleanup planners or
  preset ids, must-not-modify trees including
  `rumble_highpass/`, `hiss_lowpass/`, `dialogue_cleanup/`,
  and `fx_chain/` untouched, public 87-task counts stay
  0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `f3149e612dd74fab6de6f8f322ab800c4348a275`, unmodified,
  push URL DISABLED. No other Phase 31 increments were
  replayed in this commit, and 31.05 workbench assembly was
  not started. ADR 0526 remains reserved and unwritten.
