# Increment 4.97 — Cast, scenes, reversible timeline, and draft persistence

ADR: 0380. Base: 66a8c8ee0d4e1dd3afbc93463f80a833ffc4ee1a.

## Product surfaces
- The hub and left media drawer expose all 339 registered originals, including
  Looks, Scenes, Props. Applying any visible asset mounts it in a project;
  the hub opens a fresh draft. Existing library catalog/auxiliary rows remain
  available via All. There are six looks, each with four view images and four
  separate expression portraits, not 96 reconstructed expression/view meshes.
- Mounted character view and expression are immutable session-snapshot fields.
  The preview displays original PNGs; the inspector switches front/back/left/right
  and neutral/smile/surprised/focused. All edits undo/redo.
- Insert shifts subsequent clips on its track, splitting a straddling clip.
  Overwrite preserves material outside the replaced range. Split retains source
  in/rate; Lift preserves gaps; Extract ripples selected material on unlocked
  tracks; Duplicate inserts a source-identical copy; RateStretch preserves source
  span and ripples following clips. Trim steps move source boundaries.
  These are real in-memory timeline state operations aligned with studio_nle_ops
  semantics, not a new export/render backend. History stores immutable snapshots.
- Cmd/Ctrl+B and unmodified S split. Cmd/Ctrl+S saves (never splits).
  Delete/Backspace lift, Shift+Delete extracts, Cmd/Ctrl+D duplicates;
  Cmd/Ctrl+Z and Shift+Z undo/redo. Text-edit focus suppresses destructive keys.

## Storage contract
CreationDraftsStorage has async read/write of versioned JSON. Codec order is
stable; timestamps are UTC ISO8601. Payload contains draft IDs/title/type/date,
template identity, mounted prefabs/poses, tracks, clips/rates/source offsets.
Undo history is per-open session, not serialized. Loading malformed or unknown
schema data gives a visible warning and does not overwrite that stored data.
Writes are serialized; failure leaves the editable project in memory and shows
an honest warning. Loading precedes UI editing to avoid stale-load races.

Desktop delegates IO to studio_demo only: STUDIO_DRAFTS_DIR overrides the base
path; otherwise XDG_DATA_HOME or HOME/.local/share/studio/drafts.json is used.
Writes use sibling .pending then rename. Web uses injected key-value callbacks,
bound to browser localStorage in main. It is local to this browser/origin, not
cloud sync or IndexedDB. No credentials or model weights are stored.

## Compatibility
Do not change the five concurrent art-motion files, FoundationApp/WebStudioApp
constructors, frozen tests/remainingAcceptance, LICENSE.core, SQLite v9, task
counts 0/62/12/13 or XD 0/8/1/1. New editor libraries and Web adapter import no
platform IO. The historical IO-bearing FoundationApp barrel is unchanged.
