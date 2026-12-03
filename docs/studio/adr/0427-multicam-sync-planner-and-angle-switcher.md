# ADR 0427 — Multicam sync planner and angle switcher

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 12.02 / @美术设计

## Context

Phase 12 needed a Web-safe way to align N camera angles onto a common
timeline and then author live angle changes that flatten into ordinary
non-overlapping video/audio edits — without importing `dart:io` into
`packages/studio_nle_ops`, and without claiming a real multi-camera
capture session was recorded on this box.

## Decision

1. **`MulticamSyncPlanner`** aligns `MulticamAngleSource` inputs by
   `timecode` (`HH:MM:SS:FF` / millisecond forms; `;` is accepted as a
   frame delimiter but is not treated as SMPTE drop-frame),
   `audioPeakOffset`, or `clapMarker`. It reports per-angle drift,
   clamps negative offsets while preserving relative sync, enforces a
   maximum-drift check, and emits a `MulticamSyncPlan` with a
   `MulticamSyncQualityReport`. All contracts have canonical JSON
   round-trips.
2. **`MulticamAngleSwitcher`** records `MulticamSwitchPoint`s on a
   synchronized plan, supports `audioFollowVideo` and `lockedMasterAudio`,
   rejects overlaps, out-of-range times, and cuts into angles with no
   picture, and exposes `flattenToTimeline()` which emits a
   `MulticamFlattenedEditPlan` of gap-free, non-overlapping
   `MulticamTimelineEditOp`s with exact `sourceInMs` / `sourceOutMs`.

## Consequences

- `packages/studio_nle_ops/lib/` stays zero `dart:io`.
- Sync and flattening are deterministic planners. This increment does
  not claim waveform cross-correlation was run on real camera files,
  and it does not wire a live multicam viewer into the default
  workbench chrome.
