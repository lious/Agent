# ADR 0507 — Freeze-hold planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 28.01

## Context

Phase 28 is a freeze-hold, sharpen, orientation, and A/V-delay
suite: caller-driven freeze-frame hold, delivery orientation,
picture sharpen, and a generic program-level audio delay. Editors
need a Web-safe planner that, given frame geometry, frame rate,
source duration, and a caller-declared head and/or tail hold,
emits a deterministic FFmpeg 7.1.5 single-stream `tpad` clone-hold
graph without inventing freeze-detection in/out points, without
changing playback rate, and without substituting `setpts` /
`atempo`, bookend `fade`, two-input `xfade`, `loop`, or the
`retime` speed-change `tpad` pad. The work belongs in
`packages/studio_motion_fx/lib/src/freeze_hold/`. `social_fit/`,
`deinterlace/`, `edit_transitions/`, `stabilization/`,
`auto_reframe.dart`, `platform_safe_zone.dart`, `delivery/`,
`caption_burnin/`, `delivery_bumpers/`, `chroma_key/`, `titles/`,
`thumbnail/`, `masking/`, `matting/`, `bookend_fade/`, prefab
assets, and `studio_nle_ops` `retime` were left untouched.
Isolated replay kept dest barrel order (ending in `bookend_fade`
after 27.01) and only appended
`export 'src/freeze_hold/freeze_hold.dart';`. The report-only
catalog id is exported as `freezeHoldReportOnlyId` so it does not
clash with deinterlace's `reportOnlyId` or bookend fade's
`bookendFadeReportOnlyId`; the wire id remains `report_only`. The
increment must stay Web-safe (no `dart:io`, no dart2js-unsupported
64-bit integer literals; caps use `(1 << 53) - 1`), must not claim
a reserved ADR number in the originating clone, and must not wire
the default workbench (reserved for 28.05). Dest had already moved
to `4269c91` (28.04 / ADR 0510), so file contents were copied onto
the current tip rather than fast-forwarding the clone SHA.

## Decision

1. **`FreezeHoldPlanner`** accepts a `FreezeHoldRequest` and
   compiles a `FreezeHoldPlan` with a core `tpad` graph and an
   export graph that may append `format=yuv420p`. Holds use
   timebase `start_mode=clone` / `start_duration` and/or
   `stop_mode=clone` / `stop_duration` only. A mid-timeline
   in-point (single-stream `tpad` cannot freeze a mid segment)
   returns an empty graph and `invalidFreezeSpec`. When both ends
   clamp to zero hold, the planner returns an empty graph and
   `insufficientFreezeRoom`. The planner does not spawn FFmpeg,
   does not invent freeze-detection timestamps, does not read the
   clock, and does not use a RNG. `report_only` emits an empty
   graph and leaves pixels unchanged.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5 `ffmpeg -h filter=tpad`
   (`start`/`stop`; `start_mode`/`stop_mode` `add`|`clone`;
   `start_duration`/`stop_duration`; `color` for `add` only —
   unused here):

   - `tail_hold_1s` —
     `tpad=stop_mode=clone:stop_duration=1` (export appends
     `,format=yuv420p`)
   - `head_hold_0_5s` —
     `tpad=start_mode=clone:start_duration=0.5`
   - `tail_hold_2s` —
     `tpad=stop_mode=clone:stop_duration=2`
   - `report_only` — empty filter graph; pixels unchanged
     (warns `report_only_empty`)

3. **`studio_motion_fx.dart`** on dest keeps the existing order
   and appends only `export 'src/freeze_hold/freeze_hold.dart';`
   after `bookend_fade`. This module only **plans a caller-driven
   freeze-frame hold**; it does not replace `retime` speed-change
   padding, bookend fade, social-fit, or deinterlace.

4. **`tools/local_render_ai/freeze_hold_e2e.sh`** (mode
   `100755`) synthesizes a 320×240 / 30 fps / 2.000 s animated
   `testsrc2` plate (not a static solid, so first and last frames
   differ and clone-SHA checks are meaningful), plans and
   composites all four presets with real FFmpeg 7.1.5, and
   measures output duration = source + hold, non-hold MAD≈0,
   adjacent hold-frame SHA identity against the cloned source
   first/last frame, and `report_only` pixel SHA identity.
   Temporary media lives under a `mktemp`
   `/tmp/studio_freeze_hold_e2e.*` workdir and is removed on exit.
   The official script was not modified for this replay.

## Consequences

- New `lib/src/freeze_hold/` sources and
  `test/freeze_hold_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p28-freeze-hold` @
  `83c7782c885142c5239584cfa514c2f611d82634` onto dest HEAD
  `4269c91a8131516e8d77376e93fca539e3d44480` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_motion_fx` test count
  before replay was **374**:

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **399/399**
    (live dest baseline 374 + **25/25** in
    `freeze_hold_test.dart`)
  - `bash tools/local_render_ai/freeze_hold_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified. Source
    320×240 / 30 fps / 2.000 s animated `testsrc2` (60 frames);
    first-frame SHA
    `9946516165f45eae38d72cc8ae065677306e1931fc4fabdc6f125a6770125875`;
    last-frame SHA
    `91c328e223893c42f53b90220e993d7426a82f09410d8960f8f4db27bd9bd046`;
    source RGB SHA
    `1481a62cec947388a164e9d4881fa00aeb2deaa33a2709be241c40a9cebc442f`.
    Size stayed 320×240; duration error 0; non-hold MAD
    **0.00000000**:
    - `tail_hold_1s`: 2.000 → **3.000** s; 30 hold frames;
      adjacent SHA match; hold first SHA equals source last
    - `head_hold_0_5s`: 2.000 → **2.500** s; 15 hold frames;
      adjacent SHA match; hold first SHA equals source first
    - `tail_hold_2s`: 2.000 → **4.000** s; 60 hold frames;
      adjacent SHA match; hold first SHA equals source last
    - `report_only`: duration still **2.000** s; pixel SHA
      identical to source
    Temporary workdirs were removed; the repo had no leftover
    media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44** (existing
    `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`)

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `setpts` / `atempo` / `fade` / `xfade` / `loop`
  stand-ins, must-not-modify trees including `retime` untouched,
  public 87-task counts stay 0/62/12/13 (XD 0/8/1/1),
  LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `83c7782c885142c5239584cfa514c2f611d82634`, unmodified, push
  URL DISABLED.
