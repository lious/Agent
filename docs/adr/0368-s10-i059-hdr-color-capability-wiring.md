# ADR 0368 — HDR color capability, numerical tone-map, and confirmation wiring

## Status

Accepted for Increment 4.85 (t213u). Owner grant t170u / t189u / t190u /
t199u / t204u / t205u / t208u and the explicit t213u request to finish
every planning-document item whose code layer can be written now
authorize this increment. Official I-059 stays `planned`. This increment
does not rewrite the frozen Increment 3.84 ColorEffectsPack /
HdrExportProfile sources or tests, does not rewrite Increment 2.69
ColorPipelineAdmission, does not claim V-006=advanced-color, does not
claim appearance qualification without a verified HDR display, and does
not start typography, XD v1.8, schema v10, or I-004 attach.

## Context

I-059 (HDR / color capability and tone-map confirmation) remains
planned: the V-006=advanced-color numeric (≤0.002) and appearance
gates have not been measured, and this host has no verified HDR
display. Increment 3.84 already officialized a DEV-PURE
ColorEffectsPack / HdrExportProfile that requires tonemap confirmation
for SDR export, keeps original parameters read-only when the
capability is missing, and refuses silent 8-bit clipping or metadata
loss. Those sources and their tests stay frozen. The editor still
needed a web-safe numerical ST 2084 / HLG / BT.2390 evaluator, a
display-capability contract that honestly reports unverified SDR, and
a widget-wired confirmation panel that cannot silently tone-map HDR
content onto an SDR target.

Official I-059 remainingAcceptance stays exactly:
通过V-006数值/观感各自资格；无HDR硬件不标观感实测；缺功能保原参数只读；变更tonemap要用户确认。 Increment 3.84 已在 packages/studio_color_effects 的 ColorEffectsPack / HdrExportProfile 层官方化上述协议（无 HDR 显示器只做数值验证且不声称观感合格、缺功能保原参数只读、变更 tonemap 要用户确认、不得静默截成 8bit 或丢掉 metadata/range），但门禁 V-006=advanced-color 仍未满足，真实运行时与数值/观感实测仍未打开，不据此把 I-059 标 complete。

Official V-006 remainingAcceptance stays exactly:
线性参考CPU/GPU归一误差目标≤0.002、metadata/范围100%保留、无HDR显示器只验证数值且不声称观感合格，已由 Increment 2.69 官方化。旋转只应用一次，已由 Increment 2.89 官方化。 图像 ICC 先变换，已由 Increment 2.91 在 packages/studio_icc_first_probe 的 IccFirstAdmission 层官方化（ICC_TRANSFORM_SKIPPED、ICC_MUST_BE_FIRST；无 profile 的图像不强制 ICC）。 V-006=advanced-color 数值误差与观感资格仍未实测，不发明 ICC/HDR/LUT 运行时，不重验 Increment 2.69 / 2.89，不启动 I-059，不据此把 V-006 标 complete。

Official I-055 remainingAcceptance stays exactly:
中英/RTL测试无截断关键动作；无拖拽也能split/trim/save/export；200%字号与键盘焦点顺序可用。 Increment 3.82 已在 packages/studio_editor_ui 的 LocaleBundle / AccessibilityActionMap / AccessibilityAuditor 层官方化上述协议（中英与 RTL 夹具关键动作不截断、split/trim/save/export 不必拖拽、200% 字号确认/取消仍可点、键盘焦点顺序可用），但真机读屏与用户可用性仍须人工测试，不宣传未验收语言质量，不据此把 I-055 标 complete。 Increment 4.30 已在 SemanticTree 层补齐 12D 片段/图层替代操作组件接口（不必双指拖即可 select/jump/in-out/nudge/lock 与图层上下移/数值变换/修边），但真机读屏、用户可用性与市场化语言质量仍未验收，不宣称 OS 辅助设备通过，不据此把 I-055 标 complete。

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

Official V-024 remainingAcceptance stays exactly:
目标true-peak≤设定ceiling+0.1dB；延迟补偿后相位/长度误差≤1sample；无NaN；同fixture输出误差在冻结容差内。

Official I-060 remainingAcceptance stays exactly:
truepeak/长度达到V-024；同图预览/导出算法一致；preset改变可undo；手调音量不被分析改写。

## Decision

1. Add a new web-safe package `packages/studio_color_hdr` (zero
   `dart:io`, Flutter-free core so `dart test` works) rather than
   rewriting `studio_color_effects` or `studio_color_probe`.
2. `ColorVolume` records Rec.709 / sRGB, Display-P3, Rec.2020 PQ
   (ST 2084), and Rec.2020 HLG (ARIB STD-B67), with 8/10/12-bit depth
   and MaxCLL / MaxFALL mastering luminance. Source parameters are
   immutable (`HDR_PARAMS_READONLY`).
3. `DisplayColorCapability` defaults to unverified SDR
   (`hdrDisplayVerifiedOnHost: false`, `numericOnly: true`).
   `i059Claimed`, `v006Claimed`, and `appearanceQualified` stay false.
4. `HdrColorPipeline` never silently tone-maps or clips HDR content
   onto an SDR target. Preview and export require an explicit
   confirmation of the operator (`reinhard`, `hable`,
   `bt2390Eetf`) and the target SDR peak nits
   (`HDR_TONEMAP_CONFIRMATION_REQUIRED`). Silent 8-bit truncation and
   metadata drops are refused. HDR publish stays
   `V006_GATE_UNMET` / `HDR_PUBLISH_UNTESTED`. Appearance claims stay
   `HDR_APPEARANCE_UNQUALIFIED`.
5. `ToneMapEvaluator` implements deterministic ST 2084 PQ EOTF /
   inverse EOTF, HLG OETF/EOTF, BT.2390 EETF, Reinhard, and Hable,
   plus a Rec.2020-to-Rec.709 matrix with out-of-gamut diagnostics.
   Results are finite, luminance-monotonic, and bit-identical across
   runs. This is numerical only; it is not an appearance
   qualification.
6. Wire `EditorHdrColorController` and `HdrColorCapabilityPanel`
   (badge: “code-layer numerical HDR / I-059 remains planned”) into
   FoundationApp and WebStudioApp.

## Consequences

- Tone-map confirmation, numerical EETF readouts, and gamut
  diagnostics can be exercised in Linux and Web builds without an
  HDR display.
- No I-059 or V-006 pass is claimed. Frozen ColorEffectsPack /
  ColorPipelineAdmission behavior is unchanged.
