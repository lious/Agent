# S10 I-005 additive NLE edit-algebra operations (Increment 4.88)

This supplement adds a web-safe NLE algebra on top of the frozen
I-005 core. Official I-005 stays `partial`. SQLite `user_version`
stays 9. TrimPlanner, PlanGraph, and I-004 attach are not started.
Frozen I-005 sources and tests are not rewritten.

## Operations

`NleEngine.apply(document, op)` returns `{document, inverse}`:

- `InsertClip` — ripple insert of an existing asset interval
- `OverwriteClip` — carve-and-replace, later clips unmoved
- `ThreePointEdit` — insert or replace from three of
  {{sourceIn, sourceOut, timelineIn, timelineOut}}
- `LiftRange` — leave an explicit Gap
- `ExtractRange` — ripple-delete and close the hole
- `RateStretch` — constant rational rate (`ripple` or `fit`);
  `preservePitch` is refused
- `NleBatch` — atomic multi-op transaction

Inverses are exact: `apply(apply(s, op).document, inverse)` restores
the canonical `ProjectDocument` hash. Time is integer rational `Q`.

## Invariants and refusals

`CLIP_MEDIA_BOUNDS_EXCEEDED`, `TRACK_LOCKED`, `SYNC_LOCK_VIOLATION`,
`NEGATIVE_DURATION`, `OVERLAPPING_CLIPS`,
`THREE_POINT_UNDERDETERMINED`, `THREE_POINT_INCONSISTENT`,
`PITCH_PRESERVE_RUNTIME_CLOSED`, `NLE_BATCH_ABORTED`,
`I004_ATTACH_NOT_OPENED`. Honesty flags stay false.
