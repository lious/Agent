# ADR 0282 — I-059 DEV ColorEffectsPack and HDR ExportProfile

Status: accepted Increment 3.84 plan plus DEV/interface implementation.
Base `1718d3bb1c066965d447e85f80745c42ed53caa4` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s4 I-059 DEV ColorEffectsPack and HDR ExportProfile v1](../studio/spec/s4-i059-color-effects-export-v1.md).

This increment officializes the already-named I-059 ColorEffectsPack
and HDR ExportProfile on `packages/studio_color_effects/lib/color_effects.dart`.
It reuses the Increment 2.69 color-pipeline admission rules, uses
fixtures only, and does not invent an HDR or LUT runtime, claim
V-006 qualification, open the native color pipeline, or mark I-059
complete. Gate `V-006=advanced-color` remains unmet, so I-059 stays
planned. Original parameters stay read-only when the capability is
missing, and tonemap to SDR requires user confirmation.
