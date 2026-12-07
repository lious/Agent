# ADR 0545 — Apad program-silence pad planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 35.04

## Context

Phase 35 is an edge-preserving soft-blur, delivery black
duration-pad, selective color-hold, and program audio
silence-pad suite. Editors need a Web-safe planner that,
given sample rate / channel count / duration plus a
caller-declared or catalogued `pad_dur` or `whole_dur`,
emits a deterministic FFmpeg 7.1.5 `apad` graph that appends
silence to a declared length, isolated from dynamic loudness,
stereo widen, de-emphasis, rumble, hiss, mains-hum, and
dialogue cleanup, and without calling `DynaudnormPlanner`,
`ExtrastereoPlanner`, `AemphasisPlanner`,
`RumbleHighpassPlanner`, `HissLowpassPlanner`,
`MainsHumNotchPlanner`, `DialogueCleanupPlanner`,
`loudness_conform`, or `platform_loudness`, and without
reusing pads `dn_out` / `es_out` / `aem_out` / `mhn_out` /
`rhp_out` / `hlp_out`. The work belongs in
`packages/studio_audio_dsp/lib/src/apad/`.
`dynaudnorm/`, `extrastereo/`, `aemphasis/`, `adeclip/`,
`declick/`, `edit_join_smooth/`, `dialogue_cleanup/`,
`room_tone/`, `ducking/`, `loudness_conform/`,
`dub_conform/`, `silence_detect.dart`, `stems/`,
`voice_enhance/`, `multicam_sync/`, `bookend_afade/`,
`av_delay/`, `rumble_highpass/`, `hiss_lowpass/`,
`mains_hum_notch/`, and `fx_chain/` were left untouched.
Isolated replay kept dest barrel order (ending in
`dynaudnorm` after 34.04) and only appended
`export 'src/apad/apad.dart';`. The increment must stay
Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals; caps use `(1 << 53) - 1`), must not claim
a reserved ADR number in the originating clone, and must
not wire the default workbench (reserved for 35.05 / ADR
0546). Dest had already moved through 35.03 / ADR 0544 and
35.02 / ADR 0543 to
`a111a59ab1d520a40a51d84ef57ae0189d87997e` since the
clone's unique parent
`56ad24c829a9fe8f9b548cda92bd2e1a006d2348` (Phase 35
plan); file contents were copied onto the current tip
rather than cherry-picking or fast-forwarding the clone
SHA `e2840973920173564e9a91986bca5722484a323f`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) has traps
that this increment must not treat as a pass:

- Bare `apad` (no `pad_dur` / `whole_dur`) **pads forever**
  until an outer `-t`. Even truncating to 5.000 s is not a
  legal applied pass and must never be emitted.
- `pad_dur=0` is bit-level identity with the official 3 s /
  48 kHz stereo board (SHA still
  `e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187`)
  and must never count as applied proof or as
  `report_only`.
- Applied graphs write exactly one of `pad_dur=` or
  `whole_dur=` (never both, never `pad_len` /
  `whole_len` as the catalog path). Exact integers have no
  trailing `.0`. The output pad is `ap_out` and must never
  reuse `dn_out` / `es_out` / `aem_out` / `mhn_out` /
  `rhp_out` / `hlp_out`. The planner never emits `enable=`.
- On the 3 s board, `apad=pad_dur=1` and
  `apad=whole_dur=4` are bit-identical (4.000000 s /
  192000 samples, WAV SHA
  `90e5e68e92e18cb1a144386ca727d91fee0e73ef73c942acdfce7df37fa1e1dd`,
  first 144000 samples equal the source, last 48000 all
  zeros). Prefer time-based `pad_dur` over `pad_len=48000`
  even when they match on this board.
- `loudnorm`, `dynaudnorm`, `alimiter`, and `atrim` are not
  substitutes. Ducking's internal fixed
  `apad=pad_dur=1.0` is a sidechain helper, not this
  workbench tool. A one-shot `loudnorm` on this binary
  upsamples 48 kHz to **192000** and is not a pass.

A missing pad declaration (no preset and no legal
`pad_dur`/`whole_dur`), or `pad_dur=0`, yields
`insufficientApadSpec` and an empty graph. Negative /
non-finite values, mixing `pad_dur` with `whole_dur`, or
`whole_dur` ≤ source duration yields
`invalidApadSpec` and an empty graph; values are not
clamped. Isolated state keys are `audioPad*` /
`p35-apad-*`, not `dynaudNorm*` / `extraStereo*` /
`cleanup*` keys. The workbench default is `apad_1s`.
Acceptance measures WAV SHA, duration, sample counts,
head identity, and trailing-zero counts (not
decoder-expanded PCM views alone).

`report_only` must be an empty graph that echoes the
declared pad / whole duration and source duration, never a
default or bare `apad`.

## Decision

1. **`ApadPlanner`** accepts an `ApadInput` plus optional
   preset / preset id and compiles an `ApadPlan`. The
   planner does not spawn FFmpeg, does not invent a pad
   duration, does not read the clock, and does not use a
   RNG. Catalog applied graphs write exactly one of
   `pad_dur=` or `whole_dur=`, include `[0:a]` /
   `[ap_out]`, and never emit `enable=` or a bare `apad`.
   A missing pad with no preset, or `pad_dur=0`, yields
   `insufficientApadSpec` and an empty graph. Invalid
   values yield `invalidApadSpec` and an empty graph;
   values are not clamped. Sample rate and channel count
   are preserved. Mono and stereo are accepted.
   `report_only` echoes the declared parameters and emits
   an empty graph with a report-only warning.

2. **Two catalogued applied presets plus `report_only`.**
   Locked applied graphs. Workbench default is `apad_1s`.

   - `apad_1s` —
     `[0:a]apad=pad_dur=1[ap_out]`
     → 4.000000 s / 192000 samples on the 3 s board
   - `apad_whole_4s` —
     `[0:a]apad=whole_dur=4[ap_out]`
     → same duration / WAV SHA on the 3 s board
   - `report_only` — empty filter graph; echoes the
     declared pad/whole duration and source duration

3. **`studio_audio_dsp.dart`** on dest keeps the existing
   order and appends only
   `export 'src/apad/apad.dart';`
   after `dynaudnorm`. This module only **plans a
   caller-declared program silence pad**; it does not
   replace `dynaudnorm/`, `extrastereo/`, `aemphasis/`,
   rumble/hiss/hum, or dialogue cleanup, and it does not
   reuse ducking's fixed `pad_dur=1.0`.

4. **`tools/local_render_ai/apad_e2e.sh`**
   (mode `100755`) synthesizes the official stereo board
   (joined 440/880 Hz sines at −12 dB, 3.000 s / 48 kHz /
   2 ch), compiles the catalog graphs without launching
   FFmpeg from the planner, applies the graphs with
   `/usr/bin/ffmpeg` 7.1.5, and measures WAV SHA,
   duration, sample counts, head identity, and trailing
   zeros. Bare `apad`, `loudnorm`, `dynaudnorm`,
   `alimiter`, and `atrim` are treated as forbidden
   contrasts / hard failures, not a pass. Temporary media
   lives under a unique directory (or
   `STUDIO_P35_APAD_E2E_DIR` when set) and is removed on
   exit. The official script was not modified for this
   replay.

## Consequences

- New `lib/src/apad/` sources and `test/apad_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max
  literals (caps use `(1 << 53) - 1`).
- This increment does not wire apad into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p35-apad` @
  `e2840973920173564e9a91986bca5722484a323f` onto dest HEAD
  `a111a59ab1d520a40a51d84ef57ae0189d87997e` in
  `/workspace/agent-foundation-20261125` (2026-12-07,
  Asia/Shanghai). Live dest `studio_audio_dsp` test count
  before replay was **481**:

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **498/498**
    (live dest baseline 481 + **17/17** in
    `apad_test.dart`)
  - `bash tools/local_render_ai/apad_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified.
    Workdir under
    `STUDIO_P35_APAD_E2E_DIR=/tmp/studio_p35_apad_verify`.
    - Source: 2 ch / 48000 / 144000 / 3.000000 s, WAV SHA
      `e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187`.
    - `apad_1s` graph
      `[0:a]apad=pad_dur=1[ap_out]`: 2 ch / 48000 /
      192000 / 4.000000 s; head 144000 bit-identical to
      source; tail 48000 frames all zeros; WAV SHA
      `90e5e68e92e18cb1a144386ca727d91fee0e73ef73c942acdfce7df37fa1e1dd`.
    - `apad_whole_4s` graph
      `[0:a]apad=whole_dur=4[ap_out]`: same duration /
      sample count / SHA / head identity / trailing zeros
      on this 3 s board.
    - `report_only` / empty-spec / `pad_dur=0`: empty
      graph, copy_source, bitwise identical to source;
      empty / zero error `insufficientApadSpec`.
    - Applied graphs use pad `ap_out`, no bare `apad`, no
      `enable=`, not `loudnorm` / `dynaudnorm` /
      `alimiter`.

- `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
  untouched. Public 87-task counts stay `0/62/12/13`.
  SQLite `user_version = 9`, frozen tests, and
  `remainingAcceptance` untouched. No Phase 35 ADR other
  than this 0545 was written in this commit (0542 / 0546
  remain reserved; 0543 and 0544 already exist). Teammate
  clone `/workspace/studio-p35-apad` was left untouched at
  `e2840973920173564e9a91986bca5722484a323f`. Colorhold
  clone remains
  `ee19c2cfa0c421847b67c8a40820a4a22a2df362`; delivery-
  black-pad clone remains
  `e5d9a27b2db2c8f11404973c15e418581fc82327`.
