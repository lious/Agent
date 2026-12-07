# ADR 0547 — Motion finisher bake planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 36.01

## Context

Phase 36 is a delivery finisher-bake suite: compose
already-landed Phase planners into export-bound
`filter_complex` graphs and pin them into render-queue
fingerprints. Editors need a Web-safe motion-domain bake
planner that, given an ordered list of in-package finisher
preset ids (or a catalogued bake preset), calls only the
existing `SmartblurPlanner` / `DblurPlanner` APIs, skips
`report_only` / empty / insufficient segments, rewrites
intermediate pads onto stable `mf*` labels with a single
`[vout]` terminus, and never hand-writes a second
`smartblur=` / `dblur=` semantic. The work belongs in
`packages/studio_motion_fx/lib/src/finisher_bake/`.
`smartblur/`, `dblur/`, `shear/`, `social_fit/`,
`inverse_telecine/`, and other Phase 9–35 motion sources
were left untouched except for a barrel append. Isolated
replay kept dest barrel order (ending in `smartblur` after
35.01) and only appended
`export 'src/finisher_bake/finisher_bake.dart';`. The
increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in
the originating clone, and must not wire the default
workbench (reserved for 36.05 / ADR 0551). Dest was still
at the Phase 36 plan tip
`6fcdd7a1d1362327e0df5666ee43cdfa75a2b7b7` matching the
clone unique parent; file contents were copied onto that tip
rather than cherry-picking or fast-forwarding the clone SHA
`07d36d31cf7226e70ac4c12d1544b1d16875f125`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) keeps
320×180 and 48 frames under the locked bake graphs on the
official plate. Traps this increment must not treat as a
pass:

- Compose only applied segments from `SmartblurPlanner` /
  `DblurPlanner`. `report_only`, empty graphs, and
  insufficient underlying plans are skipped (no pad). When
  every candidate is skipped the bake emits an empty graph
  with `insufficientBakeSpec`.
- `social_fit` and other frame-count-changing operators are
  `invalidBakeSpec` with an empty graph (no clamp).
- Multi-segment chains rewrite pads to `mf0`, `mf1`, … and
  end at `[vout]`. Parallel leftover pads without a single
  terminus are refused by construction.
- Default `motion_bake_smartblur_mild` must stay bit-identical
  to Increment 35.01 mild
  (`[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]`).
- Contrasts `gblur` / `avgblur` / `boxblur` must not pass as
  motion bake. The planner never emits `enable=` or launches
  FFmpeg.

Isolated state keys for later workbench assembly are under
`finisherBake*` / `p36-bake-*` (36.05). This commit does not
create ADR 0548–0551.

## Decision

1. Add `MotionFinisherBakePlanner` with catalogued presets
   `motion_bake_smartblur_mild` (workbench default),
   `motion_bake_smartblur_strong`,
   `motion_bake_dblur_horizontal`,
   `motion_bake_dblur_vertical`,
   `motion_bake_mild_then_horizontal`, and `report_only`.
2. Resolve each segment through the existing planners only;
   strip `[0:v]`/`[vout]` labels and restitch with `mf*` pads.
3. Ship `tools/local_render_ai/motion_finisher_bake_e2e.sh`
   (mode `100755`, unique env `STUDIO_P36_MOTION_BAKE_E2E_DIR`)
   locking the SHAs below on the official 320×180 / 48-frame
   board.

## Consequences

Independent verification on dest after copy + this ADR
(`PATH=/workspace/toolchains/flutter/bin:$PATH`, 2026-12-07
Asia/Shanghai):

- `dart analyze packages/studio_motion_fx`: 0 issues
- `dart test packages/studio_motion_fx`: **650/650**
  (baseline 628 + 22)
- E2E OK on `/usr/bin/ffmpeg` 7.1.5-0+deb13u1 with unique
  `STUDIO_P36_MOTION_BAKE_E2E_DIR`

Independently measured E2E (source SHA
`0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`):

- `motion_bake_smartblur_mild`
  `[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]`
  SHA `a2ff394254bb56c4c9fa45f05848c194aae55bf8850e1a71cfcfa6a44ee41b42`
- `motion_bake_smartblur_strong` SHA
  `b23613ecfcc4c46532cb8519d95b68163351597555e7558cf9056fe2764a3395`
- `motion_bake_dblur_horizontal` SHA
  `ebc999fa762f659bbcf363bf2564d299623e84745aebe506797150dfc1c30987`
- `motion_bake_dblur_vertical` SHA
  `6ca9f1ffd2e2d86adacc99221e5588f557c7a233473bab7871804200313e3d30`
- `motion_bake_mild_then_horizontal`
  `[0:v]smartblur=…[mf0];[mf0]dblur=…[vout]` SHA
  `27ae52473c30ed3ca18c2e53d217022d1327331993e20959a52e3e80e39a65df`
  (48 frames; ≠ source and ≠ either solo)
- `report_only` / all-skipped `insufficientBakeSpec` /
  `social_fit` `invalidBakeSpec`: copy_source, SHA = source

Redlines: LICENSE.core sha256
`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
untouched; no new `dart:io`; no unsafe int64 literals;
public 87-task counts `0/62/12/13` untouched; frozen tests /
remainingAcceptance / SQLite `user_version` untouched.
Teammate clone `/workspace/studio-p36-motion-bake` left at
`07d36d31cf7226e70ac4c12d1544b1d16875f125`. This commit
writes only ADR 0547. 36.02–36.05 were not started.
