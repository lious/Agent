# S10 I-059 HDR color capability and tone-map wiring (Increment 4.85)

This supplement binds a web-safe color-volume contract, an honest
display-capability probe, a no-silent-tonemap guard, and a numerical
ST 2084 / HLG / BT.2390 evaluator to the editor UI. Official I-059
stays `planned`. Official V-006 stays unmet. SQLite `user_version`
stays 9. Frozen Increment 3.84 ColorEffectsPack / HdrExportProfile
and Increment 2.69 ColorPipelineAdmission sources and tests are not
rewritten.

## Color volume and display

`ColorVolume` covers Rec.709 / sRGB, Display-P3, Rec.2020 PQ
(ST 2084), and Rec.2020 HLG (ARIB STD-B67), with 8/10/12-bit depth
and MaxCLL / MaxFALL. Source parameters are immutable.

`DisplayColorCapability` defaults to unverified SDR
(`hdrDisplayVerifiedOnHost: false`). The host label is
“SDR-only (unverified)” until a real HDR display is measured.
`i059Claimed`, `v006Claimed`, and `appearanceQualified` stay false.

## No-silent-tonemap guard

Previewing or exporting HDR content onto an SDR (or unverified)
target requires an explicit confirmation of the tone-map operator
(`reinhard`, `hable`, `bt2390Eetf`) and the target SDR peak nits
(`HDR_TONEMAP_CONFIRMATION_REQUIRED`). Silent 8-bit truncation is
`SILENT_8BIT_TRUNCATION_FORBIDDEN`. Dropping source metadata is
`HDR_METADATA_DROP_FORBIDDEN`. HDR publish is `V006_GATE_UNMET` /
`HDR_PUBLISH_UNTESTED`. Appearance claims are
`HDR_APPEARANCE_UNQUALIFIED`.

## Numerical evaluator

ST 2084 PQ EOTF / inverse EOTF, HLG OETF/EOTF, BT.2390 EETF
roll-off, Reinhard, and Hable operate in linear nits. Rec.2020-to-
Rec.709 conversion reports out-of-gamut channels before clipping.
Invariants: no NaN / Inf, monotonic luminance, bit-identical
repeated runs, source peak maps to the confirmed target peak.
This is numerical only and is not an appearance qualification.

## UI

`HdrColorCapabilityPanel` shows the source color space, the honest
host capability, operator and target-peak selectors, an explicit
confirmation switch, preview / export actions, and a numerical EETF
readout after confirmation, with the honesty badge
“code-layer numerical HDR / I-059 remains planned”. It is wired into
FoundationApp and WebStudioApp.
