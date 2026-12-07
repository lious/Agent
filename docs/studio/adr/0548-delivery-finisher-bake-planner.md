# ADR 0548 — Delivery finisher bake planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 36.02

## Context

Phase 36 is a delivery finisher-bake suite: compose
already-landed Phase planners into export-bound
`filter_complex` graphs and pin them into render-queue
fingerprints. Editors need a Web-safe delivery-domain bake
planner that, given an ordered list of in-package delivery
finisher preset ids (or a catalogued bake preset), calls only
the existing `DeliveryCropPlanner` / `DeliveryScalePlanner` /
`DeliveryFillbordersPlanner` / `DeliveryBlackPadPlanner`
APIs, skips `report_only` / empty / insufficient segments,
rewrites intermediate pads onto stable `v*` labels with a
single `[vout]` terminus, and never hand-writes a second
`crop=` / `tpad=` / `scale=` semantic. The work belongs in
`packages/studio_interchange/lib/src/delivery_finisher_bake/`.
`delivery_crop/`, `delivery_scale/`, `delivery_fillborders/`,
`delivery_black_pad/`, `freeze_hold/`, `letterbox_crop/`,
`social_fit` (motion), and `ai_pipeline_render_compiler`
were left untouched except for a barrel append. Isolated
replay kept dest barrel order (ending in `delivery_black_pad`
after 35.02) and only appended
`export 'src/delivery_finisher_bake/delivery_finisher_bake.dart';`.
The increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in
the originating clone, and must not wire the default
workbench (reserved for 36.05 / ADR 0551). Dest had already
moved through 36.01 / ADR 0547 and 36.03 / ADR 0549 to
`83074cc831529652cd370809ae55a33efdf2858b` since the
clone's unique parent
`6fcdd7a1d1362327e0df5666ee43cdfa75a2b7b7` (Phase 36 plan);
file contents were copied onto the current tip rather than
cherry-picking or fast-forwarding the clone SHA
`075dc0eb055c07731aee2350091197465cb61516`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) on the
official plate confirms the locked default chain. Traps this
increment must not treat as a pass:

- Domain order is geometry (scale / crop / fillborders)
  **then** black pad. Black pad before crop is
  `invalidBakeSpec` with an empty graph (no clamp).
- `report_only`, empty graphs, and insufficient underlying
  plans are skipped (no pad). When every candidate is
  skipped the bake emits an empty graph with
  `insufficientBakeSpec`. Info note
  `bakeFromPresetDefaults` may accompany preset-driven
  defaults without inventing new filter tokens.
- Never emit `stop_mode=clone`; clone remains `freeze_hold`
  territory. Never substitute `letterbox_crop` / `social_fit`.
- Intermediate pads rewrite to `v1`…; final pad is always
  `[vout]`. The planner never emits `enable=` or launches
  FFmpeg.
- Default `delivery_bake_crop_then_black_1s` must match the
  Phase 36 plan lock:
  `[0:v]crop=160:90:80:45,format=yuv420p[v1];[v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]`.

Isolated state keys for later workbench assembly fold under
`finisherBake*` / `p36-bake-*` (36.05). This commit does not
create ADR 0550 / 0551 (0547 and 0549 already exist).

## Decision

1. Add `DeliveryFinisherBakePlanner` with catalogued presets
   `delivery_bake_crop_then_black_1s` (workbench default),
   `delivery_bake_crop_then_black_2s`, and `report_only`,
   stitching applied crop/scale/fillborders/black-pad child
   graphs only.
2. Enforce geometry-then-black-pad order; rewrite pads; refuse
   clone / social_fit / letterbox substitutes.
3. Ship `tools/local_render_ai/delivery_finisher_bake_e2e.sh`
   (mode `100755`, unique env
   `STUDIO_P36_DELIVERY_BAKE_E2E_DIR`) locking the SHAs below.

## Consequences

Independent verification on dest after copy + this ADR
(`PATH=/workspace/toolchains/flutter/bin:$PATH`, 2026-12-07
Asia/Shanghai):

- `dart analyze packages/studio_interchange`: 0 issues
- `dart test packages/studio_interchange`: **443/443**
  (baseline 422 + 21)
- E2E OK on `/usr/bin/ffmpeg` 7.1.5-0+deb13u1 with unique
  `STUDIO_P36_DELIVERY_BAKE_E2E_DIR`

Independently measured E2E (source SHA
`0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`,
4147200 B, 320×180 / 48 frames / 2.000 s):

- `delivery_bake_crop_then_black_1s`
  `[0:v]crop=160:90:80:45,format=yuv420p[v1];[v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]`
  SHA `dc0a61eea5cdf867f55e21fae903b1bd0196071bcc13f08ac6fe9b561cd73227`
  (72 frames / 160×90 / 3.000 s / 1555200 B); tail Y
  min=max=mean=16, UV all 128
- `report_only` / empty_spec / invalid_order (pad then crop):
  copy_source, SHA = source, empty graph

Redlines: LICENSE.core sha256
`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
untouched; no new `dart:io`; no unsafe int64 literals;
public 87-task counts `0/62/12/13` untouched; frozen tests /
remainingAcceptance / SQLite `user_version` /
`freeze_hold` / `ai_pipeline_render_compiler` untouched.
Teammate clone `/workspace/studio-p36-delivery-bake` left at
`075dc0eb055c07731aee2350091197465cb61516`. This commit
writes only ADR 0548. 36.04 / 36.05 were not started.
