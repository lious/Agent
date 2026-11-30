# s4 I-059 DEV ColorEffectsPack and HDR ExportProfile v1 (Increment 3.84)

Status: official PLAN plus a DEV/interface implementation slice.
Base `1718d3bb1c066965d447e85f80745c42ed53caa4` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes the I-059 product loop that s4 / s4b / s7a
and the I-059 work item already name: `ColorEffectsPack` and an
`HDR ExportProfile`. It composes the Increment 2.69
`ColorPipelineAdmission` and does not rewrite that frozen V-006 suite.
This is not a real HDR/LUT runtime, not a measured ≤0.002 numeric
run, and not V-006=advanced-color qualification. The native entry
`native/studio_media/color/color_pipeline.cpp` stays unopened.

## E1 — scope and non-claims

t170u authorizes completing planned leftovers, including protocol
bindings the official plans already describe. This increment does not
invent an unrelated product surface or a full grading-panel UI. It
does not invent an HDR or LUT runtime, claim appearance qualification
on an SDR numeric-only display, publish untested HDR, silently
tonemap or clip to 8-bit, mutate ProjectDocument, or mark I-059 or
V-006 complete. Gate `V-006=advanced-color` remains unmet. I-059
stays planned. Counts stay 0/62/12/13. user_version stays 9.
Increments 3.74–3.83 are not requalified. I-035, I-055, and I-061
stay planned. V-020 and V-026 stay unmet.

A missing color capability must keep original parameters read-only
(`FIELD_LOCKED`) and must not block manual editing of other layers
(ADR 0237). A missing local capability must not be auto-promoted to
a paid cloud job (s8u). This slice does not call or satisfy
`ColorPipelineAdmission.startI059`; the V-006 `i059Started` flag
stays false.

## E2 — DEV product loop

Official tests live at `packages/studio_color_effects/test/color/hdr_export/`.
Synthetic fixtures only.

- `ColorEffectsPack` declares a color policy version and an optional
  LUT hash. Declaring a hash does not load a LUT runtime. Applying
  the hash as a runtime is `UNSUPPORTED_EDIT_TECHNIQUE`. The pack
  does not invent a full grading panel.
- `HdrExportProfile.preview` reuses `ColorPipelineAdmission.preview`.
  PQ / BT.2020 / limited metadata and range are preserved. The
  original hash is unchanged. Without an HDR display, verification
  is numeric only and appearance stays unqualified.
- SDR export requires an explicit tonemap confirmation
  (`TONEMAP_CONFIRMATION_REQUIRED`). Preview and export receipts
  keep the same metadata; this is not a measured error claim.
- HDR export, appearance qualification, untested HDR publish, and
  numeric auto-accept without the gate stay refused
  (`V006_GATE_UNMET`, `APPEARANCE_UNQUALIFIED`,
  `HDR_PUBLISH_UNTESTED`). Dropping metadata or range, or silently
  clipping to 8-bit, stays refused.

## E3 — deferred

V-006 numeric ≤0.002 and appearance qualification, a real HDR/LUT
runtime, native `color_pipeline.cpp`, art-page widget APIs, and
FilmCraft operator mappings remain out of this slice.
