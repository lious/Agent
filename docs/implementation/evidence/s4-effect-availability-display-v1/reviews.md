# Increment 3.90 reviews

## Review 1 — plan binding
The Studio 美术设计功能规划 asked the fx domain to present already
admitted EffectRegistry and transition techniques and to keep luma,
unregistered plugins, unregulated filters, I-059, I-060, and 4B
operators closed. s4 and s8f already write the official graph order,
colorBasic parameter order, dissolve as a linear-light Transition,
and the rule that parameterized luma stays enabled=false until
registered and golden-passed. s13b states that complex operators
are not currently enabled and that not all transitions may be
called implemented. ADR 0108 already admitted registered
transform2d@1.0.0 hold/linear keyframes; this increment displays
that fact and does not re-qualify it. This increment officializes
the missing display interface and does not open a lumaWipe runtime.

## Review 2 — acceptance gates
Admitted techniques are presented as available: static opacity,
opacity hold/linear keyframes, static transform2d@1.0.0 seven
parameters, registered transform2d hold/linear keyframes, adjacent
clip cross-dissolve, static crop, and colorBasic in
exposure→contrast→saturation order. The visual graph order is
crop → transform2d → colorBasic → opacity. Luma, maskWipe,
unregistered plugins, unregistered or easing animated transform,
crop/colorBasic animation, audioEqualPower as a visual transition,
and freeze as a silent handle fallback are refused. Missing
handles are not presented as available. A claim that all
transitions are implemented is refused. documentWrites stays 0.
user_version stays 9.

## Review 3 — non-claims
I-008 stays partial and is not marked complete. I-026, I-025, and
I-038 stay partial. Counts stay 0/62/12/13. No lumaWipe runtime,
no I-059 HDR/LUT runtime, no I-060 limiter, no 4B operators, no
full unregulated filter suite, no pixel widget tree, no
semantic-tree widget API, and no FoundationApp four-zone rewrite.
I-035, I-055, I-059, I-060, and I-061 stay planned. V-006, V-014,
V-020, and V-026 stay unmet. Increments 3.74–3.89 are not
requalified. I-037 remainingAcceptance stays empty and the FTS
remainingScope sentence is unchanged. I-008 remainingAcceptance
is unchanged. TemplateSlot, VoiceProfile, play vocabulary, and
Look/three-view preview are not reopened.
