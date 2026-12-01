# Increment 4.86 reviews

Official I-061 remainingAcceptance stays exactly:
V-026安全/预览fixture通过；未支持扩展不静默丢；归档不拉外链；未纳入版本则任务保持planned而非写ADR充实现。 Increment 3.83 已在 packages/studio_graphics_3d 的 Preview3DPort 层官方化受限预览/变换/图层引用与冻结归档协议（外链自动请求=0、未支持扩展不静默丢弃、归档不拉外链、NeRF/3DGS 关闭），但门禁 V-026=gltf-preview 仍未满足，真实运行时与预览一致性夹具仍未打开，不据此把 I-061 标 complete。

Official V-026 remainingAcceptance stays exactly:
外部URL自动请求=0、100个损坏输入不越界/崩溃、未支持扩展显式拒绝，已由 Increment 2.63 在 packages/studio_gltf_probe 的 UntrustedGltfAdmission 层官方化（EXTERNAL_URL_FORBIDDEN 且 networkRequestCount=0、EXTENSION_UNSUPPORTED 不静默丢弃、未知节点保留在报告中但不执行、100 个损坏输入 DAMAGED_INPUT）。3 份 fixture 预览/归档重开一致仍未打开，不发明 glTF runtime，不宣称 V-026=gltf-preview，不启动 I-061，不打开 NeRF/3DGS，不据此把 V-026 标 complete。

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

A dedicated `packages/studio_preview_3d` package was added so that
frozen Preview3DPort (Increment 3.83) and UntrustedGltfAdmission
(Increment 2.63) sources were not rewritten. `GltfSceneValidator`
parses glTF 2.0 JSON, refuses unsupported required extensions, warns
on unsupported optional extensions, admits only `data:` and
registered bundle URIs, and never increments `networkRequestCount`.
Official I-061 stays `planned`. `i061Claimed`, `v026Claimed`,
`gpuPbrRendererQualified`, and `externalFetchPerformed` stay false.

## 2. Edge-cases / projection / budget

`https://`, `file://`, and `../` URIs raise
`GLTF_EXTERNAL_URI_FORBIDDEN` with zero fetches. A 20001-vertex
accessor is `GLTF_BUDGET_EXCEEDED`. The built-in unit cube (8
vertices, 12 triangles) decodes from an embedded `data:` buffer and
projects to 36 finite mesh edges plus a 12-edge bounding box.
Repeated projection is bit-identical. Yaw orbit changes the first
projected x, and undo restores the previous camera. NeRF, 3DGS,
I-061 claims, and V-026 preview-consistency claims are refused.

## 3. Redlines / static-analysis

`dart analyze packages/studio_preview_3d` reported 0 issues.
`flutter analyze packages/studio_preview_3d packages/studio_editor_ui apps/studio_web apps/studio_demo`
reported 0 issues. `dart test packages/studio_preview_3d` passed
9/9. `flutter test` of `preview_3d_panel_test.dart` passed 4/4.
Frozen I-061 Preview3DPort tests passed 5/5. Related HDR panel
tests stayed green. The new Python guardrail covers counts,
remainingAcceptance, LICENSE.core, user_version=9, frozen I-061 /
I-059 / I-055 / I-053 / I-054 / I-058 sources, and prior
guardrails vs base `4de39219fda6726e9aefd188ac9eeff861e3dd64`.
Official 87-task counts stay 0/62/12/13. Official XD counts stay
0/8/1/1. I-061 stays planned. Typography, schema v10, and I-004
attach were not started. Weight files and build outputs were not
committed. No external network fetch was performed.
