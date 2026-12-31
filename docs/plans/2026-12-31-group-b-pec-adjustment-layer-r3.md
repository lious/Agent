# 组 B #1（PEC）：调节图层（Adjustment Layer）接入节目监视器与桌面离线导出（R3）

- 状态：待四方复审（字幕导出、音频、跨端、美术设计 0/4；未齐 4/4 前不编码）
- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 对应双总清单：**组 B 第 1 项（时间线预览与导出一致 PEC）**，并对应能力对齐矩阵 **D3（动效、关键帧、蒙版与调节图层）**
- 远端基线：`origin/feat/studio-foundation-20261125` 顶端 `9bae191e`（R2；R1 为 `4967d891`，父提交 `8644ed9c`）
- 规范依据：`docs/studio/DEVELOPMENT-PROCESS.md`、`docs/plans/HANDOFF.md`、`docs/plans/group-b-step1-pec-motion-mask-20261228-r3.md`
- 编号保留声明：本规划不占用且不假装找回 C31、M40、X34 原文。
- **R2 → R3 修订对照**：
  1. **修正动效页诚实横幅转场拒绝范围表述，与事实严格一致**（响应跨端 R2 必改 1）：将第 113 行横幅尾部拆分为「单轨/底轨转场含非恒等动效/蒙版、全部原生转场含非恒等调节图层，以及 Web 导出含非恒等动效/蒙版/调节图层时显式拒绝」（上层轨道转场仍正常应用动效与形状蒙版，仅调节图层在全部原生转场中拒绝）。
  2. **落盘三项编码细节**（响应跨端 R2 非阻塞 1–3）：`layerOpacity` 明确取 `point.opacityQ16 / 65536.0`（不取已乘入 `curve['opacity']` 的 `effectiveOpacityQ16`，避免与 `intensityTrack` 平方衰减）；单轨/底轨调节图层在 `fitProgramRgbaIntoOutput` 之后施加，确保画布归一化蒙版坐标与输出画布尺寸一致；T9 修正为调用 `apps/studio_web/lib/wasm_program_compositor.dart` 的真实入口 `tryCreateWasmProgramCompositor` / `registerWasmEncodeS1Override`（守卫位于 `:224-257`），并将 4 个新增测试文件一并补入 §6 清单。
- **R1 → R2 修订对照**：
  1. **补齐上层轨道全部 9 个已准入原生转场分支的 fail-closed 拦截**（响应跨端 R1 必改 1）：`_refuseNativeTransitionIfAdjustmentLayer` 同步挂入单轨（`:298`）、多轨底轨（`:1911`）以及上层轨道全部 9 个原生转场分支（叠化/划像/推移/滑动/叠色/光圈/时钟/亮度/缩放，`:926, 1048, 1171, 1293, 1416, 1539, 1663, 1786, 1908` 之前统一拦截），T7 补测上层轨道转场拒绝。
  2. **明确上层调节图层片段 `opacityQ16` 与蒙版画布坐标语义**（响应跨端 R1 必改 2）：`applyClipAdjustmentLayerToRgba8` 接收 `double layerOpacity = 1.0`（来自 `opacityQ16 / 65536.0`，钳制 `[0.0, 1.0]`），`effectiveStops = spec.exposureStops * intensity * layerOpacity * coverage`；`layerOpacity <= 1e-9` 时恒等跳过且不遮挡下方轨道；蒙版固定按画布归一化坐标 `(px + 0.5) / width, (py + 0.5) / height` 采样（不随调节图层自身 2D 变换/裁切偏移）；T4/T6 补测 `opacityQ16 == 0`、`0.5` 与画布蒙版。
  3. **保留动效页横幅既有 PEC 回归子串并补全检查器诚实横幅前段**（响应美术设计 R1 必改 1–2、跨端 R1 必改 3）：`d3-motion-curve-banner` 完整保留 `12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出` 与 `audio.gainDb 曲线已接入节目音频` 两段精确子串；`motion-fx-honesty-badge` 保留完整前段 `纯 Dart CPU 求值：12 项视觉动效曲线、形状蒙版与调节图层（color.exposure）已接入节目监视器与桌面导出；未接 GPU、未接 Web 导出，AI 分割未接线。` 及外层 `Semantics(liveRegion: true)`；T10 补入 `group_b_audio_pec_20261228_test.dart`，T8 补 390×844 / 1280×800 无溢出检查。
  4. **补齐非阻塞细节**（响应跨端 R1 非阻塞 1–3）：注明 `intensityTrack`/`lift` 钳制与旧 `adjustments` getter 的有意口径差异、直通 BT.709 按 IEC sRGB 近似线性化（预览与导出同源保证逐像素 PEC）、`professional_workbench_controller.dart:1808, 1908, 5640` 三处快照重建透传，以及将 T9 Web 导出守卫真测放在 `apps/studio_web/test/clip_adjustment_layer_web_export_guard_20261231_test.dart`。

## 1. 现状与缺口

1. **前端入口与模型契约已就绪，但未接入真实渲染与导出管线**：
   - `packages/studio_editor_ui/lib/professional_workbench_panels.dart:667` 已提供 `_toggle(c, 'adjustment', '调节图层')`，写入 `session.professionalData['clips'][clipId]['adjustment']`，已支持撤销/重做与草稿持久化。
   - `packages/studio_editor_ui/lib/professional_workbench_controller.dart:2752-2770` 的 `adjustments` getter 已构造 `motion.AdjustmentLayerClip`。
   - `packages/studio_motion_fx/lib/src/adjustments.dart` 已实现纯 Dart `AdjustmentEffect`、`AdjustmentLayerClip`、`ResolvedAdjustment` 与 `AdjustmentStackResolver`。
2. **节目监视器与桌面离线导出尚未消费调节图层**：
   - `NormalizedTimelineSnapshot` 尚未携带 `clipAdjustmentLayersByClipId`；
   - `S1NativeCpuFrameSource` 预览与桌面离线导出均忽略 `adjustment`；
   - `apps/studio_web/lib/wasm_program_compositor.dart` 尚未拦截非恒等调节图层；
   - `d3-motion-curve-banner` 与 `motion-fx-honesty-badge` 仍标注调节图层未接入。

## 2. 范围、目标与明确不做

### 2.1 本切片目标

1. 在**节目监视器预览**与**桌面离线导出（`S1NativeCpuFrameSource`）**两条共享同一 CPU 合成器的路径上，接入调节图层真实像素求值，实现 **预览 = 导出** 逐帧一致（PEC）。
2. 在 **Web 导出（`wasm_program_compositor.dart`）**、**单轨/底轨/上层全部原生转场**、**嵌套快照**与**非法配置**上全部显式 fail-closed 拒绝。
3. 同步更新动效页与检查器诚实横幅文案（保留全部既有 Widget Key 及既有 PEC 回归精确子串）。

### 2.2 明确不做（留待后续切片）

- 不接入倒放（`reverse`）、定格（`freeze`）、保调（`preservePitch`）、文档级 `nleDocument mask` 占位元数据与 AI 分割/跟踪。
- 不实现 GPU Shader 加速或 Web WASM 端调节图层导出（Web 导出显式拒绝）。
- 不新增音频调节图层语义（`isVideo == false` 恒不生效，不影响音频轨与字幕轨）。
- 不改动既有 `ProfessionalWorkbenchController.adjustments` getter 签名与返回值语义（保证 `color_wheels_capability_20261228_test.dart` T4 零回归）。
- 不启动组 A 全量测试与组 B 六端全量可视化交互测试。

## 3. 数据契约与快照透传

### 3.1 `packages/studio_motion_fx`（纯 Dart、零 `dart:io`、Web 安全）

新增 `packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart` 并从 `studio_motion_fx.dart` 导出：

1. **结构化异常**：`ClipAdjustmentLayerException(code, [detail])`，非法配置统一错误码 `CLIP_ADJUSTMENT_LAYER_INVALID`。
2. **配置提取**：`Map<String, Map<String, dynamic>>? extractClipAdjustmentLayersByClipId(Object? rawClips, {Set<String>? clipIds})`：
   - 从 `professionalData['clips']` 深拷贝提取 `adjustment`、`lift`、`curve`、`mask`、`feather`、`maskInvert`。
   - `adjustment` 缺失或为 `false` 时不产出条目；非 `bool` 原样透传并在解析时抛 `CLIP_ADJUSTMENT_LAYER_INVALID`。
3. **规格解析 `ClipAdjustmentLayerSpec`**：
   - `enabled`：`raw['adjustment']`，缺失或 `false` 视为未启用；非 `bool` 抛 `CLIP_ADJUSTMENT_LAYER_INVALID`。
   - `exposureStops`：读取 `raw['lift']`（默认 `0.0`），非有限数值抛 `CLIP_ADJUSTMENT_LAYER_INVALID`，钳制在 `[-4.0, 4.0]`（注：既有 `ProfessionalWorkbenchController.adjustments` getter 在 `:2762` 未钳制 `lift` 且读当前选中动效 `motionTrack`，本切片保持该旧 getter 不变以零回归 T4，真实像素求值统一以稳定 `curve['opacity']` / `curve['keys']` 与 `[-4.0, 4.0]` 钳制为准）。
   - `intensityTrack`：解析 `curve['opacity']` 或单轨 `curve['keys']`（值域钳制 `[0.0, 1.0]`）；无曲线时恒为 `1.0`；非法曲线抛 `CLIP_ADJUSTMENT_LAYER_INVALID`。
   - `masks`：与 `ClipMotionMaskSpec` 同源（`none`/空/缺失 → `null` 全幅；`MaskShape.values` → `MaskStack`，`feather` 钳制 `[0.0, 1.0]`，支持 `maskInvert`；未知非空字符串抛 `CLIP_ADJUSTMENT_LAYER_INVALID`）。
   - `bool get isIdentity => !enabled || exposureStops.abs() <= 1e-9;`
4. **纯 Dart CPU 像素求值**：
   - `Uint8List applyClipAdjustmentLayerToRgba8({required Uint8List rgba, required int width, required int height, required ClipAdjustmentLayerSpec spec, required double localTimeSec, double layerOpacity = 1.0})`：
     - 钳制 `opacity = layerOpacity.clamp(0.0, 1.0)`；若 `spec.isIdentity || opacity <= 1e-9` 直接返回原缓冲拷贝（零改写）。
     - 计算当前帧强度 `intensity = spec.evaluateIntensity(localTimeSec).clamp(0.0, 1.0)`；若 `intensity <= 1e-9` 直接返回原缓冲拷贝。
     - 对每个像素 `(px, py)`：
       - 若 `spec.masks != null`，按**画布归一化坐标** `nx = (px + 0.5) / width`、`ny = (py + 0.5) / height` 采样 `coverage = spec.masks!.coverageAt(nx, ny, time: localTimeSec).clamp(0.0, 1.0)`（调节图层蒙版固定在画布空间求值，不随调节图层片段自身 2D 变换/裁切偏移）；否则 `coverage = 1.0`。
       - 计算有效曝光档位 `effectiveStops = spec.exposureStops * intensity * opacity * coverage`；若 `effectiveStops.abs() <= 1e-9` 跳过。
       - 计算线性增益 `gain = math.pow(2.0, effectiveStops).toDouble()`，对直通 RGB 执行 IEC 61966-2-1 `sRGB → linear → * gain → clamp(0, 1) → linear → sRGB` 并四舍五入至 `0..255`；Alpha 通道 `A` 严格保持不变（注：合成层直通像素按 BT.709 编码，此处采用 IEC sRGB 近似线性化，预览与桌面导出共用同一函数保证逐像素 PEC 一致）。

### 3.2 `packages/studio_document` 快照透传

1. `packages/studio_document/lib/program_compositor_contract.dart`：`NormalizedTimelineSnapshot` 新增不可变深拷贝可选字段 `final Map<String, Map<String, dynamic>>? clipAdjustmentLayersByClipId;`（零 `studio_motion_fx` 依赖，无循环依赖）。
2. `packages/studio_document/lib/export_timeline_clone.dart`：`_snapshotFromTimeline` / `toNormalizedTimelineSnapshot` 同步透传 `timeline['clipAdjustmentLayersByClipId']`。

### 3.3 `packages/studio_editor_ui` 预览与导出克隆绑定

1. **预览路径**（`packages/studio_editor_ui/lib/program_compositor_monitor.dart`）：`_snapshotFromSession` 注入 `clipAdjustmentLayersByClipId: extractClipAdjustmentLayersByClipId(widget.session.professionalPanelPreview['clips'], clipIds: ...)`。
2. **导出克隆与快照重建路径**（`packages/studio_editor_ui/lib/professional_workbench_controller.dart`）：
   - `exportCloneTimelineFromSession()` 新增 `'clipAdjustmentLayersByClipId'`；
   - 同步核对并透传 `professional_workbench_controller.dart:1808, 1908, 5640` 等所有复制/重建 `NormalizedTimelineSnapshot` 辅助路径的 `clipAdjustmentLayersByClipId`；
   - 新增异常映射确保 `ClipAdjustmentLayerException` 统一映射为 `StudioException(error.code)`。

## 4. 合成器求值顺序与多轨/单轨语义（`studio_sdk`）

在 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 中，预览与桌面离线导出共享完全一致的规则：

1. **单轨视频（`videoTracks.length == 1`，轨道索引 `0`）**：
   - 在该片段完成自身调色、动效/蒙版并经 `fitProgramRgbaIntoOutput` 适配至输出画布尺寸之后、叠底背景之前，若具有非恒等 `ClipAdjustmentLayerSpec`，调用 `applyClipAdjustmentLayerToRgba8(..., layerOpacity: point.opacityQ16 / 65536.0)` 施加曝光效果（`layerOpacity` 取原始 `point.opacityQ16 / 65536.0`，不取已乘入 `curve['opacity']` 的 `effectiveOpacityQ16`，避免与 `intensityTrack` 发生平方衰减，并保证画布归一化蒙版坐标与输出画布尺寸一致）。
2. **多轨视频（`videoTracks.length > 1`，按 `order` 从下到上 `0 .. N-1`）**：
   - 轨道 `i == 0` 启用非恒等调节图层时，按单轨规则作用于轨道 `0` 自身像素。
   - 轨道 `i > 0`（上层可见视频轨）片段启用调节图层（`spec.enabled == true`）时：
     - 先将下方 `0 .. i-1` 层与背景合成为当前下部累积帧 `belowRgba`；
     - 调用 `applyClipAdjustmentLayerToRgba8(..., rgba: belowRgba, layerOpacity: point.opacityQ16 / 65536.0)`（取原始 `point.opacityQ16 / 65536.0`，不取 `effectiveOpacityQ16`，避免与 `intensityTrack` 平方衰减），以结果作为后续更上层轨道（`i+1 .. N-1`）的底图；
     - 不绘制该调节图层片段自身的源画面（即便是 `spec.isIdentity == true` 或 `opacityQ16 == 0`，亦不以源画面遮挡下方轨道）；
     - 轨道 `i+1 .. N-1` 位于调节图层之上，不受影响。
3. **Fail-Closed 边界守卫**：
   - **非法配置**：`ClipAdjustmentLayerException` 映射为 `StudioException('CLIP_ADJUSTMENT_LAYER_INVALID')`。
   - **原生转场（全覆盖单轨 + 底轨 + 上层全部 9 个转场分支）**：`_refuseNativeTransitionIfAdjustmentLayer` 检查转场双腿，若任一腿含非恒等调节图层即抛 `StudioException('CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED')`，并统一挂入：
     1. 单轨原生转场入口（`:298`）；
     2. 多轨上层全部 9 个已准入原生转场分支（叠化、划像、推移、滑动、叠色、光圈、时钟、亮度、缩放，`:926, 1048, 1171, 1293, 1416, 1539, 1663, 1786, 1908` 之前统一拦截，杜绝 `continue` 绕过）；
     3. 多轨底轨原生转场入口（`:1911`）。
   - **嵌套快照**：`_refuseNestedSnapshotEffects` 扩展检查 `_hasNonIdentityClipAdjustmentLayer`，命中抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED')`。
   - **音频与字幕**：调节图层绝不进入音频混音器，也不影响视频合成之后绘制的字幕叠加与烧录。

## 5. 平台差异与 UI 诚实边界

| 平台 | 预览行为 | 导出行为 |
| --- | --- | --- |
| 桌面（Linux / macOS / Windows） | `S1NativeCpuFrameSource` 纯 Dart CPU 实算，与桌面导出逐像素一致 | `encodeS1` 复用同一 `S1NativeCpuFrameSource`，冻结快照逐帧一致 |
| Web | 监视器走纯 Dart CPU 预览可一致求值 | `apps/studio_web/lib/wasm_program_compositor.dart` 检测 `snapshot.clipAdjustmentLayersByClipId`：非法配置抛 `CLIP_ADJUSTMENT_LAYER_INVALID`，存在非恒等调节图层显式抛 `StudioException('CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED')` |
| 移动端（iOS / Android） | 复用纯 Dart 契约，零 `dart:io`；本切片不宣称真机验收 | 沿用现有平台导出边界，不宣称真机/商店验收 |

UI 文案同步（完整保留全部既有 Widget Key 及既有回归测试精确断言子串）：
- `professional_workbench_panels.dart:669`（`Key('d3-motion-curve-banner')`）完整文案：
  `12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure）已接入节目监视器与桌面离线导出，audio.gainDb 曲线已接入节目音频（倒放/定格/保调未接入；单轨/底轨转场含非恒等动效/蒙版、全部原生转场含非恒等调节图层，以及 Web 导出含非恒等动效/蒙版/调节图层时显式拒绝）`
- `motion_fx_inspector_panel.dart:113`（保留 `Key('motion-fx-honesty-badge')` 与外层 `Semantics(liveRegion: true)`）完整文案：
  `纯 Dart CPU 求值：12 项视觉动效曲线、形状蒙版与调节图层（color.exposure）已接入节目监视器与桌面导出；未接 GPU、未接 Web 导出，AI 分割未接线。`
  （本规划经 4/4 批准同步更新 `motion_fx_inspector_panel_m30_20261226_test.dart:83` 对应的整串横幅文案断言，仅文案同步，不删减断言。）

## 6. 计划改动文件清单

1. `packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart`（新增）
2. `packages/studio_motion_fx/lib/studio_motion_fx.dart`（导出新模块）
3. `packages/studio_document/lib/program_compositor_contract.dart`（`NormalizedTimelineSnapshot` 新增字段）
4. `packages/studio_document/lib/export_timeline_clone.dart`（透传新字段）
5. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`（单轨/多轨求值、`opacityQ16` 调制与单轨/底轨/上层 9 转场分支/嵌套守卫）
6. `packages/studio_editor_ui/lib/program_compositor_monitor.dart`（预览快照注入）
7. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（导出克隆冻结与 `:1808, :1908, :5640` 快照重建透传）
8. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（`d3-motion-curve-banner` 精确文案同步）
9. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`（`motion-fx-honesty-badge` 精确文案同步）
10. `packages/studio_editor_ui/test/motion_fx_inspector_panel_m30_20261226_test.dart`（仅同步 `:83` 横幅文案断言）
11. `apps/studio_web/lib/wasm_program_compositor.dart`（Web 导出 fail-closed 守卫，挂入 `:224-257` `registerWasmEncodeS1Override` / `tryCreateWasmProgramCompositor` 链路）
12. `packages/studio_motion_fx/test/clip_adjustment_layer_20261231_test.dart`（新增 T1–T4）
13. `packages/studio_sdk/test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart`（新增 T5–T7）
14. `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart`（新增 T8）
15. `apps/studio_web/test/clip_adjustment_layer_web_export_guard_20261231_test.dart`（新增 T9）

## 7. 定向测试计划（4/4 通过后编码并执行）

1. **`packages/studio_motion_fx/test/clip_adjustment_layer_20261231_test.dart`**：
   - T1：`adjustment` 关闭/缺失或 `lift == 0` 为恒等，像素零改写；非法 `adjustment`/非有限 `lift`/未知 `mask` 抛 `CLIP_ADJUSTMENT_LAYER_INVALID`。
   - T2：正负 `exposureStops` 按 IEC sRGB↔linear 精确改变 RGB 且保持 Alpha 不变。
   - T3：`intensityTrack` 关键帧随 `localTimeSec` 调制曝光强度。
   - T4：`ShapeMask` + `feather` + `maskInvert` 按画布归一化坐标局部施加曝光；验证 `layerOpacity == 0.0` 恒等跳过与 `layerOpacity == 0.5` 将 `effectiveStops` 减半。
2. **`packages/studio_sdk/test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart`**：
   - T5：单轨视频预览帧与 `encodeS1` 导出帧逐像素一致（PEC），且随 `lift` / 蒙版实时变化。
   - T6：三轨视频（V1 底轨、V2 调节图层、V3 上层叠画）验证 V2 仅调节 V1 合成结果、不覆盖 V1 画面、不影响 V3 像素；并验证 V2 `opacityQ16 == 0` 跳过调节且不遮挡 V1、V2 `opacityQ16 == 32768` 按 0.5 调制曝光。
   - T7：单轨转场、多轨底轨转场与**上层轨道原生转场**含非恒等调节图层均抛 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`；嵌套快照含非恒等调节图层抛 `UNSUPPORTED_EDIT_TECHNIQUE`；非法配置抛 `CLIP_ADJUSTMENT_LAYER_INVALID`。
3. **`packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart`**：
   - T8：面板勾选 `adjustment`、拖动 `lift` 后，监视器预览快照与导出克隆均携带冻结后的 `clipAdjustmentLayersByClipId`，撤销/重做恢复原值；并覆盖 390×844 与 1280×800 下两处横幅无溢出。
4. **`apps/studio_web/test/clip_adjustment_layer_web_export_guard_20261231_test.dart`**：
   - T9：通过 `apps/studio_web/lib/wasm_program_compositor.dart` 的真实入口（`tryCreateWasmProgramCompositor` / `registerWasmEncodeS1Override`，守卫位于 `:224-257`）验证非恒等调节图层抛 `CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED`，非法配置抛 `CLIP_ADJUSTMENT_LAYER_INVALID`，恒等配置正常放行。
5. **T10（回归与静态分析）**：
   - 回归运行 `color_wheels_capability_20261228_test.dart`、`group_b_step1_motion_mask_pec_20261228_test.dart`、`group_b_audio_pec_20261228_test.dart`、`motion_fx_inspector_panel_m30_20261226_test.dart` 与 `u3` 守卫（`LD_LIBRARY_PATH=/tmp/sqlite-3541-step5`），且对全部改动与新增文件运行 `flutter analyze` 确认 0 错误 0 警告。
