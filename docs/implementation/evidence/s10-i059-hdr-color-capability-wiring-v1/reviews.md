# Increment 4.85 reviews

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

## 1. Contract / domain

A dedicated `packages/studio_color_hdr` package was added so that
frozen ColorEffectsPack / HdrExportProfile (Increment 3.84) and
ColorPipelineAdmission (Increment 2.69) sources were not rewritten.
`ColorVolume` covers Rec.709 / sRGB, Display-P3, Rec.2020 PQ, and
Rec.2020 HLG with 8/10/12-bit depth and MaxCLL / MaxFALL.
`DisplayColorCapability` defaults to unverified SDR and labels the
host “SDR-only (unverified)”. Official I-059 stays `planned`.
`i059Claimed`, `v006Claimed`, and `appearanceQualified` stay false.

## 2. Edge-cases / tone-map / gamut

Preview and export of HDR onto an SDR target without an explicit
operator and target-peak confirmation raise
`HDR_TONEMAP_CONFIRMATION_REQUIRED`. Silent 8-bit truncation,
metadata drops, source mutation, HDR publish, and appearance claims
are refused. ST 2084 PQ anchors match 100 nits ≈ 0.508078421517399
and 1000 nits ≈ 0.751827096247041 (≤1e-12). HLG maps 1/12 to 0.5
and inverts mid-range values to 1e-9. Rec.2020 white stays D65 in
Rec.709; Rec.2020 red is reported out of gamut before clipping.
Reinhard, Hable, and BT.2390 are luminance-monotonic, emit no
NaN/Inf, are bit-identical across runs, and map the source peak to
the confirmed target peak. This is numerical only.

## 3. Redlines / static-analysis

`dart analyze packages/studio_color_hdr` reported 0 issues.
`flutter analyze packages/studio_color_hdr packages/studio_editor_ui apps/studio_web apps/studio_demo`
reported 0 issues. `dart test packages/studio_color_hdr` passed
9/9. `flutter test` of `hdr_color_capability_panel_test.dart`
passed 4/4. Frozen I-059 ColorEffectsPack tests passed 4/4.
Related locale and loudness panel tests stayed green. The new
Python guardrail covers counts, remainingAcceptance, LICENSE.core,
user_version=9, frozen I-059 / I-055 / I-053 / I-054 / I-058 / ASR
/ gateway sources, and prior guardrails vs base
`18d0d167e8836d3fe0025b033b5a9792a1fc9ece`. Official 87-task
counts stay 0/62/12/13. Official XD counts stay 0/8/1/1. I-059
stays planned. Typography, schema v10, and I-004 attach were not
started. Weight files and build outputs were not committed.
