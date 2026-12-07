# ADR 0549 — Color finisher bake planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 36.03

## Context

Phase 36 is a delivery finisher-bake suite: compose
already-landed Phase planners into export-bound
`filter_complex` graphs and pin them into render-queue
fingerprints. Editors need a Web-safe color-domain bake
planner that, given an ordered list of in-package finisher
preset ids (or a catalogued bake preset), calls only the
existing `ExposurePlanner` / `ColorholdPlanner` APIs, skips
`report_only` / empty / insufficient segments, rewrites
intermediate pads onto stable `cf*` labels with a single
`[vout]` terminus, and never hand-writes a second
`exposure=` / `colorhold=` semantic. The work belongs in
`packages/studio_color_hdr/lib/src/finisher_bake/`.
`exposure/`, `colorhold/`, `chromashift/`, `chromanr/`, and
other Phase 9–35 color sources were left untouched except
for a barrel append. Isolated replay kept dest barrel order
(ending in `colorhold` after 35.03) and only appended
`export 'src/finisher_bake/finisher_bake.dart';`. The
increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in
the originating clone, and must not wire the default
workbench (reserved for 36.05 / ADR 0551). Dest had already
moved through 36.01 / ADR 0547 to
`c51a1249f145149bc3d2093ed5ad72b188f4d8e6` since the
clone's unique parent
`6fcdd7a1d1362327e0df5666ee43cdfa75a2b7b7` (Phase 36 plan);
file contents were copied onto the current tip rather than
cherry-picking or fast-forwarding the clone SHA
`25af28982a3990d5731b5bfb3d53384009b0603b`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) keeps
320×180 / 48 frames / 2.000 s under the locked bake graphs
on the official plate. Traps this increment must not treat
as a pass:

- Compose only applied segments from `ExposurePlanner` /
  `ColorholdPlanner`. Default domain order is **exposure
  then colorhold**. Colorhold before exposure is
  `invalidBakeSpec` with an empty graph (no clamp).
- `report_only`, empty graphs, and insufficient underlying
  plans are skipped (no pad). When every candidate is
  skipped the bake emits an empty graph with
  `insufficientBakeSpec`.
- Exposure segments keep ADR 0539 form (no trailing
  `format=yuv420p`). Colorhold segments keep the full ADR
  0544 `format=gbrp,…,format=yuv420p` sandwich; omitting
  `format=gbrp` or using yuv-direct colorhold is not a
  pass (yuv-direct SHA `036b9737…`).
- Multi-segment chains rewrite pads to `cf0`, `cf1`, … and
  end at `[vout]`.
- Default `color_bake_colorhold_red` must stay bit-identical
  to Increment 35.03 red.
- Contrasts `selectivecolor` / `eq` / `hue` / `vibrance` /
  `chromashift` must not pass. The planner never emits
  `enable=` or launches FFmpeg.

Isolated state keys for later workbench assembly are under
`colorFinisherBake*` / `p36-color-bake-*` (folded into
`finisherBake*` at 36.05). This commit does not create ADR
0548 / 0550 / 0551.

## Decision

1. Add `ColorFinisherBakePlanner` with catalogued presets
   including `color_bake_colorhold_red` (workbench default),
   `color_bake_colorhold_blue`, exposure singles, dual
   `exposure_plus_half→colorhold_red`, and `report_only`.
2. Resolve each segment through the existing planners only;
   strip `[0:v]`/`[vout]` labels and restitch with `cf*` pads
   while preserving exposure's no-trailing-format policy and
   colorhold's gbrp sandwich.
3. Ship `tools/local_render_ai/color_finisher_bake_e2e.sh`
   (mode `100755`, unique env `STUDIO_P36_COLOR_BAKE_E2E_DIR`)
   locking the SHAs below on the official board.

## Consequences

Independent verification on dest after copy + this ADR
(`PATH=/workspace/toolchains/flutter/bin:$PATH`, 2026-12-07
Asia/Shanghai):

- `dart analyze packages/studio_color_hdr`: 0 issues
- `dart test packages/studio_color_hdr`: **508/508**
  (baseline 486 + 22)
- E2E OK on `/usr/bin/ffmpeg` 7.1.5-0+deb13u1 with unique
  `STUDIO_P36_COLOR_BAKE_E2E_DIR`

Independently measured E2E (source SHA
`0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`):

- colorhold_red
  `[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]`
  SHA `747ab8af9849da3fda4972d1692e3b4d0f84b4528aad0273a2d668e89ac70fc1`
- colorhold_blue SHA
  `8ac844d6e3555545f92c4b5927cc1f9b6fc51f6d761be3d461388252c62ac5c3`
- exposure_plus_half
  `[0:v]exposure=exposure=0.5:black=0[vout]` SHA
  `254cb3a2565fad9f34f4e81668d2f164c600e5069c30bba975b69471a641590f`
- exposure_plus_1 SHA
  `51c89b23179cde67317e8155d74a05dce18d2db76e17f83dbed40dcc672ab351`
- dual exposure→colorhold_red
  `[0:v]exposure=exposure=0.5:black=0[cf0];[cf0]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]`
  SHA `ec727b8c1991270ba430f6db319dadec8482c0485648536116c1769c8539c428`
  (≠ red / half / blue / plus1)
- skip / empty / invalid order: copy_source = source SHA
- gbrp sandwich ≠ yuv-direct SHA
  `036b97370c46373c92b947a0168742da6455a86c476cf0891be7933a0c0ba05c`

Redlines: LICENSE.core sha256
`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
untouched; no new `dart:io`; no unsafe int64 literals;
public 87-task counts `0/62/12/13` untouched; frozen tests /
remainingAcceptance / SQLite `user_version` untouched.
Teammate clone `/workspace/studio-p36-color-bake` left at
`25af28982a3990d5731b5bfb3d53384009b0603b`. This commit
writes only ADR 0549. 36.02 / 36.04 / 36.05 were not started.
