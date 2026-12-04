# ADR 0492 — Social-fit render planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 25.01

## Context

Phase 25 is a social-fit and footage-repair suite: social-frame
adaptation, region privacy blur / mosaic, temporal deflicker, and
impulse declick. Editors need a Web-safe planner that, given a
source frame plus a catalogued social grade, emits a deterministic
FFmpeg 7.1.5 scale / crop / pad / boxblur graph that hits an
exact even target size without inventing subject tracking, without
changing duration, and without replacing auto-reframe window
planning, safe-zone metadata, caption burn-in, delivery bumpers,
or editorial xfade transitions. The work belongs in
`packages/studio_motion_fx/lib/src/social_fit/`.
`auto_reframe.dart`, `platform_safe_zone.dart`, `delivery/`,
`caption_burnin/`, `delivery_bumpers/`, `edit_transitions/`,
`chroma_key/`, `titles/`, `thumbnail/`, `stabilization/`, and
`studio_prefab_assets` were left untouched. Isolated replay kept
dest barrel order (ending in `delivery_bumpers` then
`edit_transitions` after 24.02) and only appended
`export 'src/social_fit/social_fit.dart';`. The increment may
consume existing `AdmittedAspects` / `NormalizedRect` / optional
`PlatformSafeZoneSpec` types but must not edit those sources.
It must stay Web-safe (no `dart:io`, no dart2js-unsupported
64-bit integer literals; caps use `(1 << 53) - 1`), must not
claim a reserved ADR number in the originating clone, and must
not wire the default workbench (reserved for 25.05).

## Decision

1. **`SocialFitPlanner`** accepts a `SocialFitRequest` and
   compiles a `SocialFitPlan` with export (`yuv420p`) and preview
   (`rgb24`) graphs. Integer geometry is computed in the planner
   so the output size is an exact even target; the graph does not
   rely on `force_original_aspect_ratio` at runtime, and it does
   not emit `trim` / `setpts` / `fps`. Output duration equals
   source duration. When no tracking window is supplied the
   planner uses a centered crop or pad and does not invent a
   subject track. An optional caller-provided `NormalizedRect`
   is treated only as a ROI. The planner does not spawn FFmpeg,
   does not read the clock, and does not use a RNG.

2. **Four catalogued presets.** Filter names were checked against
   this machine's FFmpeg 7.1.5 help. Blur-fill uses verified
   `boxblur`, not `avgblur`. A radius that would reach half the
   short side is clamped with a warning. Same-aspect blur-fill
   does not invent a blur bed.

   - `youtube_letterbox` — default 16:9 1920×1080; full-frame
     contain plus black pads (`scale` `flags=bicubic`, `pad`
     `color=0xRRGGBB`, `format`; `crop` only for a supplied ROI)
   - `shorts_blur_fill` — default 9:16 1080×1920; sharp contain
     plus `boxblur` cover fill (`split`, `crop`, `scale`,
     `boxblur`, `overlay`, `format`)
   - `feed_center_crop` — default 1:1 1080×1080 (request may
     retarget 4:5); centered cover crop (`crop`, `scale`,
     `format`)
   - `square_pad` — default 1:1 1080×1080; pad to 1:1 without
     cropping the subject (same `scale` / `pad` path as
     letterbox)

3. **`studio_motion_fx.dart`** on dest keeps the existing order
   and appends only `export 'src/social_fit/social_fit.dart';`
   after `edit_transitions`. This module only **plans social-fit
   renders**; it does not replace auto-reframe or delivery
   bumpers.

4. **`tools/local_render_ai/social_fit_e2e.sh`** (mode `100755`)
   synthesizes a 2.000 s / 30 fps / 320×180 16:9 red/blue plate
   (and a 180×180 1:1 plate), plans and composites all four
   presets with real FFmpeg 7.1.5, and measures exact target
   size, duration, pad / crop / blur-fill hits, and preview
   stills. Temporary media lives under a unique
   `/tmp/studio_social_fit_e2e.XXXXXX` workdir and is removed on
   exit.

## Consequences

- New `lib/src/social_fit/` sources and `test/social_fit_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max
  literals (caps use `(1 << 53) - 1`). Graphs do not emit
  `avgblur`.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p25-social-fit` @
  `5700a104387dd824681113b850bfbd045b6b84cf` onto dest HEAD
  `18ac9e48e5eb0dc827f1904bc24c92c3b2eae975` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_motion_fx` test count after
  24.02 was **303**:

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **327/327**
    (post-24.02 baseline 303 + **24/24** in
    `social_fit_test.dart`)
  - `bash tools/local_render_ai/social_fit_e2e.sh`: **E2E OK**
    on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`, `7.1.5-0+deb13u1`).
    Source and outputs 2.000000 s / 60 frames,
    `exact_target_size_hit_rate=1.000000`,
    `max_duration_error_seconds=0.000000`, 5 sampled frames,
    preview still red/blue hit rates 1.0:
    - `youtube_letterbox`: 320×180; left/right pad black hit
      rates 1.0; content red/blue hit rates 1.0
    - `square_pad`: 320×320; top/bottom pad black hit rates 1.0;
      content red/blue hit rates 1.0
    - `feed_center_crop`: 180×180; left-red / right-blue hit
      rates 1.0
    - `shorts_blur_fill`: 180×320; sharp red/blue hit rates 1.0;
      top/bottom fill black hit rates 0.000000 (not a black
      bar); fill variance 16030.195432 (blurred red/blue bed)
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, `LICENSE.core` / SQLite `user_version` / frozen
  tests / `pubspec.yaml` untouched. The source clone was left
  unmodified. Dest barrel still exports `delivery_bumpers`,
  `edit_transitions`, and `social_fit` in that order.
