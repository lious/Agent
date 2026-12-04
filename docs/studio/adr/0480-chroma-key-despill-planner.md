# ADR 0480 — Chroma-key / despill planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 22.04

## Context

Phase 22 is a creator finishing suite: room-tone fill, filler-word
cut, social-caption burn-in, and chroma-key / despill. Editors need
a Web-safe planner that compiles a deterministic FFmpeg keying graph
(export and preview) from a screen-color preset, edge choke, and
spill-suppression strength, then proves the graph on a real
synthetic green-screen plate. The work belongs in
`packages/studio_motion_fx/lib/src/chroma_key/`. This is a **new**
chroma-key / despill path; it does **not** replace the existing
Phase portrait-matting stack in `lib/src/matting/**` (SAM /
BiRefNet). Those sources were left untouched. The increment must
stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit integer
literals), must not claim a reserved ADR number in the originating
clone, and must not wire the default workbench (reserved for a later
assembly increment).

## Decision

1. **`ChromaKeyPreset`** catalogues four built-in presets via
   `builtInPresets` / `byId`, and accepts a custom RGB screen color:

   - `studio_green` — standard green (`0x00FF00`), similarity 0.30,
     blend 0.10, edge shrink 0.25, despill 0.45
   - `studio_blue` — standard blue (`0x0000FF`), same similarity /
     blend / choke / despill as studio green
   - `uneven_green` — wider similarity 0.50, slightly softer blend
     0.12, stronger choke 0.55 and despill 0.75 for uneven lighting
   - `hair_edge_safe` — tighter similarity 0.22, more conservative
     blend 0.28 and milder choke 0.10 so fine hair is less likely
     to be bitten out of the matte

   Similarity is clamped to a 0.0001 floor (four-decimal filter
   parameters); every built-in preset is above that floor.

2. **`ChromaKeyPlanner`** compiles a validated `ChromaKeyRequest`
   into a deterministic `ChromaKeyPlan`. Export uses `chromakey`
   and ends in `yuv420p`. Preview uses `colorkey`, `rgb24`, and an
   optional `select` frame extract. Edge shrink maps the `0..1`
   preset value onto `0..8` `erosion` passes of the extracted
   alpha. Spill suppression uses `despill` plus a strength-scaled
   `colorchannelmixer` (green or blue channel attenuation); the
   graph does **not** use `hue`, to avoid skin-tone hue shift,
   which still satisfies the plan wording of “despill or an
   equivalent combination”. A solid background is generated with
   `color=c=...`; a second input is read from `[1:v]` and scaled
   to the output size. Plans round-trip through key-sorted
   canonical JSON and a byte-stable `toMarkdown()`. The planner
   does not spawn FFmpeg.

3. **`studio_motion_fx.dart`** appends only
   `export 'src/chroma_key/chroma_key.dart';`.
   `lib/src/matting/**` is not imported, re-exported, or modified.

4. **`tools/local_render_ai/chroma_key_e2e.sh`** (mode `100755`)
   synthesizes a 1.000 s / 320×240 / 30 fps green-screen plate and
   a magenta replacement background, runs the planner on
   `studio_green`, composites export (solid and second-input) plus
   a preview still with real FFmpeg 7.1.5, and measures keyed
   region and spill residual. Temporary media lives only under
   `/tmp/studio_chroma_key_e2e.*` and is removed on exit.

## Consequences

- New `lib/src/chroma_key/` sources and `test/chroma_key_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max literals.
- This increment does not wire chrome into the default workbench
  and does not replace portrait matting.
- Independent verification after isolated replay of
  `/workspace/studio-p22-chroma-key` @
  `2079ae00816dc29ad58d15636085897321fa7aaf` into
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **230/230**
    (21 new cases in `chroma_key_test.dart`)
  - `bash tools/local_render_ai/chroma_key_e2e.sh`: **E2E OK**
    on FFmpeg 7.1.5, preset `studio_green` (similarity 0.30,
    blend 0.10, 2 alpha erosions, despill mix 0.45). Metrics:
    `background_removal_rate=1.000000`
    `foreground_retention_rate=1.000000`
    `spill_green_excess_src=12.016667` →
    `spill_green_excess_out=-27.000000`
    (`spill_green_excess_reduction=3.246888`)
    `second_input_background_rate=1.000000`
    `preview_background_removal_rate=1.000000`
    `frame_size=320x240` `frame_count=3`. Workdir
    `/tmp/studio_chroma_key_e2e.*` was removed; the repo had
    no leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
  XD `0/8/1/1`. The source clone was left unmodified.
