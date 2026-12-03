# ADR 0454 — Multi-track stem mastering, M&E export, and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 17.01

## Context

Phase 17 targets batch production. Creators need a deterministic
multi-stem mix (dialogue / music / SFX / ambience), a Music & Effects
international print that drops dialogue, a master-bus true-peak
headroom audit, and an FFmpeg 7.1.5 graph that can be executed
outside the workbench. The work belongs in `packages/studio_audio_dsp`
plus a local E2E script, stays Web-safe in `lib/` (no `dart:io`, no
dart2js-unsupported 64-bit integer literals), must not claim a
reserved ADR number in the originating clone, and must not wire the
default workbench (reserved for Increment 17.05).

## Decision

1. **`StemMixTemplate`** catalogues four bilingual mix templates
   (`youtube_creator_mix`, `podcast_dialogue_first`,
   `cinematic_trailer_wide`, `short_form_punchy`). Each template
   lists `StemChannelRule`s for the four `AudioStemRole`s (dialogue,
   music, sfx, ambience) with gain, optional high-pass / low-pass,
   and constant-power pan. A `StemTrackInput` list is resolved
   against those rules.

2. **`StemMasteringPlanner`** compiles a `StemMasteringPlan` with
   three FFmpeg 7.1.5 graphs: Full Master (every active stem),
   Music & Effects (every non-dialogue active stem), and an optional
   per-role or per-track stem export. Graphs use `volume`, optional
   `highpass` / `lowpass` / `pan`, `amix=normalize=0`, and an opt-in
   `alimiter` (`level=false:latency=true`) at the template ceiling
   (E2E uses `-1.0 dBTP`). Default export paths do not enable a
   limiter unless the caller compiles a plan. An empty M&E or stem
   selection yields a silent, duration-matched bus rather than
   throwing.

3. **`StemMasteringAuditReport`** estimates pre-limiter mix-bus
   headroom, clipping risk, and limiter reduction, with
   `pass` / `warn` / `fail` findings in lexicographic JSON. The
   planner itself never runs FFmpeg.

4. **`tools/local_render_ai/stem_mastering_e2e.sh`** (mode `100755`)
   synthesizes 48 kHz stereo 4.000 s dialogue / music / sfx WAVs,
   compiles the `youtube_creator_mix` graphs in Dart, renders them
   with FFmpeg 7.1.5, and checks the limiter ceiling plus the M&E
   dialogue-window drop. Temporary files live only under
   `/tmp/studio_p17_stem_mastering_e2e`.

## Consequences

- `packages/studio_audio_dsp/lib/` stays zero `dart:io`. New
  `lib/src/stems/` sources contain no `0x7fff…` or `1 << 63`
  literals. The only `studio_audio_dsp.dart` change is one appended
  `export 'src/stems/stems.dart';`. The E2E script and its ephemeral
  `/tmp` Dart runner may import `dart:io`; package tests may also
  import it to assert that `lib/src/stems/` does not.
- This is a planner plus an offline E2E harness. It does not play
  audio in the workbench or wire chrome into the default shell
  (reserved for Increment 17.05).
- Independent verification after isolated replay of
  `/workspace/studio-p17-stem-mastering` @
  `b479beb5ded8c4401ce8c2813d552d102a3c6f33` (2026-12-03,
  Asia/Shanghai):

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **224/224** (existing 196
    + 28 new `stem_mastering_test.dart` cases)
  - `bash tools/local_render_ai/stem_mastering_e2e.sh`: **E2E OK**
    (FFmpeg 7.1.5, 48 kHz stereo 4.000 s; Full Master
    `max_volume=-1.000 dB` on the `-1.0 dBTP` ceiling,
    `mean_volume=-8.900 dB`; M&E `max_volume=-6.200 dB`,
    `mean_volume=-12.200 dB`, overall mean drop `3.300 dB`;
    dialogue window 1.2–1.6 s mean from `-6.600 dB` to
    `-11.200 dB`, drop `4.600 dB`; temps only under
    `/tmp/studio_p17_stem_mastering_e2e`)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_audio_dsp/lib/src/stems/`
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. Both source clones were left untouched.
