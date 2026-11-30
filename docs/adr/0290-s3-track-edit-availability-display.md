# ADR 0290 — I-006 video muted/solo and TrimPlanner display-only DEV interface

Status: accepted Increment 3.92 plan plus DEV/interface implementation.
Base `03cd540cdb2f94c3de7e7a40c688128239f3f70f` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s3 I-006 video muted/solo and TrimPlanner availability display DEV API v1](../studio/spec/s3-track-edit-availability-display-v1.md).

s3 already writes SetTrackState including muted and solo, the
meaning of video mute (transparent, time does not move) and video
solo (only soloed video is output), that caption solo is a separate
category and does not mute picture, and that a locked syncLock
track which would have to move refuses the whole command (不静默
不同步). ADR 0128 already opened locked and/or syncLock on
SetTrackState and left video muted/solo and TrimPlanner surfaces
unopened. I-006 remainingScope still lists those two leftovers and
the standing rule 不静默破同步. This increment fills the missing
display component-interface contract and does not open those
runtimes, invent a new invert algebra, or silently break sync.

## Decision

1. Present `locked` and `syncLock` as already-available SetTrackState
   meta-ops. Present video muted/solo as specified by s3 and as not
   opened on SetTrackState.
2. Present audio muted/solo as remaining on SetAudioTrackState.
   Present caption solo as a separate category that does not mute
   picture, and as not opened here.
3. Present the planned TrimPlanner surface as not added. Do not
   plan or apply trims through a new planner runtime.
4. Refuse silently breaking sync. Do not invent a new invert
   algebra. I-006 remains partial. `user_version` stays 9.
   Speed-mapping display and earlier 3.87–3.91 slices are not
   reopened.

## Consequences

A later official I-006 slice may open video muted/solo on
SetTrackState or add TrimPlanner after those surfaces are
officially opened. This increment does not open them, download
production weights, or mark I-006 complete.
