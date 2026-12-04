# ADR 0479 — Karaoke / word-highlight open-caption burn-in planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 22.03

## Context

Phase 22 is a creator finishing suite: room-tone fill, filler-word
cut, social-caption burn-in, and chroma-key / despill. Editors need
a Web-safe planner that, given word-level cues, a frame size, and a
platform safe-zone, compiles a deterministic ASS karaoke / word-
highlight burn-in plus a pixel-accurate plan (safe-zone rectangle,
font and three-state colours, per-word boxes and `\pos`, diagnostics,
and a `canonicalHash`). The work belongs in
`packages/studio_motion_fx/lib/src/caption_burnin/`. This is
**open-caption burn-in** (ASS + plan); it does **not** replace
I-010 SRT/VTT/ASS file export, and it does not replace kinetic
`titles/`. It does not depend on `studio_document` and does not
modify `lib/src/matting/**`, `platform_safe_zone`, or `titles/`.
Because Increment 22.04 had already appended
`export 'src/chroma_key/chroma_key.dart';` on dest, isolated replay
kept that export and appended
`export 'src/caption_burnin/caption_burnin.dart';` rather than
overwriting the barrel with the source-clone copy. The increment
must stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for a later assembly increment).

## Decision

1. **`CaptionBurninPlanner.plan`** takes word-level cues, frame
   size / safe-zone, and a preset id, and emits a deterministic
   ASS document plus a burn-in plan: safe-zone pixel rectangle,
   font size, unread / current-word highlight / read colours,
   per-word semantic boxes and `\pos`, diagnostics, and a
   `canonicalHash`. Canonical JSON uses a fixed key order; the
   hash is stable across a round trip.

2. **Four presets** restate existing platform safe-zone
   conventions without editing `platform_safe_zone` or `titles/`:

   - `tiktok_center`
   - `reels_bottom`
   - `youtube_open_caption`
   - `podcast_audiogram_lower`

3. **`studio_motion_fx.dart`** on dest exports both
   `src/chroma_key/chroma_key.dart` (22.04 / ADR 0480) and
   `src/caption_burnin/caption_burnin.dart`.

4. **`tools/local_render_ai/caption_burnin_e2e.sh`** (mode
   `100755`) synthesizes a 2.400 s / 30 fps / 360×640 plate,
   burns the compiled ASS with real FFmpeg 7.1.5 / libass under
   the `tiktok_center` preset, extracts mid-word RGB frames, and
   checks highlight centroids against planned boxes plus
   safe-zone overflow. Temporary media lives only under
   `/tmp/studio_caption_burnin_e2e.*` and is removed on exit.

## Consequences

- New `lib/src/caption_burnin/` sources and
  `test/caption_burnin_test.dart` contain no `dart:io` imports
  and no JS-unsafe int64-max literals.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p22-caption-burnin` @
  `52ed95d9cce2b109200bfd8cf020a0820706aa2f` onto dest HEAD
  `ea13c8e81a3ed1645ff2815731a210cc632d926b` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **254/254**
    (post-22.04 baseline 230 + **24/24** in
    `caption_burnin_test.dart`; not the source-clone total of
    233, which was measured against a pre-chroma-key HEAD)
  - `bash tools/local_render_ai/caption_burnin_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 / libass, 360×640,
    preset `tiktok_center`, safe rect `14,89,282,372`,
    highlight `#ffd400`. Frames:
    HELLO @ 0.400 s highlight_px=322 centroid=67.739,275.189
    (planned box 29,263,81,25, centroid inside);
    WORLD @ 1.200 s highlight_px=403 centroid=158.144,274.722
    (planned box 113,263,92,25, centroid inside);
    CREW @ 2.000 s highlight_px=307 centroid=245.225,274.492
    (planned box 208,263,74,25, centroid inside).
    Highlight centroids left-to-right:
    67.739 < 158.144 < 245.225.
    `safe_zone_overflow_px=0`, `video_size_px=360x640`,
    `canonical_hash=sha256:fb02b5ba0b37667fe47ca00be242463d1605ab6a4abc8aa60eb9b5737a77ef1c`.
    Workdir `/tmp/studio_caption_burnin_e2e.*` was removed;
    the repo had no leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
  XD `0/8/1/1`. Both source clones were left unmodified. Dest
  barrel still exports both `chroma_key` and `caption_burnin`.
