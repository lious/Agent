# ADR 0287 — TemplateSlot safeRect / license / pin-upgrade display-only DEV interface

Status: accepted Increment 3.89 plan plus DEV/interface implementation.
Base `00850f4464845d9bd8f24e4966d47964b6b71772` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s4a TemplateSlot safeRect / license / pin-upgrade display DEV API v1](../studio/spec/s4a-template-slot-display-v1.md).

The Studio 美术设计功能规划 asked the prefab domain to write 4A
constraints for asset kinds, slot binding, the safeRect safety area,
license, and pin upgrade, and to mark the three official families as
design samples rather than a sticker product. s4a already requires
that safeRect lie inside the pack canvas, that selection is not a
redistribution grant, that publishing a new version does not move
old project pins, and that a template upgrade is a three-way
base/local/new comparison confirmed item by item. I-026 templates
and the graphics library already landed; this increment fills the
missing display component-interface contract and does not relabel
those slices as new work.

## Decision

1. Present each TemplateSlot `safeRect` in pack-canvas coordinates.
   An out-of-canvas rect is flagged and is never silently clamped.
2. Present license honestly. Selecting or pinning a graphic is not
   a redistribution grant. A shared-template embed requires a
   redistributable right.
3. Present pin upgrade so that a new head leaves other project pins
   in place. Three-way conflicts require confirmation. This slice
   does not apply the upgrade or invent ImageDocument operators.
4. Unknown template metadata still allows already-materialized
   layers to be shown, but upgrade and rebind are refused.
5. I-026 remains partial. I-035, I-055, I-059, I-061, FilmCraft
   mapping, Look/three-view preview, play visual vocabulary, and
   VoiceProfile display are not reopened. `user_version` stays 9.

## Consequences

A later I-026 or I-004 slice may attach assets, apply a confirmed
upgrade, or open s4b image operators after those surfaces are
officially opened. This increment does not open them, download
production weights, or mark I-026 complete.
