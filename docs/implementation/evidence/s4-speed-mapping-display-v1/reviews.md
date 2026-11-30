# Increment 3.91 reviews

## Review 1 — plan binding
s4 already writes that the first-opened UI constant-speed control
is linear rate 0.25..4x, that piecewise-linear TimeMap is
expressible in first-version data but curve-point editing stays
phase-2, and that unimplemented reverse, freeze, and smooth curves
must not be converted into ordinary positive-speed retiming.
ADR 0123 already officialized P1 RetimeMap sampling and refused
optical-flow, reverse, freeze, and smooth curves as phase-2.
I-007 remainingScope still lists P2 implementation, in-child
persist edits, and V-003 as unopened. This increment officializes
the missing display interface and does not open an I-007 remapping
or nest runtime.

## Review 2 — acceptance gates
Linear rates 0.25, 1, and 4 are presented as the first-opened UI
constant-speed window; a rate outside that window is not.
Piecewise-linear TimeMap is shown as expressible in official P1
data; curve-point editing is refused. Reverse, freeze, and smooth
curves are not presented as ordinary positive-speed retiming;
optical-flow stays RETIME_INTERP_UNSUPPORTED. Remapping and nest
runtimes are not opened. V-003 stays unmet. documentWrites stays
0. user_version stays 9.

## Review 3 — non-claims
I-007 stays partial and is not marked complete. I-007
remainingAcceptance stays empty. I-008 remainingAcceptance is
unchanged. I-025, I-026, and I-038 stay partial. Counts stay
0/62/12/13. No I-007 remapping or nest runtime, no P2
implementation, no lumaWipe / I-059 / I-060 / 4B runtime, no pixel
widget tree, no semantic-tree widget API, and no FoundationApp
four-zone rewrite. I-035, I-055, I-059, I-060, and I-061 stay
planned. V-006, V-014, V-020, and V-026 stay unmet. Increments
3.74–3.90 are not requalified. I-037 remainingAcceptance stays
empty and the FTS remainingScope sentence is unchanged. I-010
caption safe-area is not this slice. EffectRegistry availability
display is not reopened.
