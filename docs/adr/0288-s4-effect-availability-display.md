# ADR 0288 — EffectRegistry / transition availability display-only DEV interface

Status: accepted Increment 3.90 plan plus DEV/interface implementation.
Base `a8f70a9d6bd8639ab2222d1642c8fd3eb0ddf93d` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s4 EffectRegistry / transition availability display DEV API v1](../studio/spec/s4-effect-availability-display-v1.md).

The Studio 美术设计功能规划 asked the fx domain to present already
admitted EffectRegistry and transition techniques and to keep luma,
unregistered plugins, unregulated filters, I-059, I-060, and 4B
operators closed. s4 and s8f already write the official graph order,
colorBasic parameter order, dissolve-as-linear-light-Transition,
and the rule that parameterized luma stays `enabled=false` and
returns `UNSUPPORTED_EDIT_TECHNIQUE` until registered and
golden-passed. s13b states that complex operators are not currently
enabled and that not all transitions may be called implemented.
ADR 0108 already admitted registered transform2d@1.0.0 hold/linear
keyframes; this increment displays that fact and does not
re-qualify it. This increment fills the missing display
component-interface contract and does not open a lumaWipe runtime.

## Decision

1. Present already-admitted techniques as available: static
   opacity, opacity hold/linear keyframes, static transform2d@1.0.0,
   registered transform2d hold/linear keyframes, adjacent-clip
   cross-dissolve, static crop, and colorBasic.
2. Present luma, unregistered plugins, unregistered or easing
   animated transform, crop/colorBasic animation, audioEqualPower
   as a visual transition, freeze as a silent handle fallback,
   I-059, I-060, 4B operators, and a full unregulated filter suite
   as not available.
3. Do not start or enable a lumaWipe runtime, and do not fall back
   to dissolve. Missing handles are not presented as available.
   A claim that all transitions are implemented is refused.
4. I-008 remains partial. I-035, I-055, I-059, I-061, FilmCraft
   mapping, Look/three-view preview, play visual vocabulary,
   VoiceProfile display, and TemplateSlot presentation are not
   reopened. `user_version` stays 9.

## Consequences

A later official I-008 or I-059 slice may enable a golden-passed
luma path or advanced color after those surfaces are opened. This
increment does not open them, download production weights, invent
a filter suite, or mark I-008 complete.
