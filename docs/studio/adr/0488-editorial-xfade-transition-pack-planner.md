# ADR 0488 — Editorial xfade transition pack planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 24.02

## Context

Phase 24 is an editorial-polish and legal-delivery suite:
dialogue-driven J/L-cut handles, an editorial transition pack,
broadcast-legal range limiting, and short audio crossfades at
edit joins. Editors need a Web-safe planner that, given already-
aligned clip handles plus a catalogued editorial grade, emits a
deterministic FFmpeg 7.1.5 `xfade` + `acrossfade` graph without
using `custom`/`expr` transitions, producing negative durations,
or replacing existing camera, title, caption-burnin, delivery-
bumper, chroma-key, data-graphics, thumbnail, or prefab paths.
The work belongs in
`packages/studio_motion_fx/lib/src/edit_transitions/`.
`camera/`, `TransitionShaderSpec`, `titles/`, `caption_burnin/`,
`delivery_bumpers/`, `chroma_key/`, `data_graphics/`,
`thumbnail/`, and `studio_prefab_assets` were left untouched.
Isolated replay kept dest barrel order (ending in `chroma_key`,
`caption_burnin`, `delivery_bumpers` after Phase 23.04) and only
appended `export 'src/edit_transitions/edit_transitions.dart';`.
The increment must stay Web-safe (no `dart:io`, no dart2js-
unsupported 64-bit integer literals; caps use `(1 << 53) - 1`),
must not claim a reserved ADR number in the originating clone,
and must not wire the default workbench (reserved for 24.05).

## Decision

1. **`EditTransitionPreset`** catalogues four editorial grades.
   Transition names were checked against this machine's FFmpeg
   7.1.5 `ffmpeg -h filter=xfade` / `acrossfade` help; `custom`
   (which needs `expr`) is not used.

   - `youtube_dissolve` — picture `xfade=fade` 0.80 s (24 frames
     at 30 fps), audio `acrossfade` `curve1=hsin` / `curve2=hsin`.
     Literal `dissolve` is a noise dissolve and is not used.
   - `film_dip_black` — picture `xfade=fadeblack` 1.50 s; audio
     uses the same-window `acrossfade` `tri`/`tri` (not a pair of
     `afade` ramps to silence). The darkest point of `fadeblack`
     is near progress 20%, not 50%; E2E therefore checks a trough
     near-black window and that midpoint luma is below both source
     plates.
   - `social_whip_cut` — picture `xfade=slideleft` 0.20 s (6
     frames), closer to a whip-pan than a wipe; audio a short
     `tri`/`tri` acrossfade. Midpoint is outgoing red on the left
     half and incoming blue on the right half.
   - `podcast_soft_fade` — a shorter linear `xfade=fade` 0.40 s
     plus `hsin`/`hsin` acrossfade (`fadeslow` is an easing
     variant and is not used).

2. **`EditTransitionPlanner`** accepts an
   `EditTransitionRequest` (clip spans, optional duration
   override, optional `acrossfade` disable) and compiles an
   `EditTransitionPlan`. When a handle is short the duration is
   shortened with a `transition_shortened` warning and is never
   negative; a request shorter than 0.001 s throws
   `insufficientHandle`. Disabling acrossfade switches audio to
   the verified `concat` filter. Multi-clip programs are chained
   at cumulative offsets. Picture is mixed in `rgb24` and the
   export tail converts with `format=yuv420p`. The planner does
   not spawn FFmpeg and does not import `dart:io`. Plans
   round-trip through canonical JSON.

3. **`studio_motion_fx.dart`** on dest keeps the existing order
   and appends only
   `export 'src/edit_transitions/edit_transitions.dart';`
   after `chroma_key`, `caption_burnin`, and `delivery_bumpers`.
   This module only **plans editorial xfade transitions**; it
   does not replace delivery bumpers or caption burn-in.

4. **`tools/local_render_ai/edit_transitions_e2e.sh`** (mode
   `100755`) synthesizes 2.000 s / 30 fps / 320×240 red and blue
   plates, plans and composites all four presets with real
   FFmpeg 7.1.5, and measures pre / mid / post (and trough)
   windows, duration, and frame count. Temporary media lives
   under a unique `/tmp/studio_edit_transitions_e2e.XXXXXX`
   workdir and is removed on exit.

## Consequences

- New `lib/src/edit_transitions/` sources and
  `test/edit_transitions_test.dart` contain no `dart:io` imports
  and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p24-edit-transitions` @
  `25e36a3d1a45fb07c1a98d57d554f32951c01193` onto dest HEAD
  `9b547b91f1939437c955e918482c90fd42224d23` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **303/303**
    (post-23.04 baseline 279 + **24/24** in
    `edit_transitions_test.dart`)
  - `bash tools/local_render_ai/edit_transitions_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). 320×240, 13 sampled frames,
    `timing_window_hit_rate=1.000000`,
    `max_duration_error_seconds=0.000000`,
    `preview_still_red_hit_rate=1.000000`:
    - `youtube_dissolve`: 3.200000 s / 96 frames; pre red, mid
      mix, and post blue hit rates all 1.0
    - `film_dip_black`: 2.500000 s / 75 frames; pre/post hit
      rates 1.0, trough near-black hit rate 1.0, midpoint
      luma=6.570200 (below both source plates)
    - `social_whip_cut`: 3.800000 s / 114 frames; midpoint
      left-red and right-blue hit rates both 1.0
    - `podcast_soft_fade`: 3.600000 s / 108 frames; mid mix
      hit rate 1.0
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, `LICENSE.core` / SQLite `user_version` / frozen
  tests / `pubspec.yaml` untouched. The source clone was left
  unmodified. Dest barrel still exports `chroma_key`,
  `caption_burnin`, `delivery_bumpers`, and `edit_transitions`
  in that order.
