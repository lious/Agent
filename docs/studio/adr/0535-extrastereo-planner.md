# ADR 0535 — Extrastereo stereo-widen planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 33.04

## Context

Phase 33 is a keep-size shear, delivery-scale, chromashift, and
stereo-widen suite. Editors need a Web-safe planner that, given
sample rate / channel count / duration plus a caller-declared
difference coefficient `m`, emits a deterministic FFmpeg 7.1.5
`extrastereo` stereo-widen graph, isolated from de-emphasis,
rumble, hiss, mains-hum, and dialogue cleanup, and without
calling `AemphasisPlanner`, `RumbleHighpassPlanner`,
`HissLowpassPlanner`, `MainsHumNotchPlanner`,
`DialogueCleanupPlanner`, stems, `voice_enhance`, or
`fx_chain`, and without reusing preset ids `deemph_*`,
`outdoor_wind_rumble`, `rumble_cut_*`, `hiss_cut_*`, or
`hum_notch_*`. The work belongs in
`packages/studio_audio_dsp/lib/src/extrastereo/`.
`aemphasis/`, `adeclip/`, `declick/`, `edit_join_smooth/`,
`dialogue_cleanup/`, `room_tone/`, `ducking/`,
`loudness_conform/`, `dub_conform/`, `silence_detect.dart`,
`stems/`, `voice_enhance/`, `multicam_sync/`,
`bookend_afade/`, `av_delay/`, `rumble_highpass/`,
`hiss_lowpass/`, `mains_hum_notch/`, and `fx_chain/` were left
untouched. Isolated replay kept dest barrel order (ending in
`aemphasis` after 32.04) and only appended
`export 'src/extrastereo/extrastereo.dart';`. The increment must
stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals; caps use `(1 << 53) - 1`), must not claim a
reserved ADR number in the originating clone, and must not
wire the default workbench (reserved for 33.05 / ADR 0536).
Dest had already moved to
`03b68fe18a0988e5d423b6d9b73f02b473391744` (33.02 / ADR 0533)
since the clone's unique parent
`e3f315f824cdf31b0072417a6bfade556b4f0b98` (Phase 33 plan),
through 33.03 and 33.01; file contents were copied onto the
current tip rather than fast-forwarding or cherry-picking the
clone SHA.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) `extrastereo`
defaults to `m=2.5:c=1`. A bare `extrastereo` is therefore a
real strong widen and changes PCM (peak −30.060426 →
−23.342636 dB on the official 3 s / 48 kHz stereo board);
`report_only` and any no-op path must emit an empty graph and
must never emit that default filter. Apply graphs must write
explicit `m=` and `c=1`. `m=1` is a bit-level identity on this
binary and must not be treated as an applied widen. Mid RMS
stays 514.322381; side RMS scales by `m`. The output pad is
`es_out` and must never reuse `aem_out` / `rhp_out` /
`hlp_out` / `mhn_out`. `dialoguenhance`, `stereowiden`,
`crossfeed`, `bs2b`, `stereotools`, `aemphasis`, and
`highpass` / `lowpass` are not substitutes. Feeding mono into
`extrastereo=m=1.5:c=1` on this box silently upmixes to 2 ch
while keeping 144000 samples / 3.000000 s, so the planner must
reject non-stereo input and emit `copy_source` / an empty
graph rather than waiting for FFmpeg to fail. `c=1` versus
`c=0` was identical even on a +3 dB board that did not clip;
that SHA difference is not a pass condition. s16 round-trip
SHA is likewise not a pass condition.

## Decision

1. **`ExtrastereoPlanner`** accepts a request (or a catalog
   preset) and compiles an `ExtrastereoPlan`. The planner does
   not spawn FFmpeg, does not detect stereo width, does not
   read the clock, and does not use a RNG. Compiled
   `extrastereo` keys are always written in this order: `m`,
   then `c`. Both keys are always emitted on an apply path.
   Apply graphs are labelled `[0:a]…[es_out]` (a non-zero
   input index may change the input pad, never the output
   pad). The planner never emits a bare `extrastereo`, never
   emits `enable=`, and never writes `c=true`. Missing `m`
   with no preset, or `m=1` (identity), yields
   `insufficientExtrastereoSpec` and an empty graph. Values
   outside the legal apply window `1 < m ≤ 10` (including 0,
   negatives, non-finite, or `m > 10`) yield
   `invalidExtrastereoSpec` and an empty graph; the planner
   never clamps. Non-stereo layouts (mono, 2.1, 5.1, or any
   channel count other than 2) yield
   `unsupportedChannelLayout` and an empty graph, even when a
   legal `m` or apply preset is also supplied. Invalid sample
   rate / channel-count geometry / duration / input index
   likewise yield an empty graph plus a stable error
   (`invalid_sample_rate`, `invalid_channel_count`,
   `invalid_duration`, `invalid_input_index`). `report_only`
   emits an empty graph, stays successful, echoes the
   declared or default `m` / `c`, and records the warning
   `report_only_no_filter`. A default `plan()` with no preset
   and no `m` does not silently apply a catalog widen; a
   legal custom `m` without a preset still compiles that `m`
   and attaches `stereo_widen_mild` only as the plan carrier.

2. **Three catalogued presets**:

   - `stereo_widen_mild` —
     `[0:a]extrastereo=m=1.5:c=1[es_out]`
   - `stereo_widen_strong` —
     `[0:a]extrastereo=m=2.5:c=1[es_out]`
   - `report_only` — empty filter graph; warning
     `report_only_no_filter`; echoes `m` / `c`

   `m=2.5` is this binary's default; the strong graph must
   still write `m=2.5:c=1` rather than a bare `extrastereo`.
   State and preset ids stay isolated from aemphasis / rumble
   / hiss / hum / dialogue-cleanup keys.

3. **`studio_audio_dsp.dart`** on dest keeps the existing
   order and appends only
   `export 'src/extrastereo/extrastereo.dart';`
   after `aemphasis`. This module only **plans a
   caller-declared `extrastereo` widen path**; it does not
   replace de-emphasis, rumble highpass, hiss lowpass,
   mains-hum notch, or dialogue cleanup, and it does not use
   `dialoguenhance` or `stereowiden` as stand-ins.

4. **`tools/local_render_ai/extrastereo_e2e.sh`**
   (mode `100755`) synthesizes 3.000 s / 48 kHz / 2 ch lavfi
   sines (L 440 Hz / R 880 Hz, each −12 dB) plus a matching
   1 ch bed, compiles the catalog, empty-spec, `m=1`, and
   mono graphs without launching FFmpeg from the planner,
   applies the graphs with `/usr/bin/ffmpeg` 7.1.5 as
   `pcm_s16le`, and measures layout, sample count, duration,
   mid / side RMS, peak dB, WAV SHA, and PCM identity for
   `report_only` / empty / `m=1` / mono `copy_source`.
   Temporary media lives under
   `STUDIO_P33_EXTRASTEREO_E2E_DIR` (default
   `/tmp/studio_p33_extrastereo`) and is removed on exit. The
   official script was not modified for this replay.

## Consequences

- New `lib/src/extrastereo/` sources and
  `test/extrastereo_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p33-extrastereo` @
  `9286ec542df03067b9965df0cd0d46de05310966` onto dest HEAD
  `03b68fe18a0988e5d423b6d9b73f02b473391744` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_audio_dsp` test count
  before replay was **445**:

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **463/463**
    (live dest baseline 445 + **18**)
  - `STUDIO_P33_EXTRASTEREO_E2E_DIR=/tmp/studio_p33_extrastereo.UFAh1z bash tools/local_render_ai/extrastereo_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified.
    Unique workdir cleaned on exit. Applied mild / strong
    paths held 48000 Hz / 2 ch / 3.000000 s / 144000 samples
    (duration error 0 samples).
    - Source stereo SHA
      `e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187`,
      peak **−30.060426 dB**, mid RMS **514.322381**, side
      RMS **514.322391**
    - `stereo_widen_mild`: mid RMS **514.322381** held; side
      RMS **771.515952** (×1.500063); peak **−27.548999 dB**
      (up **2.511427 dB**); WAV SHA
      `2b5e917e8d139185ba5cd77c09a999139da634f76c4880dd255090406ecdc5aa`;
      graph
      `[0:a]extrastereo=m=1.5:c=1[es_out]`
    - `stereo_widen_strong`: mid RMS **514.322381** held;
      side RMS **1285.773708** (×2.499937); peak
      **−23.342636 dB** (up **6.717790 dB**); WAV SHA
      `174966a9eae8bd4a3b62f380577e9cd6808df2fbb3c5ef658d7f6e7343732ea3`;
      graph
      `[0:a]extrastereo=m=2.5:c=1[es_out]`
    - `report_only` / empty spec / `m=1`: empty graph;
      `copy_source` PCM bitwise identical to the stereo
      source; `m=1` and empty spec recorded
      `insufficientExtrastereoSpec`; `report_only` recorded
      `report_only_no_filter`
    - Mono: empty graph, `unsupportedChannelLayout`;
      `copy_source` stayed 1 ch / 48000 / 144000 /
      3.000000 s; no widen graph emitted

    No bare `extrastereo` was emitted as an applied graph.
    Applied graphs were the locked `extrastereo=m=1.5:c=1` /
    `m=2.5:c=1`, not `dialoguenhance` / `stereowiden`, and
    contained no `enable=`. Temporary workdirs were removed;
    the repo had no leftover media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no bare `extrastereo` as `report_only` or a
  no-op, `m=1` treated as identity / insufficient rather
  than applied, pad name locked to `es_out` (never
  `aem_out` / `rhp_out` / `hlp_out` / `mhn_out`), no
  `enable=`, no `dialoguenhance` / `stereowiden` /
  `crossfeed` / `bs2b` / `stereotools` / `aemphasis` /
  `highpass` stand-ins, no `c=1` versus `c=0` SHA
  difference and no s16 round-trip SHA as a pass condition,
  non-stereo rejected before FFmpeg's silent mono upmix, no
  reuse of aemphasis / rumble / hiss / hum /
  dialogue-cleanup planners or preset ids, must-not-modify
  trees including `aemphasis/`, `rumble_highpass/`,
  `hiss_lowpass/`, `mains_hum_notch/`, `dialogue_cleanup/`,
  and `fx_chain/` untouched, public 87-task counts stay
  0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `9286ec542df03067b9965df0cd0d46de05310966`, unmodified,
  push URL DISABLED. Sibling clones left at
  `/workspace/studio-p33-shear` `16dea208`,
  `/workspace/studio-p33-delivery-scale` `cca0243a`, and
  `/workspace/studio-p33-chromashift` `4717c7b4`. No other
  Phase 33 increments were replayed in this commit, and
  33.05 workbench assembly was not started. This commit
  writes only ADR 0535. ADR 0536 remains reserved and
  unwritten (0532 / 0533 / 0534 already exist).
