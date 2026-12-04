# ADR 0483 — Speaker-energy multicam auto-switch planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 23.02

## Context

Phase 23 is a delivery and live-cut suite: VO/narration timing
alignment, speaker-energy multicam auto-switch, auto chapter
suggestions, and slate / lower-third / end-card packaging. Editors
need a Web-safe planner that, given per-angle energy envelopes
aligned onto a shared public timeline, emits automatic picture
cut points (and a following or locked-master audio plan) without
replacing the Increment 19.01 multicam synchronizer or the
ADR 0427 manual switch session (`MulticamSwitchPoint` /
`MulticamAngleSwitcher` / `MulticamSwitchSession`). The work
belongs in `packages/studio_nle_ops/lib/src/multicam_auto_switch/`.
Public types use the `SpeakerEnergyAutoSwitch*` /
`EnergyDrivenCutPoint` / `AutoSwitch*` / `EnergyEnvelopeSample`
names so they do not collide with those earlier types.
`lib/src/multicam/**` and `multicam_sync` sources were left
untouched. Because dest already exported `broll_insert` and
`filler_cut` from Phase 21–22, isolated replay kept those
exports in dest order and only appended
`export 'src/multicam_auto_switch/multicam_auto_switch.dart';`.
The increment must stay Web-safe (no `dart:io`, no dart2js-
unsupported 64-bit integer literals; integer caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for a later assembly increment).

## Decision

1. **`SpeakerEnergyAutoSwitchPreset` / `SpeakerEnergyAutoSwitchConfig`**
   catalogue four presets. The Phase 23 plan did not specify
   numeric defaults; the following distinguishable values are
   used:

   - `talk_show` — minShot 1500 ms, hysteresisRatio 0.12,
     holdEnergyFloor 0.15, lockMasterAudio false
   - `podcast_two_shot` — minShot 2000 ms, hysteresisRatio 0.20,
     holdEnergyFloor 0.12, lockMasterAudio false
   - `panel_fast` — minShot 800 ms, hysteresisRatio 0.06,
     holdEnergyFloor 0.10, lockMasterAudio false
   - `interview_locked_master` — minShot 1800 ms,
     hysteresisRatio 0.15, holdEnergyFloor 0.15,
     lockMasterAudio true

2. **`SpeakerEnergyAutoSwitchPlanner`** holds each angle's energy
   with zero-order hold on a frame grid. A cut is taken only when
   a new angle both leads and exceeds the current angle by the
   hysteresis ratio. Candidates below the energy floor are
   suppressed as `low_confidence`, near-ties as
   `energy_too_close`, and intervals shorter than minShot as
   `min_shot_hold`. Sample timestamps are aligned with
   `publicMs = timestampMs + syncOffsetMs`. The compiled
   `AutoSwitchFfmpegCompose` graph uses `trim` / `atrim` /
   `concat` (not `overlay`). When `lockMasterAudio` is true, the
   picture still switches but audio stays on the master angle.
   Plans round-trip through key-sorted canonical JSON. The
   planner does not spawn FFmpeg.

3. **`studio_nle_ops.dart`** on dest keeps the existing order and
   appends only
   `export 'src/multicam_auto_switch/multicam_auto_switch.dart';`
   after `broll_insert` and `filler_cut`. This module only
   **plans auto cut points**; it does not replace 19.01 sync or
   ADR 0427 manual switch sessions.

4. **`tools/local_render_ai/multicam_auto_switch_e2e.sh`** (mode
   `100755`) synthesizes an 8.000 s / 30 fps / 320×240
   red / blue / green three-angle fixture, plans `talk_show` and
   `interview_locked_master`, composites both graphs with real
   FFmpeg 7.1.5, and checks cut times, mid-shot colours, A/V
   delta, and whether audio follows the picture or stays locked
   to the master. Temporary media lives only under
   `/tmp/studio_multicam_auto_switch_e2e.*` and is removed on
   exit.

## Consequences

- New `lib/src/multicam_auto_switch/` sources and
  `test/multicam_auto_switch_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p23-multicam-auto-switch` @
  `8b6fc02a7f5252b79a3bdf2463e25962f9be2a48` onto dest HEAD
  `8e334884ab80181eeb80d48aa25491cf66fc690c` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_nle_ops`: 0 issues
  - `dart test packages/studio_nle_ops`: **229/229**
    (post-22.02 baseline 217 + **12/12** in
    `multicam_auto_switch_test.dart`)
  - `bash tools/local_render_ai/multicam_auto_switch_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5. Cuts at 3000 ms → `cam_b` and
    6000 ms → `cam_c` (0 ms error). Shots:
    0–3000 `cam_a`, 3000–6000 `cam_b`, 6000–8000 `cam_c`.
    A 400–700 ms energy spike is held as `min_shot_hold`.
    `talk_show` planned 8.000 s, measured 7.966667 s
    (error 0.033333 s), 240 frames, video 7.966667 s, audio
    7.957 s, A/V delta 0.009667 s. Mid-shot frames are red /
    blue / green at 1.500 / 4.500 / 7.000 s; audio follows
    the picture (1.5 s 440 Hz, 4.5 s 880 Hz, 7.0 s 1320 Hz).
    `interview_locked_master` uses the same picture cuts, with
    audio locked to master 440 Hz for the full 0–8000 ms.
    Workdir `/tmp/studio_multicam_auto_switch_e2e.*` was
    removed; the repo had no leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, `LICENSE.core` / SQLite `user_version` / frozen
  tests / `pubspec.yaml` untouched. The source clone was left
  unmodified. Dest barrel still exports `broll_insert`,
  `filler_cut`, and `multicam_auto_switch` in that order.
