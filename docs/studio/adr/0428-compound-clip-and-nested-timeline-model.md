# ADR 0428 — Compound clip and nested timeline model

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 12.03 / @字幕导出

## Context

Phase 12 needed a Web-safe document model for packing a parent-timeline
selection into a reusable compound clip, instantiating that definition in
more than one place, stepping into the nested timeline, and decomposing
it back — without importing `dart:io` into `packages/studio_document`,
and without rewriting the frozen Phase 5B compound-clip ops.

## Decision

1. **`CompoundClipDefinition`**, **`TimelineClip`**, **`NestedTimelineRef`**,
   and **`CompoundClipManager`** form the 12.03 model. `pack()` computes
   the envelope duration and relative offsets from a selection.
2. **Reuse and step-in edit.** Multiple instances share one definition.
   `stepInEdit()` propagates definition changes to instances while
   keeping per-instance in/out trims and IDs. If a definition shrinks
   past an instance trim, the engine clamps safely and records a
   `COMPOUND_CLIP_SOURCE_CLAMPED` warning.
3. **`decomposeInPlace()`** restores members onto the parent timeline
   with original relative timing. Decomposition may be single-level or
   recursive.
4. **Safety.** Cycle detection throws `COMPOUND_CLIP_CYCLE_DETECTED`
   (with the cycle path). Nesting deeper than `defaultMaxNestingDepth`
   (8) throws `COMPOUND_CLIP_MAX_DEPTH_EXCEEDED`. Definitions, manager
   state, and results have canonical JSON round-trips and a canonical
   hash.

## Consequences

- `packages/studio_document/lib/` stays zero `dart:io`.
- This is a document-layer engine. It does not replace the existing
  Phase 5B `CreateCompoundClipOp` / `DecomposeCompoundClipOp` command
  path, and it is not yet wired into the default workbench chrome.
