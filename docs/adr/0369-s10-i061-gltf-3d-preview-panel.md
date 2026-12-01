# ADR 0369 — glTF scene validation, software wireframe preview, and editor wiring

## Status

Accepted for Increment 4.86 (t213u). Owner grant t170u / t189u / t190u /
t199u / t204u / t205u / t208u and the explicit t213u request to finish
every planning-document item whose code layer can be written now
authorize this increment. Official I-061 stays `planned`. This increment
does not rewrite the frozen Increment 3.83 Preview3DPort sources or
tests, does not rewrite Increment 2.63 UntrustedGltfAdmission, does
not claim V-026=gltf-preview, does not invent a GPU PBR renderer,
does not fetch external URIs, does not open NeRF or 3DGS, and does
not start typography, XD v1.8, schema v10, or I-004 attach.

## Context

I-061 (restricted glTF preview, transforms, and layer references)
remains planned: the V-026=gltf-preview consistency fixtures have
not been opened. Increment 3.83 already officialized a DEV-PURE
Preview3DPort that reuses UntrustedGltfAdmission (external URLs
forbidden with zero network requests, unsupported extensions refused
rather than dropped, frozen archives never pull an external link).
Those sources and their tests stay frozen. The editor still needed
a web-safe glTF 2.0 JSON inspector that distinguishes required vs
optional extensions, a triangle/node budget, a deterministic orbit
camera and 3D→2D wireframe projection, and a CustomPaint panel that
cannot silently drop extensions or fetch the network.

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

## Decision

1. Add a new web-safe package `packages/studio_preview_3d` (zero
   `dart:io`, Flutter-free core so `dart test` works) rather than
   rewriting `studio_graphics_3d` or `studio_gltf_probe`.
2. `GltfSceneValidator` parses glTF 2.0 JSON and refuses unsupported
   `extensionsRequired` with `GLTF_REQUIRED_EXTENSION_UNSUPPORTED`
   (never silently dropped). Unsupported optional `extensionsUsed`
   are admitted with an explicit warning. `http://`, `https://`,
   `file://`, and `..` path-traversal URIs are
   `GLTF_EXTERNAL_URI_FORBIDDEN`. Only `data:` URIs and registered
   local-bundle names are allowed. `networkRequestCount` stays 0.
   Pathological node / vertex / triangle counts are
   `GLTF_BUDGET_EXCEEDED`.
3. `Preview3DAdapter` plus `SoftwareWireframeRenderer` provide a
   deterministic yaw/pitch/zoom orbit camera, bounding-box
   auto-framing, and 3D→2D perspective projection. Coordinates are
   finite and bit-identical across runs. Camera presets are undoable.
   Honesty flags `i061Claimed`, `gpuPbrRendererQualified`,
   `externalFetchPerformed`, and `v026Claimed` stay false. NeRF and
   3DGS stay closed.
4. Wire `EditorPreview3DController` and `Preview3DPanel` (badge:
   “code-layer 3D preview / I-061 remains planned”) into
   FoundationApp and WebStudioApp. The viewport is a Flutter
   `CustomPaint` software wireframe of the built-in unit-cube
   fixture, and the panel can demonstrate required-extension and
   external-URI refusals.

## Consequences

- Restricted glTF inspection, camera orbit, and a software
  wireframe can be exercised in Linux and Web builds without a GPU
  renderer or network access.
- No I-061 or V-026 pass is claimed. Frozen Preview3DPort /
  UntrustedGltfAdmission behavior is unchanged.
