# 组 B #1（PEC）：调节图层（Adjustment Layer）接入节目监视器与桌面离线导出（R1）

- 状态：待四方初审（字幕导出、音频、跨端、美术设计 0/4；未齐 4/4 前不编码）
- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 对应双总清单：**组 B 第 1 项（时间线预览与导出一致 PEC）**，并对应能力对齐矩阵 **D3（动效、关键帧、蒙版与调节图层）**
- 远端基线：`origin/feat/studio-foundation-20261125` 顶端 `12019090`
- 规范依据：`docs/studio/DEVELOPMENT-PROCESS.md`、`docs/plans/HANDOFF.md`、`docs/plans/group-b-step1-pec-motion-mask-20261228-r3.md`
- 编号保留声明：本规划不占用且不假装找回 C31、M40、X34 原文。

## 1. 现状与缺口

1. **前端入口与模型契约已就绪，但未接入真实渲染与导出管线**：
   - `packages/studio_editor_ui/lib/professional_workbench_panels.dart:667` 已提供可交互开关 `_toggle(c, 'adjustment', '调节图层')`，写入 `session.professionalData['clips'][clipId]['adjustment']`，并可走既有撤销/重做与草稿持久化。
   - `packages/studio_editor_ui/lib/professional_workbench_controller.dart:2752-2770` 的 `adjustments` getter 已将开启的 `adjustment` 构造为 `motion.AdjustmentLayerClip`（`effects: [AdjustmentEffect(id: 'color.exposure', parameters: {'stops': number('lift', 0)})]`、`intensityTrack: motionTrack`、`masks: masks`）。
   - `packages/studio_motion_fx/lib/src/adjustments.dart` 已实现纯 Dart 的 `AdjustmentEffect`、`AdjustmentLayerClip`、`ResolvedAdjustment` 与 `AdjustmentStackResolver`。
2. **节目监视器与桌面离线导出尚未消费调节图层**：
   - `NormalizedTimelineSnapshot`（`packages/studio_document/lib/program_compositor_contract.dart`）目前携带 `clipColorGradesByClipId` 与 `clipMotionMasksByClipId`，但未携带调节图层快照。
   - `S1NativeCpuFrameSource`（`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`）在预览与桌面离线导出时均忽略 `adjustment`，导致用户勾选「调节图层」后在监视器与导出结果中均无视觉变化。
   - `apps/studio_web/lib/wasm_program_compositor.dart` 目前对调色、动效/蒙版、烧录字幕做显式拒绝，但对非恒等调节图层尚未做 fail-closed 拦截。
   - `d3-motion-curve-banner`（`professional_workbench_panels.dart:669`）与 `motion_fx_inspector_panel.dart:113` 仍注明「调节图层未接入 / 未接线」。

## 2. 范围、目标与明确不做

### 2.1 本切片目标

1. 在**节目监视器预览**与**桌面离线导出（`S1NativeCpuFrameSource`）**两条共享同一 CPU 合成器的路径上，接入调节图层的真实像素求值，实现 **预览 = 导出** 逐帧一致（PEC）。
2. 在 **Web 导出（`wasm_program_compositor.dart`）**、**原生转场**、**嵌套快照**与**非法配置**上全部显式 fail-closed 拒绝，绝不静默丢弃或降级。
3. 同步更新动效页与检查器诚实横幅文案，保持既有 Widget Key、既有同步 API 与既有测试行为不变。

### 2.2 明确不做（留待后续切片）

- 不接入倒放（`reverse`）、定格（`freeze`）、保调（`preservePitch`）、文档级 `nleDocument mask` 占位元数据与 AI 分割/跟踪。
- 不实现 GPU Shader 加速或 Web WASM 端调节图层导出（Web 导出显式拒绝）。
- 不新增音频调节图层语义（遵循 `AdjustmentStackResolver`：`isVideo == false` 恒不生效，不影响音频轨与字幕轨）。
- 不改动既有 `ProfessionalWorkbenchController.adjustments` getter 签名与返回值语义（保证 `color_wheels_capability_20261228_test.dart` T4 零回归）。
- 不启动组 A 全量测试与组 B 六端全量可视化交互测试。

## 3. 数据契约与快照透传

### 3.1 `packages/studio_motion_fx`（纯 Dart、零 `dart:io`、Web 安全）

新增 `packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart` 并从 `studio_motion_fx.dart` 导出：

1. **结构化异常**：
   - `ClipAdjustmentLayerException(code, [detail])`，非法配置统一使用错误码 `CLIP_ADJUSTMENT_LAYER_INVALID`。
2. **配置提取**：
   - `Map<String, Map<String, dynamic>>? extractClipAdjustmentLayersByClipId(Object? rawClips, {Set<String>? clipIds})`：
     - 从 `professionalData['clips']` 深拷贝提取每个片段的调节图层相关子集（`adjustment`、`lift`、`curve`、`mask`、`feather`、`maskInvert`）。
     - 若某片段 `adjustment` 缺失或为 `false`，不产出条目（零开销，不影响既有工程）。
     - 若 `adjustment` 非布尔值，原样透传并在 `fromProfessionalClipConfig` 中抛出 `CLIP_ADJUSTMENT_LAYER_INVALID`（fail-closed）。
3. **规格解析 `ClipAdjustmentLayerSpec`**：
   - `ClipAdjustmentLayerSpec.fromProfessionalClipConfig(Map<String, dynamic> raw)`：
     - `enabled`：`raw['adjustment']`，缺失或 `false` 视为未启用（`isIdentity == true`）；非 `bool` 抛 `CLIP_ADJUSTMENT_LAYER_INVALID`。
     - `exposureStops`：读取 `raw['lift']`（默认 `0.0`），非有限数值抛 `CLIP_ADJUSTMENT_LAYER_INVALID`，合法范围钳制在 `[-4.0, 4.0]`（与 `ProfessionalWorkbenchController.adjustments` 的 `color.exposure.stops` 一致）。
     - `intensityTrack`：复用既有 `curve` 解析逻辑（支持分桶 `curve['opacity']` 或单轨 `curve['keys']`，值域钳制 `[0.0, 1.0]`）；无曲线时恒为 `1.0`。非法曲线抛 `CLIP_ADJUSTMENT_LAYER_INVALID`。
     - `masks`：复用 `ClipMotionMaskSpec` 相同的形状蒙版规则（`none`/空/缺失 → `null` 全幅生效；`MaskShape.values` 合法值 → 构造对应 `MaskStack`，`feather` 钳制 `[0.0, 1.0]`，支持 `maskInvert`；未知非空字符串抛 `CLIP_ADJUSTMENT_LAYER_INVALID`）。
     - `bool get isIdentity => !enabled || exposureStops.abs() <= 1e-9;`（注：即便 `enabled == true`，当 `exposureStops == 0` 时曝光增益恒为 `1.0`，像素恒等，可避免误拦截默认值为 0 的开启状态；非零 `exposureStops` 且 `enabled == true` 时 `isIdentity == false`）。
4. **纯 Dart CPU 像素求值**：
   - `Uint8List applyClipAdjustmentLayerToRgba8({required Uint8List rgba, required int width, required int height, required ClipAdjustmentLayerSpec spec, required double localTimeSec})`：
     - 若 `spec.isIdentity` 直接返回原缓冲拷贝（或零改写）。
     - 计算当前帧强度 `intensity = spec.evaluateIntensity(localTimeSec).clamp(0.0, 1.0)`；若 `intensity <= 1e-9` 返回无变化。
     - 对每个像素 `(px, py)`：
       - 若 `spec.masks != null`，计算归一化坐标 `nx = (px + 0.5) / width`、`ny = (py + 0.5) / height`，取 `coverage = spec.masks!.coverageAt(nx, ny, time: localTimeSec).clamp(0.0, 1.0)`；否则 `coverage = 1.0`。
       - 计算有效曝光档位 `effectiveStops = spec.exposureStops * intensity * coverage`；若 `effectiveStops.abs() <= 1e-9` 跳过该像素。
       - 计算线性增益 `gain = math.pow(2.0, effectiveStops).toDouble()`。
       - 对直通 RGB 三通道分别执行 IEC 61966-2-1 `sRGB → linear → * gain → clamp(0, 1) → linear → sRGB` 并四舍五入至 `0..255`；Alpha 通道 `A` 严格保持不变。

### 3.2 `packages/studio_document` 快照透传

1. `packages/studio_document/lib/program_compositor_contract.dart`：
   - `NormalizedTimelineSnapshot` 新增可选只读字段 `final Map<String, Map<String, dynamic>>? clipAdjustmentLayersByClipId;`（深拷贝不可变封装，与 `clipMotionMasksByClipId` 一致）。
2. `packages/studio_document/lib/export_timeline_clone.dart`：
   - `_snapshotFromTimeline` / `toNormalizedTimelineSnapshot` 同步透传 `timeline['clipAdjustmentLayersByClipId']`。

### 3.3 `packages/studio_editor_ui` 预览与导出克隆绑定

1. **预览路径**（`packages/studio_editor_ui/lib/program_compositor_monitor.dart`）：
   - `_snapshotFromSession` 注入 `clipAdjustmentLayersByClipId: extractClipAdjustmentLayersByClipId(widget.session.professionalPanelPreview['clips'], clipIds: ...)`，确保实时面板预览滑杆（`lift` / `feather` / `mask` / `adjustment`）与监视器实时联动。
2. **导出克隆路径**（`packages/studio_editor_ui/lib/professional_workbench_controller.dart`）：
   - `exportCloneTimelineFromSession()` 新增 `'clipAdjustmentLayersByClipId'`，从 `session.professionalData['clips']` 提取并冻结进导出克隆；所有复制/重写 `NormalizedTimelineSnapshot` 的辅助路径同步透传 `clipAdjustmentLayersByClipId`。
   - `ensureClipMotionMaskValid` 旁新增异常映射辅助，确保 `ClipAdjustmentLayerException` 统一映射为 `StudioException(error.code)`。

## 4. 合成器求值顺序与多轨/单轨语义（`studio_sdk`）

在 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 中，预览与桌面离线导出共享以下完全一致的规则：

1. **单轨视频（`videoTracks.length == 1`，即轨道索引 `0`）**：
   - 在该片段完成自身调色（`_gradeClipRgba`）与动效/蒙版（`_applyClipMotionMaskRgba`）之后、叠底背景之前，若该片段具有非恒等 `ClipAdjustmentLayerSpec`，调用 `applyClipAdjustmentLayerToRgba8` 对该片段 RGBA 像素施加调节图层曝光效果（与 `ProfessionalWorkbenchController.adjustments` 在单轨下虚拟 `trackIndex: 1` 作用于 V1 一致）。
2. **多轨视频（`videoTracks.length > 1`，按 `order` 从下到上依次为 `0, 1, ..., N-1`）**：
   - 若轨道 `i == 0`（最底可见视频轨）的片段启用了非恒等调节图层，按上述单轨规则作用于轨道 `0` 自身像素。
   - 若轨道 `i > 0`（上层可见视频轨）的片段启用了非恒等调节图层（`spec.enabled == true`）：
     - 严格遵循 `AdjustmentStackResolver`「仅作用于下方视频轨」语义：先将下方已收集的 `0 .. i-1` 层与序列背景合成为当前下部累积帧 `belowRgba`，对该累积帧施加 `applyClipAdjustmentLayerToRgba8`，并以此调节后的累积帧作为后续更上层轨道（`i+1 .. N-1`）的底图；
     - 该调节图层片段自身不以不透明源画面覆盖下方视频轨；若 `spec.isIdentity == true`（例如开启了调节图层但 `lift == 0`），则下部画面保持原样，同样不以源画面遮挡下方轨道。
     - 轨道 `i+1 .. N-1` 位于调节图层之上，不受该调节图层影响。
3. **Fail-Closed 边界守卫**：
   - **非法配置**：解析 `ClipAdjustmentLayerSpec` 抛 `ClipAdjustmentLayerException` 时，映射为 `StudioException('CLIP_ADJUSTMENT_LAYER_INVALID')`。
   - **原生转场**：`_refuseNativeTransitionIfAdjustmentLayer` 检查转场双腿，若任一腿含非恒等调节图层，抛出 `StudioException('CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED')`。
   - **嵌套快照**：`_refuseNestedSnapshotEffects` 扩展检查 `_hasNonIdentityClipAdjustmentLayer`，命中则抛出 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED')`。
   - **音频与字幕**：调节图层绝不进入音频混音器，也绝不改变字幕叠加层（字幕仍在视频合成之后绘制）。

## 5. 平台差异与 UI 诚实边界

| 平台 | 预览行为 | 导出行为 |
| --- | --- | --- |
| 桌面（Linux / macOS / Windows） | `S1NativeCpuFrameSource` 纯 Dart CPU 实算，与桌面导出逐像素一致 | `encodeS1` 复用同一 `S1NativeCpuFrameSource`，冻结快照逐帧一致 |
| Web | 监视器若走纯 Dart CPU 预览可一致求值 | `apps/studio_web/lib/wasm_program_compositor.dart` 检测 `snapshot.clipAdjustmentLayersByClipId`：非法配置抛 `CLIP_ADJUSTMENT_LAYER_INVALID`，存在非恒等调节图层显式抛 `StudioException('CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED')` |
| 移动端（iOS / Android） | 复用纯 Dart 契约，不引入 `dart:io`；本切片不宣称真机验收 | 沿用现有平台导出边界，不宣称真机/商店验收 |

UI 文案同步（保留全部既有 Widget Key）：
- `professional_workbench_panels.dart` 的 `Key('d3-motion-curve-banner')` 更新为：说明 12 项视觉动效曲线、形状蒙版与**调节图层（`color.exposure`）**已接入节目监视器与桌面离线导出，同时明确保留「倒放/定格/保调未接入；转场与 Web 导出含非恒等动效/蒙版/调节图层时显式拒绝」。
- `motion_fx_inspector_panel.dart` 底部诚实提示同步更新为「调节图层（`color.exposure`）已接入节目监视器与桌面导出；未接 GPU、未接 Web 导出，AI 分割未接线」，并同步校准 `motion_fx_inspector_panel_m30_20261226_test.dart` 中的对应横幅断言（仅文案同步，不删减断言）。

## 6. 计划改动文件清单

1. `packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart`（新增）
2. `packages/studio_motion_fx/lib/studio_motion_fx.dart`（导出新模块）
3. `packages/studio_document/lib/program_compositor_contract.dart`（`NormalizedTimelineSnapshot` 新增字段）
4. `packages/studio_document/lib/export_timeline_clone.dart`（透传新字段）
5. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`（单轨/多轨求值与转场/嵌套守卫）
6. `packages/studio_editor_ui/lib/program_compositor_monitor.dart`（预览快照注入）
7. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（导出克隆冻结与快照透传）
8. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（横幅文案同步）
9. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`（检查器诚实文案同步）
10. `apps/studio_web/lib/wasm_program_compositor.dart`（Web 导出 fail-closed 守卫）

## 7. 定向测试计划（4/4 通过后编码并执行）

1. **`packages/studio_motion_fx/test/clip_adjustment_layer_20261231_test.dart`**：
   - T1：`adjustment` 关闭/缺失或 `lift == 0` 为恒等，像素零改写；非法 `adjustment`/非有限 `lift`/未知 `mask` 抛 `CLIP_ADJUSTMENT_LAYER_INVALID`。
   - T2：正负 `exposureStops`（如 `+1.0` / `-1.0`）按 IEC sRGB↔linear 精确改变 RGB 且保持 Alpha 不变。
   - T3：`intensityTrack` 关键帧随 `localTimeSec` 线性/贝塞尔调制曝光强度。
   - T4：`ShapeMask` + `feather` + `maskInvert` 按像素覆盖率局部施加曝光，蒙版外像素保持原值。
2. **`packages/studio_sdk/test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart`**：
   - T5：单轨视频预览帧与 `encodeS1` 导出帧逐像素一致（PEC），且随 `lift` / 蒙版实时变化。
   - T6：三轨视频（V1 底轨、V2 调节图层、V3 上层叠画）验证 V2 仅调节 V1 合成结果、不覆盖 V1 画面、且不影响 V3 像素。
   - T7：原生转场含非恒等调节图层抛 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`；嵌套快照含非恒等调节图层抛 `UNSUPPORTED_EDIT_TECHNIQUE`；非法配置抛 `CLIP_ADJUSTMENT_LAYER_INVALID`。
3. **`packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart`**：
   - T8：面板勾选 `adjustment`、拖动 `lift` 后，监视器预览快照与导出克隆均携带冻结后的 `clipAdjustmentLayersByClipId`；撤销/重做恢复原值。
   - T9：Web 导出守卫在非恒等调节图层下抛出 `CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED`，恒等配置正常放行。
   - T10：回归 `color_wheels_capability_20261228_test.dart`、`group_b_step1_motion_mask_pec_20261228_test.dart`、`motion_fx_inspector_panel_m30_20261226_test.dart` 与 `u3` 守卫，且 `flutter analyze` 0 错误 0 警告。
