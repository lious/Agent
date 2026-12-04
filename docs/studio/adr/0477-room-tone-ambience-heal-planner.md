# ADR 0477 — Room-tone / ambience heal planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 22.01

## Context

Phase 22 is a creator finishing suite: room-tone fill, filler-word
cut, social-caption burn-in, and chroma-key / despill. Editors need
a Web-safe planner that, given detected low-energy gaps and nearby
non-dialogue / non-music-bed sample windows, extracts a room-tone
bed, loops it when the sample is shorter than the gap, and compiles
a deterministic FFmpeg 7.1.5 filter graph that heals the gap with
crossfades rather than digital silence. The work belongs in
`packages/studio_audio_dsp/lib/src/room_tone/`. This increment does
**not** perform program loudness conformity (that is Increment
21.01 / ADR 0474) and does not modify `dialogue_cleanup/`,
`loudness_conform/`, `silence_detect`, `ducking/`, or `stems/`.
The increment must stay Web-safe (no `dart:io`, no dart2js-
unsupported 64-bit integer literals), must not claim a reserved
ADR number in the originating clone, and must not wire the default
workbench (reserved for a later assembly increment).

## Decision

1. **`RoomTonePreset`** catalogues four built-in presets:

   - `dialogue_edit` — gap cap 1.5 s, min sample 0.15 s, xfade
     20/20 ms (range 5–50 ms), RMS −75..−35 dBFS, fill tolerance
     3.0 dB
   - `interview_room` — gap cap 4.0 s, min sample 0.30 s, xfade
     80/60 ms (range 20–150 ms), RMS −70..−32 dBFS, fill tolerance
     3.0 dB
   - `podcast_booth` — gap cap 2.5 s, min sample 0.20 s, xfade
     30/25 ms (range 8–80 ms), RMS −80..−38 dBFS, fill tolerance
     2.5 dB
   - `outdoor_ambience` — gap cap 8.0 s, min sample 0.40 s, xfade
     120/100 ms (range 40–250 ms), RMS −65..−28 dBFS, fill
     tolerance 3.0 dB, `rejectWindLike=true` (rumble ceiling
     −36 dBFS, dominance 8 dB)

2. **`RoomTonePlanner`** selects a neighbouring low-energy,
   non-dialogue, non-music-bed sample window, loops it with
   `aloop` when the window is shorter than the gap, and inserts
   the fill with `atrim` + `concat` (not `adelay` / `amix`). The
   compiled graph follows the FFmpeg 7.1.5 filter contract:

   - `atrim` start/end are in seconds
   - `afade` `d` is in seconds
   - this FFmpeg's `acrossfade` has no `n` / `inputs` (two inputs,
     `o=1` overlap)
   - `aloop` `loop` is the number of *extra* repeats and requires
     `size` in samples

   Plans round-trip through key-sorted canonical JSON. The planner
   does not spawn FFmpeg.

3. **`studio_audio_dsp.dart`** appends only
   `export 'src/room_tone/room_tone.dart';`.

4. **`tools/local_render_ai/room_tone_e2e.sh`** (mode `100755`)
   synthesizes a 6.000 s / 48 kHz mono fixture, compiles
   `dialogue_edit` (and also `interview_room`), renders the
   `dialogue_edit` graph with real FFmpeg 7.1.5, and compares
   source-gap, bed, fill-mid, loop-splice, and dialogue-onset
   levels. Temporary media lives only under `/tmp/` and is
   removed on exit.

## Consequences

- New `lib/src/room_tone/` sources and `test/room_tone_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max literals.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p22-room-tone` @
  `9c666e1115f9f6f84765d18e9cd143bdd8ecd690` onto dest HEAD
  `237c6bc503c6b4be56772eca16e21ce0810f2d5e` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **301/301**
    (baseline 289 + **12/12** in `room_tone_test.dart`)
  - `bash tools/local_render_ai/room_tone_e2e.sh`: **E2E OK**
    on FFmpeg 7.1.5, 48 kHz mono 6.000 s, preset
    `dialogue_edit` (also compiled `interview_room`). Source
    gap `[2.00-2.80]` RMS `-inf` (digital silence). Source bed
    `[1.50-2.00]` RMS `-43.198232` dBFS, Peak `-38.419696`
    dBFS. Filled mid `[2.15-2.65]` RMS `-43.245741` dBFS,
    Peak `-38.421199` dBFS (delta vs bed 0.048 dB, tolerance
    3.0 dB). Loop splice `[2.46-2.50]` RMS `-43.231458` dBFS;
    fill-edge peaks in `-38.504621` / out `-38.604044` dBFS.
    Dialogue-onset peak unchanged: `-8.015804` / `-8.015804`
    dBFS. Planner selected the bed and looped it
    (`loop=1`, `size=23040`, cycle 0.48 s) with 20 ms
    `acrossfade` / `afade`. Temporary workdir was removed;
    the repo had no leftover media.

  Redlines held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
  XD `0/8/1/1`. The source clone was left unmodified.
