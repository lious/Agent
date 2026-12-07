# ADR 0550 — Audio finisher bake planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 36.04

## Context

Phase 36 is a delivery finisher-bake suite: compose
already-landed Phase planners into export-bound
`filter_complex` graphs and pin them into render-queue
fingerprints. Editors need a Web-safe audio-domain bake
planner that, given an ordered list of in-package audio
finisher preset ids (or a catalogued bake preset), calls only
the existing `DynaudnormPlanner` / `ApadPlanner` APIs, skips
`report_only` / empty / insufficient segments, rewrites
intermediate pads onto stable `a*` labels with a single
`[aout]` terminus, and never hand-writes a second
`dynaudnorm=` / `apad=` semantic. The work belongs in
`packages/studio_audio_dsp/lib/src/finisher_bake/`.
`dynaudnorm/`, `apad/`, and sibling DSP packages were left
untouched except for a barrel append. Isolated replay kept
dest barrel order (ending in `apad` after 35.04) and only
appended `export 'src/finisher_bake/finisher_bake.dart';`.
The increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in
the originating clone, and must not wire the default
workbench (reserved for 36.05 / ADR 0551). Dest had already
moved through 36.01 / ADR 0547, 36.03 / ADR 0549, and 36.02 /
ADR 0548 to `2761eeaeb8455fcb4df2961218c516433a22acc1` since
the clone's unique parent
`6fcdd7a1d1362327e0df5666ee43cdfa75a2b7b7` (Phase 36 plan);
file contents were copied onto the current tip rather than
cherry-picking or fast-forwarding the clone SHA
`c17a798eb6a7985d7ebaf5fe246a27e38e4fd207`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) on the
official stereo board confirms the locked default chain.
Traps this increment must not treat as a pass:

- Domain order is dynaudnorm (short-window locked graph;
  original pad was `dn_out`) **then** apad (`pad_dur` /
  `whole_dur`; original pad was `ap_out`). Intermediate pads
  rewrite to `a1`…; the final endpoint must be `[aout]` only
  — never leave both `ap_out` and `dn_out` while asking the
  outer map for `aout`.
- Unknown id or illegal order (apad before dynaudnorm) is
  `invalidBakeSpec` with an empty graph (no clamp).
- `report_only`, empty graphs, and insufficient underlying
  plans are skipped (no pad). When every candidate is
  skipped the bake emits an empty graph with
  `insufficientBakeSpec`.
- Never emit a bare `apad` (this 7.1.5 binary pads forever
  without `pad_dur` / `whole_dur`). Never emit `loudnorm`
  (this binary upsamples 48 kHz → 192 kHz). Never change
  sample rate or channel count. Never emit `enable=`.
- Default `audio_bake_dynaudnorm_mild_then_apad_1s` must
  match the Phase 36 plan lock:
  `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];[a1]apad=pad_dur=1[aout]`.
- Do not claim V-024 / remainingAcceptance complete.

Isolated state keys for later workbench assembly fold under
`finisherBake*` / `p36-bake-*` (36.05). This commit does not
create ADR 0551.

## Decision

1. Add `AudioFinisherBakePlanner` with catalogued presets
   including `audio_bake_dynaudnorm_mild_then_apad_1s`
   (workbench default) and `report_only`, stitching applied
   dynaudnorm then apad child graphs only.
2. Enforce dynaudnorm-then-apad order; rewrite pads to a
   single `[aout]`; refuse bare apad / loudnorm / rate /
   channel rewrites.
3. Ship `tools/local_render_ai/audio_finisher_bake_e2e.sh`
   (mode `100755`, unique env
   `STUDIO_P36_AUDIO_BAKE_E2E_DIR`) locking the SHAs below.

## Consequences

Independent verification on dest after copy + this ADR
(`PATH=/workspace/toolchains/flutter/bin:$PATH`, 2026-12-07
Asia/Shanghai):

- `dart analyze packages/studio_audio_dsp`: 0 issues
- `dart test packages/studio_audio_dsp`: **519/519**
  (baseline 498 + 21)
- E2E OK on `/usr/bin/ffmpeg` 7.1.5-0+deb13u1 with unique
  `STUDIO_P36_AUDIO_BAKE_E2E_DIR`

Independently measured E2E (official stereo board SHA
`e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187`,
48 kHz / 2 ch / 144000 samples / 3.000 s):

- `audio_bake_dynaudnorm_mild_then_apad_1s`
  `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];[a1]apad=pad_dur=1[aout]`
  WAV SHA `76e454f29b2d593e828cdba0d4f37dda57348893246fbb9160a8ec3d948244ed`
  (4.000000 s / 192000 samples / 48 kHz / 2 ch)

Redlines: LICENSE.core sha256
`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
untouched; no new `dart:io`; no unsafe int64 literals;
public 87-task counts untouched; frozen tests /
remainingAcceptance / SQLite `user_version` untouched.
Teammate clone `/workspace/studio-p36-audio-bake` left at
`c17a798eb6a7985d7ebaf5fe246a27e38e4fd207`. This commit
writes only ADR 0550. 36.05 was not started. 音频 T-1
(I-023) was not touched.
