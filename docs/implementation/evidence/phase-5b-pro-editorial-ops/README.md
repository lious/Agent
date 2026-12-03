# Phase 5B professional timeline trim and structure-edit engine

Code-layer slice on `studio_nle_ops` (pure Dart, zero `dart:io` in `lib/`).
This is not an I-005 / I-007 completion and does not occupy a fixed ADR
number; the integrator assigns the increment / ADR on merge.

## Scope

- Four reversible trim tools on the existing `NleEngine` / `NleOp` algebra:
  `RippleTrimOp`, `RollEditOp`, `SlipClipOp`, `SlideClipOp`.
- Linked A/V detach, relink, and independent J/L-cut edges:
  `DetachAudioOp`, `RelinkAudioOp`, `SplitEditJLCutOp`.
- Compound / nest pack and expand: `CreateCompoundClipOp`,
  `DecomposeCompoundClipOp`. Cycle and depth checks reuse the admitted
  `NestResolver` (max depth 8). This does not claim I-007 complete,
  open a remapping runtime, or invent TrimPlanner / PlanGraph.
- Pure-Dart `MulticamAudioSync`: time-domain normalized cross-correlation
  of PCM buffers, with deterministic silent / too-short / no-correlation
  results. This estimates a sample offset and a confidence; it is not a
  verified acoustic-quality claim.

## Inverse convention

Inverses follow the existing 4.88 `NleEngine` contract: `apply` returns a
`RestoreSlice` of the pre-image sequences / transitions / link groups /
effects / captions / markers. Re-applying `result.inverse` restores the
canonical document hash. This slice does not add field-level invert for
Slip / Roll / Slide.

Illegal or out-of-range inputs throw a `StudioException` and leave the
caller’s document unchanged (work happens on a cloned JSON map). Mid-batch
failures still abort with `NLE_BATCH_ABORTED`.

## Bounds

Ripple / roll / slip / slide check source media bounds, a strictly
positive remaining duration, adjacency (roll / slide), track locks, and
the existing frame / sample grid helpers. J/L-cut requires an existing
A/V link group and updates the audio member offset (`audioStart - videoStart`).
Compound creation refuses a cross-sequence selection, a partial external
link group, and unselected media that would collide with the packed span.

## Honesty

`NleEngine.i005Claimed`, `i007Claimed`, `i004AttachOpened`,
`trimPlannerInvented`, and `planGraphInvented` remain false. The 4.88
round-trip suite is unchanged. `studio_document` production code, frozen
tests, `task-status.json`, `multidevice-status.json`, `LICENSE.core`, and
SQLite `user_version = 9` are not modified.
