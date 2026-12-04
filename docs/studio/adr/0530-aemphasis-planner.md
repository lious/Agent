# ADR 0530 — Aemphasis de-emphasis planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 32.04

## Context

Phase 32 is an inverse-telecine, delivery-fillborders, chroma-NR,
and de-emphasis suite. Editors need a Web-safe planner that, given
sample rate / channel count / duration plus a caller-declared
emphasis curve and mode, emits a deterministic FFmpeg 7.1.5
`aemphasis` reproduction (de-emphasis) graph, isolated from
rumble, hiss, mains-hum, and dialogue cleanup, and without
calling `DialogueCleanupPlanner`, stems, `voice_enhance`,
`fx_chain`, `RumbleHighpassPlanner`, `HissLowpassPlanner`, or
`MainsHumNotchPlanner`, and without reusing preset ids
`outdoor_wind_rumble`, `rumble_cut_*`, `hiss_cut_*`, or
`hum_notch_*`. The work belongs in
`packages/studio_audio_dsp/lib/src/aemphasis/`.
`adeclip/`, `declick/`, `edit_join_smooth/`,
`dialogue_cleanup/`, `room_tone/`, `ducking/`,
`loudness_conform/`, `dub_conform/`, `silence_detect.dart`,
`stems/`, `voice_enhance/`, `multicam_sync/`,
`bookend_afade/`, `av_delay/`, `rumble_highpass/`,
`hiss_lowpass/`, `mains_hum_notch/`, and `fx_chain/` were left
untouched. Isolated replay kept dest barrel order (ending in
`mains_hum_notch` after 31.04) and only appended
`export 'src/aemphasis/aemphasis.dart';`. The increment must
stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals; caps use `(1 << 53) - 1`), must not claim a
reserved ADR number in the originating clone, and must not
wire the default workbench (reserved for 32.05 / ADR 0531).
Dest had already moved to
`efcbcd7bb403e99dc8985a95796cd41bd9bec82b` (32.02 / ADR 0528)
since the clone's unique parent
`c129671da1fcfbdbcb7d4c11ee90603dcc206de0` (Phase 32 plan);
file contents were copied onto the current tip rather than
fast-forwarding or cherry-picking the clone SHA.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) `aemphasis`
defaults to `mode=reproduction` and `type=cd`. A bare
`aemphasis` is therefore a real CD de-emphasis and changes
PCM; `report_only` and any no-op path must emit an empty
graph and must never emit that default filter. Apply graphs
must write explicit `mode=reproduction` and `type=…`. The
output pad is `aem_out` and must never reuse `rhp_out` /
`hlp_out` / `mhn_out`. `highpass`, `lowpass`, `treble`,
`bass`, `equalizer`, `dialoguenhance`, and related filters
are not substitutes. A production+reproduction s16 round-trip
is not bit-exact on this binary and must not be used as a
pass condition. This increment does not offer
`mode=production` as an apply preset; an explicit production
request yields `production_mode_unsupported` and an empty
graph.

## Decision

1. **`AemphasisPlanner`** accepts a request (or a catalog
   preset) and compiles an `AemphasisPlan`. The planner does
   not spawn FFmpeg, does not detect a pre-emphasis curve,
   does not read the clock, and does not use a RNG. Compiled
   `aemphasis` keys are always written in this order: `mode`,
   then `type`. Apply graphs are labelled `[0:a]…[aem_out]`
   (a non-zero input index may change the input pad, never
   the output pad). The planner never emits a bare
   `aemphasis`, never emits `enable=`, and does not write
   `level_in` / `level_out` (the 7.1.5 defaults of 1 are
   already bit-identical to an explicit `1` and are left
   implicit). Unknown types yield `invalidEmphasisType` and
   an empty graph. Missing, blank, or unknown mode yields
   `insufficientEmphasisSpec` and an empty graph. Invalid
   sample rate / channel count / duration / input index
   likewise yield an empty graph plus a stable error
   (`invalid_sample_rate`, `invalid_channel_count`,
   `invalid_duration`, `invalid_input_index`). `report_only`
   emits an empty graph, stays successful, echoes the
   declared type and mode, and records the warning
   `report_only_no_filter`.

2. **Five catalogued presets** (the plan required at least
   `deemph_cd`, `deemph_riaa`, `deemph_75fm`, and
   `report_only`; the extra `deemph_50fm` is isolated and
   documented):

   - `deemph_cd` —
     `[0:a]aemphasis=mode=reproduction:type=cd[aem_out]`
   - `deemph_riaa` —
     `[0:a]aemphasis=mode=reproduction:type=riaa[aem_out]`
   - `deemph_75fm` —
     `[0:a]aemphasis=mode=reproduction:type=75fm[aem_out]`
   - `deemph_50fm` —
     `[0:a]aemphasis=mode=reproduction:type=50fm[aem_out]`
   - `report_only` — empty filter graph; warning
     `report_only_no_filter`; echoes type/mode

   A default `plan()` with no preset id uses `deemph_cd` and
   still emits the locked explicit CD graph, never a bare
   `aemphasis`. State and preset ids stay isolated from
   rumble / hiss / hum / dialogue-cleanup keys.

3. **`studio_audio_dsp.dart`** on dest keeps the existing
   order and appends only
   `export 'src/aemphasis/aemphasis.dart';`
   after `mains_hum_notch`. This module only **plans a
   caller-declared `aemphasis` reproduction path**; it does
   not replace rumble highpass, hiss lowpass, mains-hum
   notch, or dialogue cleanup.

4. **`tools/local_render_ai/aemphasis_e2e.sh`**
   (mode `100755`) synthesizes 3.000 s / 48 kHz / 2 ch sine
   beds at 8 kHz and 1 kHz, compiles the catalog and
   `report_only` graphs without launching FFmpeg from the
   planner, applies the graphs with `/usr/bin/ffmpeg` 7.1.5
   as `pcm_s16le`, and measures peak dB (8 kHz via a narrow
   bandpass), layout, sample count, duration, and PCM
   identity for `report_only`. Temporary media lives under
   `STUDIO_P32_AEMPHASIS_E2E_DIR` (default
   `/tmp/studio_p32_aemphasis`) and is removed on exit. The
   official script was not modified for this replay.

## Consequences

- New `lib/src/aemphasis/` sources and
  `test/aemphasis_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p32-aemphasis` @
  `f8ab1ba51b7a0a9fdfc3853c0ce9f88343c57e64` onto dest HEAD
  `efcbcd7bb403e99dc8985a95796cd41bd9bec82b` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_audio_dsp` test count
  before replay was **426**:

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **445/445**
    (live dest baseline 426 + **19/19** in
    `aemphasis_test.dart`)
  - `STUDIO_P32_AEMPHASIS_E2E_DIR=/tmp/studio_p32_aemphasis_e2e_parent.gkPnv5 bash tools/local_render_ai/aemphasis_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified.
    Unique workdir cleaned on exit. Every applied path and
    `report_only` held 48000 Hz / 2 ch / 3.000000 s /
    144000 samples (duration error 0 samples).
    - `deemph_cd` 8 kHz: **−22.325647 → −27.950057 dB**,
      drop **5.624410 dB** (plan ~5.62 dB)
    - `deemph_cd` 1 kHz: **−21.075762 → −21.078763 dB**,
      delta **−0.003001 dB** (holds; tighter than the
      plan's earlier ~0.006 dB single-tone probe)
    - `deemph_riaa` / `deemph_75fm` / `deemph_50fm`: layout
      preserved and 8 kHz PCM changed (smoke)
    - `report_only`: empty graph, warning
      `report_only_no_filter`; PCM bitwise identical to the
      8 kHz source; no `aemphasis` emitted
    No bare `aemphasis` was emitted, and 1 kHz was not
    pulled down. Temporary workdirs were removed; the repo
    had no leftover media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no bare `aemphasis` as `report_only` or a no-op,
  pad name locked to `aem_out` (never `rhp_out` / `hlp_out` /
  `mhn_out`), no `enable=`, no `highpass` / `lowpass` /
  `dialoguenhance` stand-ins, no production+reproduction s16
  round-trip SHA as a pass condition, no reuse of rumble /
  hiss / hum / dialogue-cleanup planners or preset ids,
  must-not-modify trees including `rumble_highpass/`,
  `hiss_lowpass/`, `mains_hum_notch/`, `dialogue_cleanup/`,
  and `fx_chain/` untouched, public 87-task counts stay
  0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `f8ab1ba51b7a0a9fdfc3853c0ce9f88343c57e64`, unmodified,
  push URL DISABLED. No other Phase 32 increments were
  replayed in this commit, and 32.05 workbench assembly was
  not started. ADR numbers 0527, 0529, and 0531 remain
  reserved and unwritten (0528 already exists from 32.02).
