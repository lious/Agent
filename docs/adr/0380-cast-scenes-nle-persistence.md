# ADR 0380 — Cast/scenes NLE session and persistent drafts

Accepted: Increment 4.97. Specification:
[s10-cast-scenes-nle-persistence-v1](../studio/spec/s10-cast-scenes-nle-persistence-v1.md).

Keep the product DesktopWorkbenchShell independent of the art team's separate
StudioWorkbenchShell. Add pose state and reversible timeline mutations to its
DesktopWorkbenchSession; snapshot all persistent fields for strict undo/redo.
Persist versioned project snapshots through a pure Dart storage boundary, with
file IO isolated in the desktop app and browser key-value callbacks in Web.
A damaged stored document must be preserved rather than silently overwritten.

No new renderer, 3D reconstruction, model runtime, cloud storage, or completion
claim follows this increment. I-055/I-061/V-026 remain unclaimed. Existing
manifest.increment/adr and original 191 resource hashes stay unchanged.
