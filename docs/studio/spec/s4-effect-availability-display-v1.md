# s4 EffectRegistry / transition availability display DEV API v1 (Increment 3.90)

Status: official PLAN plus a DEV/interface implementation slice.
Base a8f70a9d6bd8639ab2222d1642c8fd3eb0ddf93d was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the already
written EffectRegistry / transition availability constraints, then
lands display-only DEV bindings. Sources: Studio 美术设计功能规划
(fx domain: already admitted static opacity, opacity hold/linear
keyframes, static transform2d@1.0.0 seven parameters, adjacent-clip
cross-dissolve, static crop, and colorBasic exposure→contrast→
saturation; luma, unregistered plugins, unregistered animated
transform, audioEqualPower, freeze, and new effect types stay
unopened; 「不发明全套未规约滤镜；不开 I-059 HDR/高级调色、I-060
limiter、I-026 图像算子；不把 4B 当成已实现；不用 colorBasic 偷执行
未注册算子」; 「复杂 operator 当前未启用；不能称全部转场已实现」),
s4 EffectRegistry@1 (crop → transform → colorBasic → opacity order;
colorBasic parameter order; Ken Burns is transform keyframes, not
video generation), s8f (dissolve uses the existing linear-light
Transition; parameterized luma/mask stays enabled=false and returns
UNSUPPORTED_EDIT_TECHNIQUE until registered and golden-passed; an
unsupported backend must not silently fall back to dissolve), s13b,
ADR 0108 (registered transform2d@1.0.0 hold/linear keyframes already
admitted; unregistered parameters and easing stay
TRANSFORM_ANIMATION_NOT_IMPLEMENTED), and ADR 0110 (a later slice
may consume incomingLuma only when the CPU golden path is enabled;
this increment does not open or requalify that runtime).

It is not a lumaWipe runtime, not an I-059 HDR/LUT runtime, not an
I-060 limiter, not a 4B / ImageDocument operator, not a pixel
Flutter widget tree, and not a FoundationApp four-zone rewrite. It
does not invent a full unregulated filter suite and does not mark
I-008 or I-026 complete.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize downloading
production weights, opening a real inference, HDR/LUT, glTF, or
lumaWipe runtime, inventing ImageDocument operators, or claiming
real-device, paid-API, or store-release acceptance.

`EffectAvailabilityDisplay.present()`:

- presents already-admitted techniques as available: static
  opacity; opacity hold/linear keyframes; static transform2d@1.0.0
  with the official seven parameters; registered transform2d@1.0.0
  hold/linear keyframes (Ken Burns, already admitted by ADR 0108,
  not re-qualified here); adjacent video-clip cross-dissolve
  (`Transition.kind=dissolve`); static crop; and colorBasic in
  fixed order exposure→contrast→saturation
- presents the official visual graph order crop → transform2d →
  colorBasic → opacity
- presents luma (`studio.fx/lumaWipe` and `studio.fx/maskWipe`),
  unregistered plugins, unregistered or easing animated transform,
  crop/colorBasic animation, audioEqualPower as a visual
  transition, freeze as a silent handle fallback, I-059 advanced
  color, I-060 limiter, s4b image operators, and a full
  unregulated filter suite as not available
- does not start a lumaWipe runtime, does not set luma
  `enabled=true`, and does not fall back to dissolve. Missing
  dissolve or luma handles are not presented as available, and
  freeze is not a silent fallback. This slice does not re-qualify
  leftover I-008 acceptance items
- refuses a claim that all transitions are implemented
- does not write ProjectDocument. `user_version` stays 9
- does not invent a semantic-tree widget API or rewrite
  FoundationApp into finished four-zone chrome
- I-035, I-055, I-059, I-061, FilmCraft mapping, Look/three-view
  preview, play visual vocabulary, VoiceProfile display, and
  TemplateSlot safeRect / license / pin-upgrade presentation are
  not reopened. I-049 / I-050 runtimes stay closed. I-026 is not
  marked complete

## P2 — errors

- `FX_TECHNIQUE_NOT_ADMITTED` — a refused technique is presented
  as available
- `FX_LUMA_WIPE_RUNTIME_CLOSED` — this display slice is asked to
  start, enable, or requalify a lumaWipe runtime
- `FX_FULL_FILTER_SUITE_NOT_SPECIFIED` — a full unregulated filter
  suite is invented or presented as specified
- `UNSUPPORTED_EDIT_TECHNIQUE` — already admitted: unregistered
  plugins, luma when golden/capability is not enabled, easing, and
  other unregistered techniques
- `TRANSFORM_ANIMATION_NOT_IMPLEMENTED` — already admitted:
  unregistered transform parameters or adapters that lack the
  registered keyframe path
- `RASTER_ANIMATION_NOT_IMPLEMENTED` — already admitted:
  crop or colorBasic animation
- `TRANSITION_HANDLE_MISSING` / `HANDLE_UNAVAILABLE` — already
  admitted: missing handles are refused; this slice only displays
  that fact and does not re-qualify leftover I-008 acceptance

## P3 — tests

1. Admitted techniques are presented as available, including the
   official seven transform2d parameters, colorBasic order, and
   graph order crop → transform2d → colorBasic → opacity.
   Registered transform2d hold/linear keyframes are shown as
   already admitted and are not re-qualified.
2. Luma, maskWipe, unregistered plugins, unregistered or easing
   animated transform, crop/colorBasic animation, audioEqualPower
   as a visual transition, and freeze as a handle fallback are
   refused. This slice does not open a lumaWipe runtime.
3. A full unregulated filter suite is refused; colorBasic cannot
   sneak an unregistered operator; I-059, I-060, and 4B stay
   closed.
4. Missing transition handles are not presented as available;
   freeze is not a silent fallback; a claim that all transitions
   are implemented is refused.
5. No widget tree or FoundationApp rewrite; I-004 stays unopened;
   `user_version` stays 9. Frozen I-008 suites are re-run and not
   rewritten.

## P4 — landing

I-008 remains partial and is not marked complete. I-026, I-025,
and I-038 remain partial. I-059 and I-060 stay planned and closed.
The I-037 remainingScope sentence 「签名包导入与 FTS 召回仍未打开」
is kept. Counts stay 0/62/12/13.
