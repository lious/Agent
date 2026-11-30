# Increment 3.84 reviews

## Review 1 — plan binding
s4 / s4b / s7a and the I-059 work item already name ColorEffectsPack
and an HDR ExportProfile. Official tests live at
packages/studio_color_effects/test/color/hdr_export/. Increment 2.69
ColorPipelineAdmission is composed, not rewritten. Native
color_pipeline.cpp stays unopened.

## Review 2 — acceptance gates
PQ / BT.2020 / limited metadata and range are preserved. Without an
HDR display, verification is numeric only and appearance stays
unqualified. SDR export requires an explicit tonemap confirmation.
Missing capability keeps original parameters read-only. Declaring a
LUT hash does not load a runtime. HDR export, appearance
qualification, untested publish, and numeric auto-accept without
V-006 stay refused.

## Review 3 — non-claims
I-059 stays planned because gate V-006=advanced-color is unmet.
Counts stay 0/62/12/13. No HDR/LUT runtime, no measured ≤0.002
claim, no ProjectDocument write. I-035, I-055, and I-061 stay
planned. V-020 and V-026 stay unmet. user_version stays 9.
Increments 3.74–3.83 are not requalified. I-037 remainingAcceptance
stays empty and the FTS remainingScope sentence is unchanged.
