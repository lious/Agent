# ADR 0485 — Delivery bumper pack planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 23.04

## Context

Phase 23 is a delivery and live-cut suite: VO/narration timing
alignment, speaker-energy multicam auto-switch, auto chapter
suggestions, and slate / lower-third / end-card packaging. Editors
need a Web-safe planner that, given a programme title / version /
date, optional speaker appearance windows, a data-only Brand Kit
(colours plus a font family name), frame size, a normalized safe
zone, and the finished duration, emits a deterministic timed pack:
an opening bumper that starts at 0, an end card flush with programme
end, and name supers whose layout stays inside the safe zone, plus
both an FFmpeg `drawbox` / `drawtext` graph and a byte-stable ASS
document. The work belongs in
`packages/studio_motion_fx/lib/src/delivery_bumpers/`. This increment
does **not** modify `titles/`, `caption_burnin/`, `data_graphics/`,
`thumbnail/`, or `studio_prefab_assets`. Because dest already
exported `chroma_key` and `caption_burnin` from Phase 22, isolated
replay kept those exports in dest order and only appended
`export 'src/delivery_bumpers/delivery_bumpers.dart';`. The increment
must stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals; integer caps use `(1 << 53) - 1`), must not claim
a reserved ADR number in the originating clone, and must not wire
the default workbench (reserved for a later assembly increment).

## Decision

1. **`DeliveryBumperPreset`** catalogues four built-in packs via
   `byId` / `builtInPresets`:

   - `youtube_standard` — 3 s open, 4 s end card, 4 s lower third
   - `tiktok_short` — 1.5 s open, 2 s end card, 2 s lower third
   - `podcast_video` — lower-third body window equals each speaker's
     appearance window; a 200 ms in/out fade margin may extend
     `startMs` / `endMs` and is written as ASS `{\fad}`, while the
     FFmpeg `enable` expression uses the body-visible window
   - `broadcast_slate` — 5 s formal head slate (may include
     SCENE / TAKE / PRODUCTION), 5 s end card, 5 s name super

2. **`DeliveryBumperPlanner`** compiles a validated
   `DeliveryBumperRequest` into a deterministic
   `DeliveryBumperPlan`: timed segments (open from 0, end flush
   with programme end, layouts inside the safe zone), key-sorted
   canonical JSON, and byte-stable Markdown. The primary filter
   graph is a deterministic `drawbox` + `drawtext` chain whose
   `enable` expressions are comma-free `gte(t,)*lt(t,)` so they
   are legal inside `-filter_complex`. A byte-stable ASS document
   is also produced (PlayRes matches the frame; podcast lower
   thirds include `{\fad}`). Preview ends in `rgb24` (optional
   safe-zone stroke); export ends in `yuv420p`. The planner does
   not spawn FFmpeg and receives only a font family name, never a
   font file path.

3. **`studio_motion_fx.dart`** on dest keeps the existing order
   and appends only
   `export 'src/delivery_bumpers/delivery_bumpers.dart';` after
   `chroma_key` and `caption_burnin`.

4. **`tools/local_render_ai/delivery_bumpers_e2e.sh`** (mode
   `100755`) synthesizes a 12.000 s / 30 fps / 320×240 mid-gray
   plate, plans a `youtube_standard` pack (open 0–3000 ms, lower
   third 4000–8000 ms, end 8000–12000 ms, safe zone 32,24
   256×192), composites the `drawbox` / `drawtext` export graph
   plus a preview still with real FFmpeg 7.1.5 (system DejaVu
   Sans; the planner sees only the family name), and scores
   brand-colour hits, timing windows, and safe-zone overflow.
   Temporary media lives only under
   `/tmp/studio_delivery_bumpers_e2e.*` and is removed on exit.

## Consequences

- New `lib/src/delivery_bumpers/` sources and
  `test/delivery_bumpers_test.dart` contain no `dart:io` imports
  and no JS-unsafe int64-max literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p23-delivery-bumpers` @
  `65d798f0579e5cddb50470acc7af667acdcc66d9` onto dest HEAD
  `41257ff70b6c14c1b927336b268525c33f1eea3f` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **279/279**
    (post-22.03 baseline 254 + **25/25** in
    `delivery_bumpers_test.dart`)
  - `bash tools/local_render_ai/delivery_bumpers_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5, 320×240 / 4 scored frames
    (1.00 s open, 3.50 s clean plate, 5.00 s lower third,
    10.00 s end card; safe zone 32,24 256×192):
    `timing_window_hit_rate=1.000000`
    `open_brand_bg_hit_rate=0.951324`
    `lower_third_primary_hit_rate=0.816734`
    `end_brand_bg_hit_rate=0.937426`
    `clean_plate_hit_rate=1.000000`
    `safe_zone_outside_brand_pixels=0`
    `safe_zone_violation_rate=0.000000`
    `preview_brand_bg_hit_rate=0.954890`
    `frame_size=320x240` `frame_count=4`.
    Workdir `/tmp/studio_delivery_bumpers_e2e.*` was removed;
    the repo had no leftover media, fonts, or weights.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, `LICENSE.core` / SQLite `user_version` / frozen
  tests / `pubspec.yaml` untouched. The source clone was left
  unmodified. Dest barrel still exports `chroma_key`,
  `caption_burnin`, and `delivery_bumpers` in that order.
