# ADR 0519 — Deblock planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 30.03

## Context

Phase 30 is an expand-rotate, photosensitivity, deblock, and
hiss-cleanup suite. Editors need a Web-safe planner that, given
frame size / frame rate / duration plus a caller-declared
`filter` / `block` / `alpha` / `beta` / `gamma` / `delta`
(and optional `planes`) or a catalogued preset, emits a
deterministic FFmpeg 7.1.5 `deblock` graph for compression
block-artifact cleanup, without inventing a block-artifact
detection strength, and without substituting `deband`,
`hqdn3d` / `nlmeans`, `unsharp`, `eq` / `curves` / `hue` /
`colorbalance`, `deflicker`, LUT / tonemap, optical CPU looks,
or white-balance, and without expanding this planner into
deband. The work belongs in
`packages/studio_color_hdr/lib/src/deblock/`. `denoise/`,
`deflicker/`, `broadcast_legalize/`, `scopes/`, `look_match/`,
`batch_match/`, `color_match/`, `color_lut.dart`,
`tonemap.dart`, `optical/`, `qualifier/`, `white_balance/`,
`sharpen/`, and `deband/` were left untouched. Isolated replay
kept dest barrel order (ending in `deband` after 29.03) and
only appended `export 'src/deblock/deblock.dart';`. The
increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 30.05). Dest had already moved past the clone's
unique parent `b527646ae13d4deae076101f1744f2efe8002fbb`
through 30.04 / ADR 0520 (`466d82a`), 30.01 / ADR 0517
(`3c34c89`), and 30.02 / ADR 0518
(`60b86e3da8fb20e97df0a21e13278c238cc389a1`), so file contents
were copied onto the current tip rather than fast-forwarding
the clone SHA.

## Decision

1. **`DeblockPlanner`** accepts a request (or `planPreset`) and
   compiles a `DeblockPlan` (schema `studio.deblock.v1`). The
   planner does not spawn FFmpeg, does not invent block-artifact
   detection, does not read the clock, and does not use a RNG.
   Compiled `deblock` keys are always written in this long-name
   order: `filter`, then `block`, then `alpha`, then `beta`,
   then `gamma`, then `delta`. `planes` is appended only when it
   is not the default `15`. `report_only` emits an empty graph
   (`DEBLOCK_REPORT_ONLY`) and does not change pixels. Finite
   out-of-range `block` / threshold / `planes` values are
   clamped into the verified 7.1.5 ranges with
   `DEBLOCK_BLOCK_CLAMPED`, `DEBLOCK_THRESHOLD_CLAMPED`, or
   `DEBLOCK_PLANES_CLAMPED`. Invalid geometry or a non-finite
   parameter yields `DEBLOCK_INVALID` and an empty graph; an
   unknown preset yields `DEBLOCK_UNKNOWN_PRESET`. A successful
   applying plan records `DEBLOCK_APPLIED`. Clamp ranges, locked
   against this machine's `ffmpeg -h filter=deblock` and Phase
   30 plan §2: `filter` `weak` or `strong` (default `strong`);
   `block` 4–512 (default 8); `alpha` / `beta` / `gamma` /
   `delta` 0–1 (defaults 0.098 / 0.05 / 0.05 / 0.05); `planes`
   0–15 (default 15).

2. **Four catalogued presets.** Locked applying-graph shape
   (planes omitted at the default 15):

   `deblock=filter=<weak|strong>:block=<n>:alpha=<a>:beta=<b>:gamma=<g>:delta=<d>`

   - `subtle_deblock` —
     `deblock=filter=weak:block=8:alpha=0.098:beta=0.05:gamma=0.05:delta=0.05`
   - `medium_deblock` —
     `deblock=filter=strong:block=8:alpha=0.098:beta=0.05:gamma=0.05:delta=0.05`
   - `strong_deblock` —
     `deblock=filter=strong:block=8:alpha=0.15:beta=0.08:gamma=0.08:delta=0.08`
     (documented slight threshold raise, still inside 0–1)
   - `report_only` — empty filter graph

3. **`studio_color_hdr.dart`** on dest keeps the existing order
   and appends only `export 'src/deblock/deblock.dart';` after
   `deband`. This module only **plans a caller-declared
   deblock pass**; it does not replace deband, denoise,
   sharpen, look-match, or white-balance.

4. **`tools/local_render_ai/deblock_e2e.sh`** (mode `100755`)
   synthesizes a 320×180 / 24 fps / 2.000 s (48-frame)
   `testsrc2` plate, overlays a hard edge at x=203 (x=202 luma
   16, x≥203 luma 227; 203 is not on the 8 px grid) plus a red
   marker at (8,8)–(24,24), encodes with
   `mpeg4 -qscale:v 20 -pix_fmt yuv420p` so block artifacts
   come from real lossy compression (pre-compress SHA ≠
   post-compress SHA), then applies the three catalogued
   graphs and measures 8 px grid-boundary / intra-block
   luma-diff ratio (ROI excludes x∈[198,208] and the marker),
   hard-edge Δ, and MAD versus the compressed source.
   Temporary media lives under a `mktemp` directory
   `/tmp/studio_deblock_e2e.XXXXXX` and is removed on exit.
   The official script was not modified for this replay.

   **Intensity-order lock.** On this FFmpeg 7.1.5-0+deb13u1
   binary, `filter=weak` at the default thresholds may leave a
   slightly *lower* residual 8 px ratio than `filter=strong` at
   the same thresholds. Subtle-versus-medium intensity is
   therefore locked by MAD versus the compressed source, not
   by residual ratio. All applying presets must still have a
   residual ratio below the compressed source, and
   `strong_deblock` residual ratio must also be below
   `medium_deblock`. The hard edge must stay (Δ ≥ 200, drop
   within 8). Do not fail an otherwise valid increment solely
   because the subtle residual ratio is slightly below medium.

## Consequences

- New `lib/src/deblock/` sources and `test/deblock_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max
  literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p30-deblock` @
  `fe701d8cf6f11d5391cbdf1bae5c9bef1380ee7e` onto dest HEAD
  `60b86e3da8fb20e97df0a21e13278c238cc389a1` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_color_hdr` test count
  before replay was **329**:

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **356/356**
    (live dest baseline 329 + **27/27** in
    `deblock_test.dart`)
  - `bash tools/local_render_ai/deblock_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified.
    Pre-encode RGB SHA
    `784cda3f13d7927787e7c775e62b474f7b4e206a5cc31d625ecaec5270983e73`
    differs from the compressed source RGB SHA
    `70382f9c4cb6595ac8516a542a393b6fc50efceba83edc27c2de5862fa8549b7`.
    Marker bbox stayed `(8, 8, 24, 24)` on every frame. Hard
    edge Δ stayed ≥ 200 with drop within 8 and 0 intermediate
    step pixels.
    - compressed source: ratio **3.14367560**, hard-edge Δ
      **213.64024390**, MAD **0**
    - `subtle_deblock`: ratio **2.84846986** (Δ −0.29520574),
      hard-edge Δ **213.64024390** (drop 0), MAD
      **0.20087499**; plan hash
      `sha256:3455f03bed79f042707388a53db650f4a7fd4120652c843e59dca28c5a4c77ee`
    - `medium_deblock`: ratio **2.90218102** (Δ −0.24149458),
      hard-edge Δ **213.63842073** (drop −0.00182317), MAD
      **0.21234547**; plan hash
      `sha256:c4532a2999f3d16ddaa71d4b534c3d2456cf3839504cc6c5c7042bf6cdd7de14`
    - `strong_deblock`: ratio **2.73835322** (Δ −0.40532238),
      hard-edge Δ **213.63848780** (drop −0.00175610), MAD
      **0.39001840**; plan hash
      `sha256:638b55df91748a5877201a999f258964ea250fb4561ae078a5e4b92332888900`
    - Intensity order locked by MAD vs compressed source:
      subtle 0.20087499 < medium 0.21234547 < strong
      0.39001840 (span 0.18914341). All applying residual
      ratios are below the compressed source; strong ratio
      is also below medium (2.73835322 < 2.90218102). The
      subtle residual ratio is slightly below medium, which
      is the documented 7.1.5 `weak` vs `strong` behavior at
      default thresholds and is not used as order evidence.
    - `report_only`: empty graph; ratio and pixel SHA
      identical to the compressed source; plan hash
      `sha256:ea1c0cf7daed66cf36135abfc8cb0406c37ba2988db87af3413f5c18b22ee3c6`
    Temporary workdirs were removed; the repo had no leftover
    media.
  - `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest
    tools/tests/test_s10_*guardrail*.py -q`: **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `deband` / denoise / sharpen / eq / LUT /
  deflicker / optical / white-balance stand-ins, no invented
  block-artifact detection, must-not-modify trees including
  `deband/` untouched, public 87-task counts stay 0/62/12/13
  (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `fe701d8cf6f11d5391cbdf1bae5c9bef1380ee7e`, unmodified, push
  URL DISABLED. No other Phase 30 increments were replayed in
  this commit, and 30.05 workbench assembly was not started.
