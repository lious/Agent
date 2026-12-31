# 组 B #1（PEC）：原生转场端点支持非恒等调节图层（R2）

- 状态：R2 修订稿，待 4/4 团队（字幕导出、音频、跨端、美术设计）审核同意后方可编码（已全量闭合 R1 跨端 2 项必改与 3 项非阻塞提醒：上轨调节图层 `Push`/`Slide`/`Zoom` 几何转场保持 Fail-Closed 拒绝、单/底轨 0-LSB 边界限定到全画幅不透明覆盖、补充 Web 预览差异与底轨 `opacityQ16` 说明并校准源码行号）
- 基线分支与提交：`origin/feat/studio-foundation-20261125` @ `f6cdd7a4b79a3ecb4ad3b0ebef3351d8fcdaa26d`（`origin/main` 为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`，不合入 `main`）
- 规划文件路径：`docs/plans/2026-12-31-group-b-pec-native-transition-adjustment-layer-r2.md`（修订自 R1 `3e1486e0`）
- 零冲突核对（`docs/plans/HANDOFF.md`）：另一账号并行主攻 M/X/A/C 剪映深色无障碍 polish、快捷键、预览画布变换引导与主工作台 i18n；本切片仅改动 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`、`packages/studio_editor_ui/lib/professional_workbench_panels.dart:683`（仅 `d3-motion-curve-banner` 诚实文案）及对应 PEC 回归测试，与对方认领文件零重叠。
- 4/4 审核门禁：须经字幕导出、音频、跨端、美术设计全部同意后才进入编码。

---

## 1. 现状拒绝点与视觉合成语义

### 1.1 现网拒绝点（精确文件与行号）

当前 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 在 3 处原生转场入口统一调用 `_refuseNativeTransitionIfAdjustmentLayer(point, input.snapshot)`（定义于 `:1038-1053`），只要左腿或右腿 `_hasNonIdentityClipAdjustmentLayer` 为真即抛出 `StudioException('CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED')`：

1. **单轨原生转场**：`s1_native_cpu_frame_source.dart:318`（紧随 `graph.sampleFrame(time)` 之后）。
2. **多轨通用原生转场入口**（作用于所有多轨转场，位于 `upperTransitionAdmitted` 之前）：`s1_native_cpu_frame_source.dart:1582`。
3. **多轨底轨原生转场**（`trackIndex == 0`，`point.secondary != null`）：`s1_native_cpu_frame_source.dart:1646`。

此外，现网单轨（`:338-344`）与底轨（`:1648-1652`）进入 `_composeIsolatedTransitionCoverageLayer` 的条件仅检查 `_transitionHasNonIdentityColorGrade` 与 `_transitionHasNonIdentityMotionMask`，尚未纳入 `_transitionHasNonIdentityAdjustmentLayer`；若快照仅携带 `clipAdjustmentLayersByClipId`（无 `clipColorGradesByClipId` 与 `clipMotionMasksByClipId`），直接移除拒绝会导致回落原生 `previewDocumentAt` 而静默忽略调节图层。

### 1.2 全场景确定性 PEC 视觉合成语义

本切片复用已合入的单轨/底轨/上轨离轨转场合成（`c5d3139d`..`bb37f7a5`）与调节图层两阶段完整调色栈（`4c31a05d`..`28022de3`），单轨与底轨覆盖全部 9 类原生转场（`CrossDissolve`、`Wipe`、`Push`、`Slide`、`DipToColor`、`IrisWipe`、`ClockWipe`、`LumaWipe`、`Zoom`）；**上轨含已启用调节图层时**覆盖全部 6 类原地非几何转场（`CrossDissolve`、`Wipe`、`DipToColor`、`IrisWipe`、`ClockWipe`、`LumaWipe`），而 `Push`、`Slide`、`Zoom` 3 类几何位移/缩放转场继续 Fail-Closed 抛出 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`（避免将下方整栈画面 `belowRgba` 一并推移、错位或缩放出黑边），并确保预览（`S1ProgramCompositor`）与桌面离线导出（`encodeS1ProgramFrameSequence`）共享同一条 `S1NativeCpuFrameSource` 路径：

| 场景 | 轨道位置 | 端点形态 | 视觉与混合语义 | 边界帧一致性 |
| --- | --- | --- | --- | --- |
| **A. 单轨转场** | 唯一视频轨（黑底或非黑底） | 左/右任一或双腿为非恒等调节图层 | 每条腿独立离轨采样 → `_gradeClipRgba`（`_effectiveClipColorGradeSpec` 已自动剔除 `lift` 防重复叠加）→ 黑底合成（若非文档 mask）→ `_applyClipMotionMaskRgba` → 适配 `(cw, ch)` → `_applyClipAdjustmentLayerRgba`（按 `leg.opacityQ16 / 65536.0` 施加 `color.exposure`、强度曲线与蒙版，Alpha 严格不变）→ 9 类转场合成器 → 叠于 `singleBackground` | **全画幅不透明覆盖（无透明外边/非黑底信箱区）**下 `progress == 0` / `1` 与非转场单轨（`:430` / `:496` / `:586`）**0-LSB 一致**；非黑底信箱区与半透明边缘沿用既有转场黑边压实语义（`:804-810` / `:829-835` / `:851-875`），见 §7.1 |
| **B. 多轨底轨转场** | `trackIndex == 0` | 左/右任一或双腿为非恒等调节图层 | 与场景 A 相同，使用 `mode: _IsolatedTransitionMode.baseOpaqueBlackEdges`，结果 `(composed, point.opacityQ16)` 压入 `layers` 交由线性光栈合成 | **全画幅不透明覆盖（无透明外边）**下 `progress == 0` / `1` 与非转场底轨（`:1770-1781`）**0-LSB 一致**；底轨信箱/半透明边缘沿用既有黑边压实语义，且 `:1662` 全程沿用左腿 `point.opacityQ16`（既有行为），见 §7.1 |
| **C. 上轨调节图层覆盖下轨转场** | 下轨有转场、上轨为非转场调节图层 | 下轨普通/调节转场 + 上轨独立调节图层 | 现网已自然支持：下轨转场先合成压入 `layers`，上轨 `:1675-1698` 将 `belowRgba = composeCurrentStack(layers)` 送入 `_applyUpperAdjustmentLayerStackRgba` | 保持既有 **0-LSB** 语义，本切片纳入回归验证 |
| **D1. 上轨双调节图层转场** | `trackIndex > 0` | 左腿与右腿均为已启用调节图层（`adj.enabled == true`） | 先将下方全部轨道合成为不透明画布 `belowRgba`（`layers.isEmpty` 时为 `opaqueProgramBackgroundRgba(width, height, stackBackground)`）；左腿 `lRgba = _applyUpperAdjustmentLayerStackRgba(belowRgba, left, layerOpacity: point.opacityQ16 / 65536.0)`，右腿 `rRgba = _applyUpperAdjustmentLayerStackRgba(belowRgba, right, layerOpacity: rightPoint.opacityQ16 / 65536.0)`；若为 `Push` / `Slide` / `Zoom` 则先 Fail-Closed 抛 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`；其余 6 类原地转场调用转场合成器（`rightOpacityQ16: 65536`，因两端不透明度已一次烘焙进各自调节权重）；用 `[(rgba: composed, opacityQ16: 65536)]` 替换 `layers` | `progress == 0` / `1` 与非转场上轨调节图层（`:1675-1698`）**0-LSB 一致**；对 `CrossDissolve`/`Wipe`/`IrisWipe`/`ClockWipe`/`LumaWipe`，恒等/0 不透明度调节图层在全部中间帧（`0 < progress < 1`）下方画面严格静止（`== belowRgba`），无二次透明度衰减、无黑化 |
| **D2. 上轨混合转场（调节图层 ↔ 普通视频/图片片段）** | `trackIndex > 0` | 一端为已启用调节图层，另一端为普通片段（`adj == null || !adj.enabled`） | 同样先求 `belowRgba`；调节图层端按 D1 走 `_applyUpperAdjustmentLayerStackRgba(belowRgba, ...)`；普通片段端通过 `coverageSampler` 离轨采样 → `_gradeClipRgba` → `_applyClipMotionMaskRgba` → `fitProgramRgbaIntoOutput(padAlpha: 0)` → 通过 `composeCurrentStack([(belowRgba, 65536), (regRgba, effectiveLegOpacityQ16)])` 线性光 source-over 叠于 `belowRgba` 得到不透明全画布帧；若为 `Push` / `Slide` / `Zoom` 则先 Fail-Closed 抛 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`；其余 6 类原地转场送入转场合成器（`rightOpacityQ16: 65536`），替换 `layers` | `progress == 0` / `1` 与各自独立画布帧 **0-LSB 一致**；恒等空调节图层（`adjustment: true, lift: 0`）自然退化为静止的 `belowRgba`，中间帧不拖动下方画面 |
| **D3. 三轨及以上叠加** | `V1` 视频 + `V2` 调节图层转场 + `V3` 叠加层/另一调节图层 | `V2` 替换 `layers` 后 `V3` 继续按 `trackIndex` 顺序叠加 | `V3` 普通层直接 `layers.add`，`V3` 调节图层以 `V2` 输出作为新 `belowRgba` | 严格自底向上，零干扰 |

---

## 2. 目标、非目标与跨端边界

### 2.1 目标

1. 解除单轨与多轨底轨全部 9 类原生转场、以及多轨上轨 6 类原地原生转场（`CrossDissolve`、`Wipe`、`DipToColor`、`IrisWipe`、`ClockWipe`、`LumaWipe`）上的 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED` 硬拒绝；上轨调节图层 `Push` / `Slide` / `Zoom` 几何转场保持 Fail-Closed。
2. 保证预览（`S1ProgramCompositor.composePixels`）与桌面离线导出（`encodeS1ProgramFrameSequence`）逐像素一致（0-LSB），并在约定边界条件下与非转场首尾边界帧连续一致（0-LSB）。
3. 保持 `.cube` LUT 与畸形调节配置在零透明度 / 零强度 / 非短路右腿等场景下 100% Fail-Closed。
4. 同步校准工作台诚实文案，不谎报未接入能力。

### 2.2 非目标（保持 Fail-Closed，本切片不触碰）

1. **嵌套序列调节图层**：`_refuseNestedSnapshotEffects` 继续以 `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` 拒绝。
2. **上轨调节图层 `Push` / `Slide` / `Zoom` 几何转场**：继续以 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED` 显式拒绝（防止将 `belowRgba` 一并推移、滑移错位或缩放出黑边；未来若需支持须改为仅对调节权重蒙版做几何变换）。
3. **原生转场含倒放 / 定格**：`_refuseNativeTransitionIfRetimed` 继续以 `CLIP_RETIME_TRANSITION_UNSUPPORTED` 拒绝（留待后续独立 PEC 切片）。
4. **Web 导出**：`apps/studio_web/lib/wasm_program_compositor.dart:267-278` 继续以 `CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED` 显式拒绝。
5. **音频与字幕零副作用**：不修改 `studio_media`、`audio_pipeline.dart`、`professional_workbench_controller.dart`、字幕轨、`S1ProgramCompositor.coverageForCaption`、桌面 MP4 字幕烧录及 Web `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED`。

### 2.3 依赖与零 `dart:io` 边界

- **零 `pubspec.yaml` 改动**（不新增任何第三方或内部包依赖）。
- **零新增 `dart:io`**：`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 与 `packages/studio_editor_ui/lib/professional_workbench_panels.dart` 均保持纯 Dart / Web 安全。
- 不修改 `packages/studio_motion_fx`、`packages/studio_color_hdr`、`packages/studio_document`、`packages/studio_nle_ops`。

---

## 3. 核心算法与合成顺序（`s1_native_cpu_frame_source.dart`）

### 3.1 抽取共享 9 类转场分发函数 `_dispatchNativeTransitionCoverageLayer`

将现网 `_composeIsolatedTransitionCoverageLayer` 尾部的 9 类转场分发（`:895-1001`，兜底 `:1005`）抽为私有静态方法：

```dart
static Uint8List _dispatchNativeTransitionCoverageLayer({
  required TimelineVideoPoint point,
  required int width,
  required int height,
  required Uint8List left,
  required Uint8List right,
  required int rightOpacityQ16,
  required NormalizedTimelineSnapshot snapshot,
})
```

- 按既有顺序分发 `CrossDissolve`、`Wipe`、`Push`、`Slide`、`DipToColor`、`IrisWipe`、`ClockWipe`、`LumaWipe`、`Zoom`。
- 兜底分支（未来若出现第 10 类未实现原生转场）：依次检查 `_transitionHasNonIdentityColorGrade` → `CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED`、`_transitionHasNonIdentityAdjustmentLayer` → `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`，否则 `CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED`。

### 3.2 非短路端点判定 `_transitionHasNonIdentityAdjustmentLayer`

新增辅助方法（替换 `_refuseNativeTransitionIfAdjustmentLayer` 的 3 处调用）：

```dart
static bool _transitionHasNonIdentityAdjustmentLayer(
  TimelineVideoPoint point,
  NormalizedTimelineSnapshot snapshot,
) {
  final secondary = point.secondary;
  if (secondary == null) return false;
  final left = _hasNonIdentityClipAdjustmentLayer(point.clipId, snapshot);
  final right = _hasNonIdentityClipAdjustmentLayer(secondary.clipId, snapshot);
  return left || right;
}
```

- 始终同时求值 `left` 与 `right`（**不短路**），确保即便左腿已为非恒等调节图层，右腿的畸形 `clipAdjustmentLayersByClipId` 仍稳定抛出 `CLIP_ADJUSTMENT_LAYER_INVALID`。
- 单轨（`:338-344`）与底轨（`:1648-1652`）入口先以非短路局部变量分别求值 `hasColorGrade`、`hasMotionMask`、`hasAdjustmentLayer`，再取 `hasColorGrade || hasMotionMask || hasAdjustmentLayer` 决定是否走 `_composeIsolatedTransitionCoverageLayer`。

### 3.3 单轨与底轨离轨转场接入（`_composeIsolatedTransitionCoverageLayer`）

在 `_composeIsolatedTransitionCoverageLayer` 内 `fitProgramRgbaIntoOutput` 与 `S5_TRACK_STACK_SIZE_MISMATCH` 校验结束之后（`:885` 之后）、`singleBlack` 左腿不透明度衰减（`:887-893`）之前，按画布尺寸 `(width, height)` 对两端分别调用：

```dart
if (baseEdges) {
  lRgba = _applyClipAdjustmentLayerRgba(
    rgba: lRgba,
    width: width,
    height: height,
    clipId: point.clipId,
    docJson: outerDocJson,
    time: time,
    snapshot: snapshot,
    layerOpacity: point.opacityQ16 / 65536.0,
  );
  rRgba = _applyClipAdjustmentLayerRgba(
    rgba: rRgba,
    width: width,
    height: height,
    clipId: rightPoint.clipId,
    docJson: outerDocJson,
    time: time,
    snapshot: snapshot,
    layerOpacity: rightPoint.opacityQ16 / 65536.0,
  );
}
```

- **零重复 `lift` 叠加**：`_gradeClipRgba` 内部调用 `_effectiveClipColorGradeSpec`，当 `adj.enabled && adj.exposureStops.abs() > 1e-9` 时已剥离 `lift`，因此全 6 阶段调色与 `color.exposure` 各自只生效一次。
- **Alpha / 动效透明度保持**：`applyClipAdjustmentLayerToRgba8` 严格不修改 Alpha 字节，因此 `lMotion.opacityFactor`、`effectiveRightOpacityQ16` 与 `singleBlack` 左腿不透明度衰减均无任何串扰或二次叠加。
- **0-LSB 恒等兼容**：若两端无调节图层或 `spec.isIdentity` 或 `opacity == 0`，`_applyClipAdjustmentLayerRgba` 原样返回 `rgba`；同时 `.cube` LUT 已在前置 `_gradeClipRgba` 中无条件校验。

### 3.4 上轨调节图层转场接入（`_composeUpperAdjustmentTransitionLayer`）

在多轨循环 `if (upperTransitionAdmitted)`（`:1631`）内：

1. 若 `!point.isNestedResolved && !point.secondary!.isNestedResolved`，先非短路解析两端配置：
   ```dart
   final leftAdj = _clipAdjustmentLayerSpec(point.clipId, input.snapshot);
   final rightAdj = _clipAdjustmentLayerSpec(point.secondary!.clipId, input.snapshot);
   ```
   （任何一端配置畸形均在此刻抛出 `CLIP_ADJUSTMENT_LAYER_INVALID`。）
2. 若 `(leftAdj != null && leftAdj.enabled) || (rightAdj != null && rightAdj.enabled)`：
   - **先拦截上轨几何转场**：若 `isPushTransitionPoint(point) || isSlideTransitionPoint(point) || isZoomTransitionPoint(point)`，直接抛出 `StudioException('CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED', 'upper-track adjustment layer does not support Push/Slide/Zoom geometric transitions')`（注意：两端 `_clipAdjustmentLayerSpec` 已在步骤 1 完成非短路校验，因此畸形调节配置优先报 `CLIP_ADJUSTMENT_LAYER_INVALID`）。
   - 计算 `belowRgba = layers.isEmpty ? opaqueProgramBackgroundRgba(width, height, stackBackground) : await composeCurrentStack(layers);`。
   - 定义局部腿求值辅助 `evalUpperLeg(TimelineVideoPoint leg, ClipAdjustmentLayerSpec? legAdj)`：
     - **调节图层腿（`legAdj != null && legAdj.enabled`）**：直接返回 `_applyUpperAdjustmentLayerStackRgba(belowRgba: belowRgba, width: width, height: height, clipId: leg.clipId, docJson: docJson, time: time, snapshot: input.snapshot, adjSpec: legAdj, layerOpacity: leg.opacityQ16 / 65536.0)`。
       - 内部 Stage A 先运行 `applyClipColorGradeToRgba8(belowRgba, gradeSpec)` 再按 `blendClipAdjustmentLayerRgba8` 混合，确保畸形 `.cube` LUT 即使在 `layerOpacity == 0` 或 `intensity == 0` 时也先抛出 `CLIP_COLOR_GRADE_LUT_INVALID`。
       - 内部 Stage B 运行 `applyClipAdjustmentLayerToRgba8` 施加 `color.exposure`。
       - 无需采样该调节图层占位媒体（与非转场上轨 `:1675-1698` 一致）。
     - **普通视频/图片腿（`legAdj == null || !legAdj.enabled`）**：
       1. 校验 `coverageSampler = previewIsolatedTransitionLegAt ?? previewLayerDocumentAt` 非空（否则抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`）。
       2. 离轨采样 `projectJsonWithIsolatedTransitionLeg(singleJson, leg: leg, time: time)`（文档不透明度已归一化为 100%）。
       3. 依次运行 `_gradeClipRgba` → `_applyClipMotionMaskRgba` → `fitProgramRgbaIntoOutput(padAlpha: 0)` → 校验 `S5_TRACK_STACK_SIZE_MISMATCH`。
       4. 计算 `effectiveLegOpacityQ16 = _effectiveOpacityQ16(leg.opacityQ16, motion.opacityFactor)`，并通过 `await composeCurrentStack([(rgba: belowRgba, opacityQ16: 65536), (rgba: regRgba, opacityQ16: effectiveLegOpacityQ16)])` 将普通腿以线性光 source-over 叠于 `belowRgba` 上，返回不透明全画布帧。
   - 分别求得 `lRgba = await evalUpperLeg(point, leftAdj)` 与 `rRgba = await evalUpperLeg(point.secondary!, rightAdj)`（先左后右确定性求值）。
   - 调用 `_dispatchNativeTransitionCoverageLayer(point: point, width: width, height: height, left: lRgba, right: rRgba, rightOpacityQ16: 65536, snapshot: input.snapshot)`。
   - 执行 `layers..clear()..add((rgba: composed, opacityQ16: 65536)); continue;`。
3. 否则（两端均非已启用调节图层）：走既有 `_composeIsolatedTransitionCoverageLayer(..., mode: _IsolatedTransitionMode.upperCoverage)`，`layers.add((rgba: composed, opacityQ16: point.opacityQ16)); continue;`，保证既有普通上轨转场 **0-LSB 不变**。

---

## 4. Fail-Closed 守卫矩阵

| 条件 | 触发位置 | 预期异常码 | 是否放宽 |
| --- | --- | --- | --- |
| 调节图层配置畸形（任一端点，含非短路右腿） | `_clipAdjustmentLayerSpec`（单/底/上轨入口） | `CLIP_ADJUSTMENT_LAYER_INVALID` | 不放宽 |
| 调节图层关联 `.cube` LUT 畸形（含 `opacity == 0` / `intensity == 0`） | `_gradeClipRgba` / `_applyUpperAdjustmentLayerStackRgba` Stage A | `CLIP_COLOR_GRADE_LUT_INVALID` | 不放宽 |
| 嵌套序列内含调节图层（含转场端点） | `_refuseNestedSnapshotEffects`（`:314` / `:1557`） | `UNSUPPORTED_EDIT_TECHNIQUE`（detail: `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`） | 不放宽 |
| 上轨含已启用调节图层的 `Push` / `Slide` / `Zoom` 转场 | `_composeUpperAdjustmentTransitionLayer`（步骤 2） | `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED` | **保持 Fail-Closed** |
| 原生转场端点启用倒放 / 定格 | `_refuseNativeTransitionIfRetimed`（`:319` / `:1583` / `:1647`） | `CLIP_RETIME_TRANSITION_UNSUPPORTED` | 不放宽 |
| 缺少离轨采样适配器（单轨/底轨转场或上轨混合普通腿） | `coverageSampler == null` | `S5_TRACK_STACK_ADAPTER_UNAVAILABLE` | 不放宽 |
| Web 导出含非恒等调节图层 | `apps/studio_web/lib/wasm_program_compositor.dart:278` | `CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED` | 不放宽 |
| Web 导出字幕烧录 | 既有 Web 导出守卫 | `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` | 不放宽 |

---

## 5. UI 诚实文案与既有测试断言更新清单

### 5.1 产品 UI 文案（仅 1 处，零布局/Key/Semantics 变更）

- **文件**：`packages/studio_editor_ui/lib/professional_workbench_panels.dart:683`（`Key('d3-motion-curve-banner')`）
- **旧文案**：
  > `12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure 与完整调色栈：三段 LUT/色轮/HSL/曲线）已接入节目监视器与桌面离线导出，视频片段倒放/定格已接入节目监视器与桌面离线导出（画面取样与该片段节目音频：倒放按采样帧倒序，定格静音；链接音频片段需自身开启或保留完整链接组），audio.gainDb 曲线已接入节目音频，恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频（原生转场含非恒等调节图层或已启用倒放/定格，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）`
- **新文案**（仅将括号内「原生转场含非恒等调节图层或已启用倒放/定格」更新为「原生转场含上轨调节图层 Push/Slide/Zoom 或已启用倒放/定格」；完整保留 `audio.gainDb 曲线已接入节目音频` 与 `12 项视觉动效曲线...` 双回归子串）：
  > `12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure 与完整调色栈：三段 LUT/色轮/HSL/曲线）已接入节目监视器与桌面离线导出，视频片段倒放/定格已接入节目监视器与桌面离线导出（画面取样与该片段节目音频：倒放按采样帧倒序，定格静音；链接音频片段需自身开启或保留完整链接组），audio.gainDb 曲线已接入节目音频，恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频（原生转场含上轨调节图层 Push/Slide/Zoom 或已启用倒放/定格，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）`
- 其余 2 处文案（`professional_workbench_panels.dart:741` 调色面板、`motion_fx_inspector_panel.dart:113` `motion-fx-honesty-badge`）未提及转场拒绝调节图层，保持原样不变。

### 5.2 既有测试断言同步清单（6 个测试文件，逐行核对）

1. `packages/studio_sdk/test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart:469-615`：将单轨、上轨（CrossDissolve/Wipe）、底轨 3 处 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED` 断言更新为验证成功渲染且与理论值一致（单轨用例补充 `previewLayerDocumentAt`，并保留缺适配器时抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE` 及畸形配置抛 `CLIP_ADJUSTMENT_LAYER_INVALID`）。
2. `packages/studio_sdk/test/preview_export_consistency/group_b_pec_adjustment_layer_full_grade_20261231_test.dart:753-936`：将 3 处 color-only adjustment transition 拒绝断言更新为验证成功渲染且符合 2-stage / `_gradeClipRgba` 预期；**保留** 1b（左腿非恒等 + 右腿畸形 → `CLIP_ADJUSTMENT_LAYER_INVALID`）、嵌套序列拒绝、零透明度畸形 `.cube` LUT 拒绝断言。
3. `packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_grade_motion_20261231_test.dart:1130-1169`：移除对 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED` 的拒绝断言，保留 `CLIP_RETIME_TRANSITION_UNSUPPORTED` 拒绝断言。
4. `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart:129`：同步 `d3-motion-curve-banner` 新文案。
5. `packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart:188`：同步 `d3-motion-curve-banner` 新文案。
6. `packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart:140`：同步 `d3-motion-curve-banner` 新文案。

---

## 6. 验证矩阵（T1–T8）

新增测试文件：`packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_adjustment_layer_20261231_test.dart`：

- **T1（单轨调节图层原生转场，黑底 & 非黑底）**：左/右单端与双端调节图层（`lift` + 完整调色栈 + 蒙版/强度曲线，含纯 `clipAdjustmentLayersByClipId` 无 `clipColorGradesByClipId` 用例），覆盖含 `Push`/`Slide`/`Zoom` 在内的转场类型，验证 `CrossDissolve` 与 `Wipe` 逐像素匹配参考公式、无 `lift` 双重叠加；**全画幅不透明覆盖**下 `progress == 0 / 1` 与非转场帧 0-LSB 一致，并显式验证非黑底信箱区遵循既有 `padAlpha: 255` 黑边压实语义。
- **T2（多轨底轨调节图层原生转场 + 上轨独立调节图层覆盖下轨转场）**：底轨 `V1` 转场端点含调节图层（含 `V2` 普通叠层与 `V2` 独立调节图层覆盖 `V1` 转场两种拓扑），验证全画幅不透明覆盖下与非转场底轨 0-LSB 连续、信箱区沿用既有黑边压实语义，且零越界。
- **T3（多轨上轨双调节图层转场，6 类原地原生转场 + 中间帧静止验证）**：`V1` 彩色基轨 + `V2` 左（暖色 LUT + `lift` + 蒙版）→ 右（冷色/低饱和 + `-lift`）调节图层转场，覆盖 `CrossDissolve`、`Wipe`、`DipToColor`、`IrisWipe`、`ClockWipe`、`LumaWipe` 全部 6 类，验证 `opacity < 1` 无黑化/无双重衰减、`progress == 0 / 1` 与独立上轨调节图层 0-LSB 一致；并对恒等/0 不透明度调节图层在中间帧（`progress == 0.5`）断言输出严格 0-LSB 等于 `belowRgba`（下方画面零位移、零缩放）。
- **T4（多轨上轨混合转场：调节图层 ↔ 普通视频/图片片段 + 三轨叠加）**：分别测试「调节图层 → 普通片段」与「普通片段 → 调节图层」（覆盖 `CrossDissolve` 与 `Wipe`，含恒等空调节图层 `adjustment: true, lift: 0` 与非恒等调节图层 + `V3` 叠加层），验证首尾 0-LSB 连续与**中间帧（`progress == 0.5`）**下方画面静止且线性光混合准确。
- **T5（预览 == 导出 PEC 闭环）**：对单轨、底轨、上轨双调节图层与上轨混合转场分别通过 `S1ProgramCompositor.composePixels` 与 `encodeS1ProgramFrameSequence`（冻结 `NormalizedTimelineSnapshot`）比对输出帧与哈希，验证预览与离线导出逐像素 0-LSB 一致。
- **T6（Fail-Closed 守卫矩阵）**：验证**上轨含调节图层的 `Push`、`Slide`、`Zoom`（含双调节图层与混合转场）→ `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`**；畸形调节配置（含非短路右腿，且优先于几何转场拒绝）→ `CLIP_ADJUSTMENT_LAYER_INVALID`；畸形 `.cube` LUT（含 `opacity == 0` / `intensity == 0`）→ `CLIP_COLOR_GRADE_LUT_INVALID`；嵌套序列转场调节图层 → `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`；转场倒放/定格 → `CLIP_RETIME_TRANSITION_UNSUPPORTED`；缺采样器 → `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`；Web 导出调节图层 → `CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED`。
- **T7（UI 诚实文案与视口零溢出）**：运行 `studio_editor_ui` 调节图层/倒放/音频/动效测试集（含 `390×844` 与 `1280×800` 视口零溢出用例），确认 `d3-motion-curve-banner` 双回归子串、`motion-fx-honesty-badge` 外层 `Semantics(liveRegion: true)` 全部通过。
- **T8（全量回归、静态分析与跨端守卫）**：运行 `packages/studio_sdk` 全部调节图层与原生转场 PEC 回归、`packages/studio_editor_ui` 对应回归及 `u3` 守卫（12/12）、`dart analyze` / `flutter analyze` 0 新增问题、核对零 `pubspec.yaml` 改动与零新增 `dart:io`。

---

## 7. 诚实边界、完整文件清单与回滚方案

### 7.1 诚实边界

- **单轨与底轨边界语义**：单轨与底轨（`trackIndex == 0`）下方无视频轨，遵循既有非转场语义（`_gradeClipRgba` 去重 `lift` + `_applyClipAdjustmentLayerRgba` 施加 `color.exposure`）。在**全画幅不透明覆盖（无透明外边/非黑底信箱区）**下，边界帧与非转场路径 0-LSB 一致；当片段带非黑底信箱区或半透明外边时，沿用既有转场黑边压实语义（`:804-810` / `:829-835` / `:851-875` `padAlpha: 255`），不推翻既有 `group_b_pec_native_transition_grade_motion_20261231_test.dart` 回归语义；底轨转场在 `:1662` 全程沿用左腿 `point.opacityQ16`（既有行为）。
- **上轨几何转场边界**：上轨含已启用调节图层时仅开放 6 类原地非几何转场（`CrossDissolve`、`Wipe`、`DipToColor`、`IrisWipe`、`ClockWipe`、`LumaWipe`）；`Push`、`Slide`、`Zoom` 保持 Fail-Closed（`CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`），避免将下方整栈画面 `belowRgba` 一并推移或缩放。
- **上轨混合转场信箱与 Web 预览差异**：上轨混合转场中普通片段腿若尺寸与画布不同，按 `padAlpha: 0` 透明信箱叠于 `belowRgba`；上轨**双调节图层**转场不依赖离轨采样器，因此在 Web 预览（无 `previewIsolatedTransitionLegAt`）下亦可直接渲染，而单轨、底轨及上轨混合普通腿仍需离轨采样器（缺适配器时抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`）。
- 仍为纯 Dart CPU 求值；GPU 路径、Web 导出、嵌套序列调节图层、上轨调节图层 `Push`/`Slide`/`Zoom` 及原生转场倒放/定格均保持显式 Fail-Closed。

### 7.2 涉及文件清单（共 9 个文件）

1. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`（实现）
2. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（仅 `:683` 诚实文案）
3. `packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_adjustment_layer_20261231_test.dart`（新增 T1–T6 测试）
4. `packages/studio_sdk/test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart`（更新既有拒绝断言）
5. `packages/studio_sdk/test/preview_export_consistency/group_b_pec_adjustment_layer_full_grade_20261231_test.dart`（更新既有拒绝断言）
6. `packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_grade_motion_20261231_test.dart`（移除旧调节图层拒绝断言）
7. `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart`（同步文案断言）
8. `packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart`（同步文案断言）
9. `packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart`（同步文案断言）

### 7.3 回滚方案

本切片无文档 Schema 变更、无依赖变更、无持久格式变更；若发现回归，直接 `git revert` 本切片提交即可完整恢复 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED` 拒绝与旧文案，零数据迁移成本。
