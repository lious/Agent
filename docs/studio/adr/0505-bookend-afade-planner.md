# ADR 0505 — Bookend afade planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 27.04

## Context

Phase 27 is a master-delivery bookend and finish-polish suite:
single-stream video bookend fades, persistent delivery watermark,
Kelvin white-balance apply, and program-level audio bookend
fades. Editors need a Web-safe planner that, given sample rate /
channels / program duration plus caller-declared fade-in /
fade-out lengths and an `afade` curve, emits a deterministic
FFmpeg 7.1.5 program-edge `afade` graph without inventing
fade-detection timestamps, without substituting cut-point
`acrossfade` / cut-point `afade`, pulse `adeclick`, limiter-repair
`adeclip`, `loudnorm`, `limiter`, `adelay`, or room-tone bed
fades, and without replacing 27.01 video bookend fade. The work
belongs in `packages/studio_audio_dsp/lib/src/bookend_afade/`.
`adeclip/`, `declick/`, `edit_join_smooth/`, `dialogue_cleanup/`,
`room_tone/`, `ducking/`, `loudness_conform/`, `dub_conform/`,
`silence_detect.dart`, `stems/`, `voice_enhance/`, and
`multicam_sync/` were left untouched. Isolated replay kept dest
barrel order (ending in `adeclip` after 26.04) and only appended
`export 'src/bookend_afade/bookend_afade.dart';`. The increment
must stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals; caps use `(1 << 53) - 1`), must not claim a
reserved ADR number in the originating clone, and must not wire
the default workbench (reserved for 27.05).

## Decision

1. **`BookendAfadePlanner`** accepts a `BookendAfadeInput` and an
   optional `BookendAfadePreset` / `BookendAfadePresetId`, and
   compiles a `BookendAfadePlan` with a `BookendAfadeFilterSpec`
   and warnings / errors. Compiled keys are emitted in this
   order: `type`, `start_time`, `duration`, `curve`. The output
   pad is always `ba_out` when a graph is present. When
   fade-in + fade-out exceed program length the planner returns
   an empty graph and error code
   `fade_exceeds_program_duration` (no silent clamp that would
   invent a shortened fade). The planner does not spawn FFmpeg,
   does not forge fade-detection timestamps, does not read the
   clock, and does not use a RNG. `report_only` emits an empty
   graph, warns `report_only_no_fade`, and leaves PCM unchanged.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5 `ffmpeg -h filter=afade`
   (`type`/`t` in|out; `start_time`/`st`; `duration`/`d`;
   `curve` includes `tri` / `hsin` / `exp` / …, default `tri`):

   - `soft_hsin_inout` — 0.50 s in + 0.50 s out, `curve=hsin`
   - `linear_tri_inout` — 0.50 s in + 0.50 s out, `curve=tri`
   - `music_exp_out` — 0 in + 1.50 s out, `curve=exp`
   - `report_only` — empty filter graph; PCM unchanged
     (stores 0.50/0.50/`hsin` for documentation only)

3. **`studio_audio_dsp.dart`** on dest keeps the existing order
   and appends only
   `export 'src/bookend_afade/bookend_afade.dart';` after
   `adeclip`. This module only **plans program-edge audio
   bookend fades**; it does not replace cut-join smooth,
   room-tone, adeclip, or declick.

4. **`tools/local_render_ai/bookend_afade_e2e.sh`** (mode
   `100755`) synthesizes a 3.000 s / 48 kHz / 1000 Hz sine at
   amp 0.80, plans and renders `soft_hsin_inout`,
   `music_exp_out`, and `report_only` with real FFmpeg 7.1.5,
   and measures start/mid/end peaks, fundamental frequency, and
   `report_only` PCM bitwise identity. Workdir defaults to
   `/tmp/studio_p27_bookend_afade_e2e` and may be overridden via
   `STUDIO_P27_BOOKEND_AFADE_E2E_DIR`; the directory is removed
   on exit.

## Consequences

- New `lib/src/bookend_afade/` sources and
  `test/bookend_afade_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p27-bookend-afade` @
  `e135ef4ea6464f8287d84004edf8ac422d14130b` onto dest HEAD
  `c1f72d5a72ef44ebc803cad28e8bf9c9e5618a36` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_audio_dsp` test count
  before replay was **355**:

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **367/367**
    (live dest baseline 355 + **12/12** in
    `bookend_afade_test.dart`)
  - `bash tools/local_render_ai/bookend_afade_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`) with unique
    `STUDIO_P27_BOOKEND_AFADE_E2E_DIR`. The official script was
    not modified. Source peaks start/mid/end **0.8000**;
    duration 3.000 s:
    - `soft_hsin_inout`: start/end **0.0492/0.0492**, mid
      **0.8000**
    - `music_exp_out`: start/end **0.8000/0.0000**, mid
      **0.8000**
    - fundamental frequency **1000.0 Hz** on source / soft /
      music
    - `report_only`: empty graph; PCM bitwise identical to
      source
    Temporary workdirs were removed; the repo had no leftover
    media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `acrossfade` / `adeclick` / `adeclip` /
  `loudnorm` / `limiter` / `adelay` / room-tone bed stand-ins,
  public 87-task counts stay 0/62/12/13 (XD 0/8/1/1),
  LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `e135ef4ea6464f8287d84004edf8ac422d14130b`, unmodified, push
  URL DISABLED.
