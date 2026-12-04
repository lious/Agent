# ADR 0515 — Standalone rumble highpass planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 29.04

## Context

Phase 29 is a deskew, delivery-flip, deband, and rumble-cleanup
suite. Editors need a Web-safe planner that, given sample rate /
channel count / program duration plus a caller-declared low-frequency
cutoff, emits a deterministic FFmpeg 7.1.5 `highpass` graph with a
rumble-band cutoff (not the filter default of 3000 Hz), without
inventing rumble detection, without reading a dialogue-cleanup
diagnostic profile, and without substituting `afftdn`, pulse
`adeclick`, limiter-repair `adeclip`, cut-point `acrossfade` /
`afade`, program bookend `afade`, `loudnorm`, `adelay`, room-tone
beds, or the embedded highpass inside `DialogueCleanupPlanner` /
stems / voice_enhance / fx_chain. The occupied dialogue-cleanup
preset id `outdoor_wind_rumble` must not be reused. Invalid or
zero cutoff must yield an empty graph plus an explicit error, never
a silent `highpass=f=0` or a clamp of 0 up to 20 Hz presented as a
successful apply path. The work belongs in
`packages/studio_audio_dsp/lib/src/rumble_highpass/`. `adeclip/`,
`declick/`, `edit_join_smooth/`, `dialogue_cleanup/`, `room_tone/`,
`ducking/`, `loudness_conform/`, `dub_conform/`,
`silence_detect.dart`, `stems/`, `voice_enhance/`,
`multicam_sync/`, `bookend_afade/`, `av_delay/`, and `fx_chain/`
were left untouched. Isolated replay kept dest barrel order
(ending in `av_delay` after 28.04) and only appended
`export 'src/rumble_highpass/rumble_highpass.dart';`. The
increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 29.05). Dest had already moved past the clone's
unique parent `b9fd4e7` through 29.02 / ADR 0513
(`9fefb639b0ae87fdb27f2d84aed2b72fb45c54df`), so file contents
were copied onto the current tip rather than fast-forwarding the
clone SHA.

## Decision

1. **`RumbleHighpassPlanner`** accepts a `RumbleHighpassInput` and
   an optional `RumbleHighpassPreset` / `RumbleHighpassPresetId`,
   and compiles a `RumbleHighpassPlan` with a
   `RumbleHighpassFilterSpec` and warnings / errors. The output
   pad is always `rhp_out` when a graph is present. Compiled
   `highpass` keys are always written in this order: `f`, then
   `poles`, then `mix` (short name `f`; long names `poles` and
   `mix`). Canonical filter numbers use a trailing `.0` for exact
   integers. The planner does not spawn FFmpeg, does not forge
   rumble-detection timestamps, does not read a dialogue-cleanup
   diagnostic, does not read the clock, and does not use a RNG.
   `report_only` emits an empty graph, warns
   `report_only_no_filter`, stores applied cutoff 0 Hz for
   inspection, and leaves PCM unchanged. A finite cutoff inside
   (0, 20) or (200, +inf) Hz is clamped to the inclusive rumble
   apply range [20, 200] Hz with warning `cutoff_clamped` and
   still produces a graph. Zero or non-finite cutoff (`<= 0`,
   NaN/Inf) returns an empty graph and error `invalid_cutoff`;
   it is never silently clamped up to 20 Hz and never emits
   `highpass=f=0` as a success path. Invalid poles or non-finite
   mix likewise return an empty graph with `invalid_poles` /
   `invalid_mix`. Mix is otherwise clamped to 0..1 with warning
   `mix_clamped`. Highpass does not change duration; expected
   output duration equals program duration.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5
   `ffmpeg -h filter=highpass` (`frequency`/`f` `<double>` 0 to
   999999, default **3000**; `poles`/`p` `<int>` 1 to 2, default
   2; `mix`/`m` `<double>` 0 to 1, default 1). The planner never
   emits the 3000 Hz default, never emits `width_type`/`width`/
   `channels`/`normalize`/`transform`/`precision`/`blocksize`,
   and never writes timeline `enable=` expressions. Locked graph
   shape:
   `[0:a]highpass=f=<Hz>:poles=<n>:mix=<mix>[rhp_out]`.

   - `rumble_cut_40` —
     `[0:a]highpass=f=40.0:poles=2:mix=1.0[rhp_out]`
   - `rumble_cut_80` —
     `[0:a]highpass=f=80.0:poles=2:mix=1.0[rhp_out]`
   - `rumble_cut_120` —
     `[0:a]highpass=f=120.0:poles=2:mix=1.0[rhp_out]`
   - `report_only` — empty filter graph + warning
     `report_only_no_filter`

3. **`studio_audio_dsp.dart`** on dest keeps the existing order
   and appends only
   `export 'src/rumble_highpass/rumble_highpass.dart';` after
   `av_delay`. This module only **plans a caller-declared
   standalone rumble highpass**; it does not replace
   dialogue cleanup, stems, voice enhance, or the fx-chain EQ.

4. **`tools/local_render_ai/rumble_highpass_e2e.sh`** (mode
   `100755`) synthesizes a 3.000 s / 48 kHz stereo bed
   (25 Hz rumble + 1000 Hz mid), plans all four presets, renders
   the three applying graphs with real FFmpeg 7.1.5, and measures
   low-band energy (15–35 Hz, both-channel average) and mid-peak
   retention versus the source. Temporary media lives under
   `STUDIO_P29_RUMBLE_HIGHPASS_E2E_DIR` when set, otherwise
   `/tmp/studio_p29_rumble_highpass_e2e`, and is removed on exit.
   The official script was not modified for this replay; a unique
   workdir was supplied via the existing env var.

## Consequences

- New `lib/src/rumble_highpass/` sources and
  `test/rumble_highpass_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals (caps use `(1 << 53) - 1`).
  Shared validation helpers are imported from existing
  `fx_chain/fx_units.dart` and `loudness/canonical_json.dart`;
  those trees were not modified and no fx-chain / dialogue-cleanup
  planner APIs are invoked as a stand-in.
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p29-rumble-highpass` @
  `84a5f054cf05a2b3d09757eca58df7bdf9e4c272` onto dest HEAD
  `9fefb639b0ae87fdb27f2d84aed2b72fb45c54df` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_audio_dsp` test count before
  replay was **377**:

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **391/391**
    (live dest baseline 377 + **14/14** in
    `rumble_highpass_test.dart`)
  - `bash tools/local_render_ai/rumble_highpass_e2e.sh` with
    unique `STUDIO_P29_RUMBLE_HIGHPASS_E2E_DIR`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified. Source
    bed 3.000000 s / 48000 Hz / 2 ch, 144000 samples,
    25 Hz rumble + 1000 Hz mid. All applying outputs and
    `report_only` keep 48000 Hz / 2 ch / 3.000000 s. Low-band
    energy (15–35 Hz) relative to source:
    - `rumble_cut_40`: ratio **0.1321** (mid-peak ratio 0.9999)
    - `rumble_cut_80`: ratio **0.0094** (mid-peak ratio 0.9999)
    - `rumble_cut_120`: ratio **0.0019** (mid-peak ratio 0.9998)
    - `report_only`: empty graph + `report_only_no_filter`;
      PCM bit-identical to the source
    Temporary workdirs were removed; the repo had no leftover
    media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44** (existing
    `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`)

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `afftdn` / `adeclick` / `adeclip` / `acrossfade` /
  `afade` / `loudnorm` / `adelay` / room-tone stand-ins, no
  3000 Hz default, no `outdoor_wind_rumble` reuse, no rumble
  auto-detect, must-not-modify trees untouched, public 87-task
  counts stay 0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `84a5f054cf05a2b3d09757eca58df7bdf9e4c272`, unmodified, push
  URL DISABLED.
