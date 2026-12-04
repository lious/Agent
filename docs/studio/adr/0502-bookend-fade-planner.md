# ADR 0502 — Bookend fade planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 27.01

## Context

Phase 27 is a master-delivery bookend and finish-polish suite:
single-stream video bookend fades, persistent delivery watermark,
Kelvin white-balance apply, and program-level audio bookend fades.
Editors need a Web-safe planner that, given frame geometry plus
caller-declared program duration and fade-in / fade-out lengths,
emits a deterministic FFmpeg 7.1.5 single-stream `fade` graph
without inventing fade-detection timestamps, without substituting
two-input `xfade` / `fadeblack`, and without replacing editorial
xfade transitions, delivery bumper cards, social-fit, deinterlace,
or caption burn-in. The work belongs in
`packages/studio_motion_fx/lib/src/bookend_fade/`. `social_fit/`,
`deinterlace/`, `edit_transitions/`, `stabilization/`,
`auto_reframe.dart`, `platform_safe_zone.dart`, `delivery/`,
`caption_burnin/`, `delivery_bumpers/`, `chroma_key/`, `titles/`,
`thumbnail/`, `masking/`, `matting/`, and prefab assets were left
untouched. Isolated replay kept dest barrel order (ending in
`deinterlace` after 26.01) and only appended
`export 'src/bookend_fade/bookend_fade.dart';`. The report-only
catalog id is exported as `bookendFadeReportOnlyId` so it does not
clash with deinterlace's `reportOnlyId`. The increment must stay
Web-safe (no `dart:io`, no dart2js-unsupported 64-bit integer
literals; caps use `(1 << 53) - 1`), must not claim a reserved ADR
number in the originating clone, and must not wire the default
workbench (reserved for 27.05).

## Decision

1. **`BookendFadePlanner`** accepts a `BookendFadeRequest` and
   compiles a `BookendFadePlan` with core / export graphs. Fades
   use timebase `t` / `st` / `d` / `c` (default black). Per-end
   durations that overrun the program are clamped with a warning;
   when in+out still exceed program length the planner returns
   `ok=false`, `errorCode=insufficientBookendRoom`, and an empty
   filter graph so pixels are never faked as faded. The planner
   does not spawn FFmpeg, does not invent fade-detection
   timestamps, does not read the clock, and does not use a RNG.
   `report_only` emits an empty graph and leaves pixels unchanged.
   Export graphs may append `format=yuv420p`.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5 `ffmpeg -h filter=fade`:

   - `soft_black_inout` —
     `fade=t=in:st=0:d=0.5:c=black,fade=t=out:st=<T-0.5>:d=0.5:c=black`
   - `open_from_black` —
     `fade=t=in:st=0:d=0.5:c=black`
   - `close_to_black` —
     `fade=t=out:st=<T-0.5>:d=0.5:c=black`
   - `report_only` — empty filter graph; pixels unchanged

3. **`studio_motion_fx.dart`** on dest keeps the existing order
   and appends only `export 'src/bookend_fade/bookend_fade.dart';`
   after `deinterlace`. This module only **plans single-stream
   bookend fades**; it does not replace xfade, bumpers, or
   deinterlace.

4. **`tools/local_render_ai/bookend_fade_e2e.sh`** (mode
   `100755`) synthesizes a 320×240 / 30 fps / 2.000 s mid-gray
   plate, plans and composites all four presets with real FFmpeg
   7.1.5, and measures size / duration preservation, first/last
   luma, mid-segment MAD, and `report_only` pixel SHA identity.
   Temporary media lives under a `mktemp`
   `/tmp/studio_bookend_fade_e2e.*` workdir and is removed on
   exit.

## Consequences

- New `lib/src/bookend_fade/` sources and
  `test/bookend_fade_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p27-bookend-fade` @
  `327866e5099132662d594f810982f85b8e2249b5` onto dest HEAD
  `7cb78ba44e29fd1ec0c68c25b07bc37ccdbce2b0` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_motion_fx` test count
  before replay was **351**:

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **374/374**
    (live dest baseline 351 + **23/23** in
    `bookend_fade_test.dart`)
  - `bash tools/local_render_ai/bookend_fade_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). The official script was not modified.
    Source RGB SHA
    `16ac31f7bfa4abbbb57ae59ed0880f60e1367b2014e2a0da72e93d5c7db14113`;
    size 320×240 and duration 2.000 s preserved on every path
    (`size_hit_rate=1.0`, `duration_error=0`):
    - `soft_black_inout`:
      first_luma **0.0**, last_luma **8.0**, mid_mad **0.0**
    - `open_from_black`:
      first_luma **0.0**, last_luma **128.0**, mid_mad **0.0**
    - `close_to_black`:
      first_luma **128.0**, last_luma **8.0**, mid_mad **0.0**
    - `report_only`: empty graph; RGB SHA identical to source;
      `report_only_pixel_sha_match=1`
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `xfade` / `fadeblack` stand-ins, public 87-task
  counts stay 0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `327866e5099132662d594f810982f85b8e2249b5`, unmodified, push
  URL DISABLED.
