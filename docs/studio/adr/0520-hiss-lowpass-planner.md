# ADR 0520 — Standalone hiss lowpass planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 30.04

## Context

Phase 30 is an expand-rotate, photosensitivity, deblock, and
hiss-cleanup suite. Editors need a Web-safe planner that, given
sample rate / channel count / program duration plus a
caller-declared high-frequency cutoff, emits a deterministic
FFmpeg 7.1.5 `lowpass` graph with a hiss-band cutoff (not the
filter default of 500 Hz), without inventing hiss detection,
without reading a dialogue-cleanup diagnostic profile, and
without substituting `highpass`, `afftdn`, `deesser`, pulse
`adeclick`, limiter-repair `adeclip`, cut-point `acrossfade` /
`afade`, program bookend `afade`, `loudnorm`, `adelay`, room-tone
beds, the embedded lowpass inside `DialogueCleanupPlanner` /
stems / voice_enhance / fx_chain, or `RumbleHighpassPlanner`.
The occupied dialogue-cleanup preset id `outdoor_wind_rumble`
and the rumble highpass ids `rumble_cut_40` / `rumble_cut_80` /
`rumble_cut_120` must not be reused. Invalid or zero cutoff must
yield an empty graph plus an explicit error, never a silent
`lowpass=f=0` or a clamp of 0 up to 6000 Hz presented as a
successful apply path. The work belongs in
`packages/studio_audio_dsp/lib/src/hiss_lowpass/`. `adeclip/`,
`declick/`, `edit_join_smooth/`, `dialogue_cleanup/`, `room_tone/`,
`ducking/`, `loudness_conform/`, `dub_conform/`,
`silence_detect.dart`, `stems/`, `voice_enhance/`,
`multicam_sync/`, `bookend_afade/`, `av_delay/`,
`rumble_highpass/`, and `fx_chain/` were left untouched. Isolated
replay kept dest barrel order (ending in `rumble_highpass` after
29.04) and only appended
`export 'src/hiss_lowpass/hiss_lowpass.dart';`. The increment
must stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals; caps use `(1 << 53) - 1`), must not claim a
reserved ADR number in the originating clone, and must not wire
the default workbench (reserved for 30.05). Dest was still at
the clone's unique parent
`b527646ae13d4deae076101f1744f2efe8002fbb` (Phase 30 plan);
file contents were copied onto that tip rather than
fast-forwarding the clone SHA.

## Decision

1. **`HissLowpassPlanner`** accepts a `HissLowpassInput` and an
   optional `HissLowpassPreset` / `HissLowpassPresetId`, and
   compiles a `HissLowpassPlan` with a `HissLowpassFilterSpec`
   and warnings / errors. The output pad is always `hlp_out`
   when a graph is present. Compiled `lowpass` keys are always
   written in this order: `f`, then `poles`, then `mix` (short
   name `f`; long names `poles` and `mix`). Canonical filter
   numbers use a trailing `.0` for exact integers. The planner
   does not spawn FFmpeg, does not forge hiss-detection
   timestamps, does not read a dialogue-cleanup diagnostic, does
   not read the clock, and does not use a RNG. `report_only`
   emits an empty graph, warns `report_only_no_filter`, stores
   applied cutoff 0 Hz for inspection, and leaves PCM unchanged.
   A finite cutoff inside (0, 6000) or above the session's
   applied max is clamped into the inclusive applied hiss range
   with warning `cutoff_clamped` and still produces a graph.
   Applied min is always 6000 Hz. Applied max is
   `min(20000, 0.9 * (sampleRate / 2))` (computed as
   `(9 * sampleRateHz) / 20` so integer session rates stay
   exact). If the Nyquist-safe cap is below 6000 Hz (for
   example an 8000 Hz session whose cap is 3600 Hz), the planner
   returns an empty graph and error `nyquist_below_hiss_range`
   and does not silently drop into telephone-bandwidth or the
   500 Hz default. Zero or non-finite cutoff (`<= 0`, NaN/Inf)
   returns an empty graph and error `invalid_cutoff`; it is
   never silently clamped up to 6000 Hz and never emits
   `lowpass=f=0` as a success path. A 500 Hz request is clamped
   up to 6000 Hz with `cutoff_clamped` and never emitted as
   500. Invalid poles or non-finite mix likewise return an
   empty graph with `invalid_poles` / `invalid_mix`. Mix is
   otherwise clamped to 0..1 with warning `mix_clamped`.
   Lowpass does not change duration; expected output duration
   equals program duration.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5
   `ffmpeg -h filter=lowpass` (`frequency`/`f` `<double>` 0 to
   999999, default **500**; `poles`/`p` `<int>` 1 to 2, default
   2; `mix`/`m` `<double>` 0 to 1, default 1). The planner never
   emits the 500 Hz default, never emits `width_type`/`width`/
   `channels`/`normalize`/`transform`/`precision`/`blocksize`,
   and never writes timeline `enable=` expressions. Locked graph
   shape:
   `[0:a]lowpass=f=<Hz>:poles=<n>:mix=<mix>[hlp_out]`.

   - `hiss_cut_8k` —
     `[0:a]lowpass=f=8000.0:poles=2:mix=1.0[hlp_out]`
   - `hiss_cut_10k` —
     `[0:a]lowpass=f=10000.0:poles=2:mix=1.0[hlp_out]`
   - `hiss_cut_12k` —
     `[0:a]lowpass=f=12000.0:poles=2:mix=1.0[hlp_out]`
   - `report_only` — empty filter graph + warning
     `report_only_no_filter`

3. **`studio_audio_dsp.dart`** on dest keeps the existing order
   and appends only
   `export 'src/hiss_lowpass/hiss_lowpass.dart';` after
   `rumble_highpass`. This module only **plans a caller-declared
   standalone hiss lowpass**; it does not replace dialogue
   cleanup, stems, voice enhance, the fx-chain EQ, or the
   standalone rumble highpass.

4. **`tools/local_render_ai/hiss_lowpass_e2e.sh`** (mode
   `100755`) synthesizes a 3.000 s / 48 kHz stereo bed
   (12000 Hz hiss + 1000 Hz mid; 12 kHz sits on the
   `hiss_cut_12k` 3 dB point), plans all four presets, renders
   the three applying graphs with real FFmpeg 7.1.5, and measures
   high-band energy (11–13 kHz, both-channel average) and
   mid-peak retention versus the source. Temporary media lives
   under `STUDIO_P30_HISS_LOWPASS_E2E_DIR` when set, otherwise
   `/tmp/studio_p30_hiss_lowpass_e2e`, and is removed on exit.
   The official script was not modified for this replay; a unique
   workdir was supplied via the existing env var.

## Consequences

- New `lib/src/hiss_lowpass/` sources and
  `test/hiss_lowpass_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals (caps use `(1 << 53) - 1`).
  Shared validation helpers are imported from existing
  `fx_chain/fx_units.dart` and `loudness/canonical_json.dart`;
  those trees were not modified and no fx-chain / dialogue-cleanup
  / rumble-highpass planner APIs are invoked as a stand-in.
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p30-hiss-lowpass` @
  `ad63e0c6ea4ae9f9852835122e696b67d2566372` onto dest HEAD
  `b527646ae13d4deae076101f1744f2efe8002fbb` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_audio_dsp` test count before
  replay was **391**:

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **407/407**
    (live dest baseline 391 + **16/16** in
    `hiss_lowpass_test.dart`)
  - `bash tools/local_render_ai/hiss_lowpass_e2e.sh` with
    unique `STUDIO_P30_HISS_LOWPASS_E2E_DIR`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified. Source
    bed 3.000000 s / 48000 Hz / 2 ch, 144000 samples,
    12000 Hz hiss + 1000 Hz mid. All applying outputs and
    `report_only` keep 48000 Hz / 2 ch / 3.000000 s. High-band
    energy (11–13 kHz) relative to source:
    - `hiss_cut_8k`: ratio **0.1000** (mid-peak ratio 0.9999)
    - `hiss_cut_10k`: ratio **0.2573** (mid-peak ratio 0.9999)
    - `hiss_cut_12k`: ratio **0.4998** (mid-peak ratio 0.9999)
    - `report_only`: empty graph + `report_only_no_filter`;
      PCM bit-identical to the source
    Temporary workdirs were removed; the repo had no leftover
    media.
  - `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest
    tools/tests/test_s10_*guardrail*.py -q`: **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `highpass` / `afftdn` / `deesser` / `adeclick` /
  `adeclip` / `acrossfade` / `afade` / `loudnorm` / `adelay` /
  room-tone / rumble-highpass stand-ins, no 500 Hz default, no
  `outdoor_wind_rumble` reuse, no hiss auto-detect, must-not-
  modify trees untouched, public 87-task counts stay 0/62/12/13
  (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `ad63e0c6ea4ae9f9852835122e696b67d2566372`, unmodified, push
  URL DISABLED. No other Phase 30 increments were replayed in
  this commit.
