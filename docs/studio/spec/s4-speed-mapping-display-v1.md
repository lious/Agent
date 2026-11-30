# s4 P1/P2 speed-mapping / reverse / freeze availability display DEV API v1 (Increment 3.91)

Status: official PLAN plus a DEV/interface implementation slice.
Base 30fe6c3fa8b19de7f817928addd892c9bcd26dd8 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the already
written s4 P1/P2 speed-mapping, reverse, and freeze availability
constraints, then lands display-only DEV bindings. Sources: s4
(速度映射P1：线性 r 时 s(t)=s0+r(t-T0)，D=S/r；piecewise 线性
TimeMap 首版数据可表达，但 UI 先开放常速 0.25..4x，二期开放曲线点
编辑；平滑/反向/冻结 P2：平滑曲线使用单调 Hermite，反向单独
direction=-1，freeze 是 hold 段与静音策略；未有实现时禁止转换成
正速冒充；高阶能力缺失时项目只读或烘焙), ADR 0123 (`RetimeMap`
already officializes P1 linear rate and piecewise-linear TimeMap
sampling; optical-flow is `RETIME_INTERP_UNSUPPORTED`; reverse,
freeze, and smooth curves stay phase-2 as
`RETIME_DIRECTION_UNSUPPORTED` or the P1 monotone/endpoint codes,
and are not masqueraded as a positive rate), and I-007 remainingScope
(子时间线内的持久化编辑、P2 反向/冻结/平滑曲线实现，以及 V-003
真实播放资格仍未打开).

It is not an I-007 remapping or nest runtime, not a P2
implementation, not V-003 playback qualification, not a lumaWipe /
I-059 / I-060 / 4B runtime, not a pixel Flutter widget tree, and not
a FoundationApp four-zone rewrite. I-010 caption safe-area was
already officialized in Increment 2.94 and is not this slice. I-007
and I-008 are not marked complete.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize opening I-007
remapping or nest runtimes, implementing P2 reverse / freeze /
smooth curves, downloading production weights, or claiming
real-device, paid-API, or store-release acceptance.

`SpeedMappingDisplay.present()`:

- presents the first-opened UI constant-speed window as linear
  rate 0.25..4x inclusive. A declared linear rate inside that
  window is shown as UI-available. A positive rate outside that
  window may already be expressible as P1 data (`RetimeMap.linear`
  accepts any rate > 0) but is not presented as the first-opened
  UI constant-speed control
- presents piecewise-linear TimeMap as expressible in already-
  official P1 data, and curve-point editing as not opened
- presents P2 reverse (`direction=-1`), freeze (hold segment and
  silence policy), and smooth monotonic Hermite curves as not
  implemented, and refuses to present any of them as ordinary
  positive-speed retiming
- presents optical-flow and other non-linear interpolation as not
  available (`RETIME_INTERP_UNSUPPORTED`)
- does not start a remapping runtime, a nest runtime, in-child
  persist edits, or V-003 playback qualification, and does not
  write ProjectDocument. `user_version` stays 9
- does not invent a semantic-tree widget API or rewrite
  FoundationApp into finished four-zone chrome
- I-035, I-055, I-059, I-061, FilmCraft mapping, Look/three-view
  preview, play visual vocabulary, VoiceProfile display,
  TemplateSlot presentation, and EffectRegistry availability
  display are not reopened. I-049 / I-050 runtimes stay closed.
  I-010 caption safe-area is not this slice

## P2 — errors

- `SPEED_UI_RATE_WINDOW` — a rate outside 0.25..4x is presented as
  the first-opened UI constant-speed control
- `SPEED_P2_NOT_POSITIVE_RATE` — reverse, freeze, or a smooth
  curve is presented as ordinary positive-speed retiming
- `SPEED_CURVE_EDITING_NOT_OPENED` — piecewise curve-point editing
  is presented as available
- `SPEED_REMAPPING_RUNTIME_CLOSED` — this display slice is asked
  to start I-007 remapping
- `SPEED_NEST_RUNTIME_CLOSED` — this display slice is asked to
  start a nest runtime or in-child persist edit
- `RETIME_DIRECTION_UNSUPPORTED` — already admitted: reverse
  (`direction != 1`) stays phase-2
- `RETIME_INTERP_UNSUPPORTED` — already admitted: optical-flow
  and other non-linear interpolation
- `RETIME_NON_MONOTONE` / `RETIME_ENDPOINT_MISMATCH` — already
  admitted: a map that would violate the P1 contract

## P3 — tests

1. Linear rates 0.25, 1, and 4 are presented as UI-available
   constant speeds; a rate outside that window is not.
2. Piecewise-linear TimeMap is shown as expressible in data;
   curve-point editing is refused.
3. Reverse, freeze, and smooth curves are not presented as
   ordinary positive-speed retiming; optical-flow is refused.
4. Remapping and nest runtimes are not opened; V-003 stays unmet;
   no ProjectDocument write.
5. No widget tree or FoundationApp rewrite; I-004 stays unopened;
   `user_version` stays 9. Frozen I-007 retime/nest suites are
   re-run and not rewritten.

## P4 — landing

I-007 remains partial and is not marked complete. I-007
remainingAcceptance stays empty. I-008 remainingAcceptance is
unchanged. I-025, I-026, and I-038 remain partial. The I-037
remainingScope sentence 「签名包导入与 FTS 召回仍未打开」 is kept.
Counts stay 0/62/12/13.
