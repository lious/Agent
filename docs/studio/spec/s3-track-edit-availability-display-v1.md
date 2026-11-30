# s3 I-006 video muted/solo and TrimPlanner availability display DEV API v1 (Increment 3.92)

Status: official PLAN plus a DEV/interface implementation slice.
Base 03cd540cdb2f94c3de7e7a40c688128239f3f70f was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the already
written I-006 leftovers — video muted/solo on SetTrackState, and
TrimPlanner surfaces — then lands display-only DEV bindings.
Sources: s3 (SetTrackState{trackId,locked?,muted?,solo?,syncLock?};
muted 视频透明、音频静音但时间不动；任一 video solo 仅输出 solo
视频，audio solo 按 bus 依赖闭包保留，caption solo 单独类别不静音
画面；任一 syncLock=true 且 locked 的轨需要移动→整体拒绝，不静默
不同步；锁定的同步轨若被要求移动就整体拒绝), I-006 remainingScope
(TrimPlanner surfaces still not added; video muted/solo on
SetTrackState stay unopened; 不静默破同步 remains a standing rule),
ADR 0128 (SetTrackState opens locked and/or syncLock only; video
mute/solo still fail local admission as FEATURE_NOT_IMPLEMENTED;
audio muted/solo stay SetAudioTrackState; a locked syncLock track
that a default ripple would have to move is SYNC_LOCKED and does
not half-write or silently desync), and the official I-006
deliverable path packages/studio_document/lib/trim_planner.dart
which is still not added.

It is not a SetTrackState muted/solo write path, not a TrimPlanner
runtime, not a new invert algebra, not an I-007 remapping or nest
runtime, not a P2 implementation, not a lumaWipe / I-059 / I-060 /
4B runtime, not a pixel Flutter widget tree, and not a
FoundationApp four-zone rewrite. I-010 caption safe-area (2.94) and
I-023 non-1x audio pitch policy (2.83) are not this slice. I-006,
I-007, I-008, and I-026 are not marked complete.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize opening video
muted/solo on SetTrackState, adding a TrimPlanner runtime,
inventing a new invert algebra, silently breaking sync, or claiming
real-device, paid-API, or store-release acceptance.

`TrackEditAvailabilityDisplay.present()`:

- presents already-opened SetTrackState fields `locked` and
  `syncLock` as available meta-ops. The track's own lock does not
  block those meta-ops
- presents video `muted` / `solo` on SetTrackState as specified by
  s3 (muted video is transparent and time does not move; any video
  solo outputs only soloed video) and as not opened. A request to
  start that write path is refused (`FEATURE_NOT_IMPLEMENTED`)
- presents audio muted/solo as remaining on `SetAudioTrackState`,
  not as a newly opened SetTrackState field. This slice does not
  requalify audio mute
- presents caption solo as a separate category that does not mute
  picture, and as not opened on SetTrackState
- presents the planned TrimPlanner surface
  (`packages/studio_document/lib/trim_planner.dart`) as not added.
  Asking this display slice to plan or apply a trim through that
  surface is refused
- presents the standing rule 不静默破同步: a locked `syncLock`
  track that would have to move is `SYNC_LOCKED`; the command does
  not half-write or silently desync
- does not invent a new invert algebra. InversePatch kind stays
  `restoreSnapshot`
- does not write ProjectDocument. `user_version` stays 9
- does not invent a semantic-tree widget API or rewrite
  FoundationApp into finished four-zone chrome
- I-035, I-055, I-059, I-061, FilmCraft mapping, Look/three-view
  preview, play visual vocabulary, VoiceProfile display,
  TemplateSlot presentation, EffectRegistry availability, and
  speed-mapping display are not reopened. I-049 / I-050 runtimes
  stay closed

## P2 — errors

- `TRACK_VIDEO_MUTE_SOLO_NOT_OPENED` — video muted/solo is
  presented as opened on SetTrackState, or this slice is asked to
  start that write path
- `TRIM_PLANNER_SURFACE_NOT_ADDED` — a TrimPlanner surface is
  presented as added, or this slice is asked to plan or apply a
  trim through it
- `SYNC_MUST_NOT_BREAK_SILENTLY` — a command is presented as
  allowed to silently desync a locked syncLock track
- `INVERT_ALGEBRA_NOT_INVENTED` — a new invert algebra is invented
  or presented as opened
- `FEATURE_NOT_IMPLEMENTED` — already admitted: video mute/solo
  still fail local admission
- `SYNC_LOCKED` — already admitted: a locked syncLock track that
  would have to move refuses the whole command and does not
  half-write

## P3 — tests

1. `locked` and `syncLock` are presented as available SetTrackState
   meta-ops; video muted/solo are not opened; a write-path start is
   refused.
2. Audio muted/solo remain on SetAudioTrackState; caption solo is a
   separate category and does not mute picture; neither is opened
   on SetTrackState here.
3. TrimPlanner is presented as not added; planning or applying a
   trim through that surface is refused.
4. Silently breaking sync is refused; a locked syncLock move is
   `SYNC_LOCKED` and does not half-write; no new invert algebra.
5. No remapping/nest/P2 runtime, no widget tree or FoundationApp
   rewrite; I-004 stays unopened; `user_version` stays 9. Frozen
   I-006 sync-lock suites are re-run and not rewritten.

## P4 — landing

I-006 remains partial and is not marked complete. I-006
remainingAcceptance stays empty. I-007 remainingAcceptance stays
empty. I-008 remainingAcceptance is unchanged. I-025, I-026, and
I-038 remain partial. The I-037 remainingScope sentence
「签名包导入与 FTS 召回仍未打开」 is kept. Counts stay 0/62/12/13.
