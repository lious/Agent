# 组 B #1（PEC）：调节图层接入完整调色栈（三段 LUT / 色轮 / HSL / 曲线，超越 `color.exposure`）（R2）

- 状态：待四方审核（字幕导出、音频、跨端、美术设计 0/4；未齐 4/4 前不编码）
- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 对应双总清单：**组 B 第 1 项（时间线预览与导出一致 PEC）**，并收口 **D3（调节图层）× D4（片段完整调色栈）** 交叉缺口
- 远端基线：`origin/feat/studio-foundation-20261125` 规划提交 `676449cd`（R1；基线代码 `e057df93`，当前分支顶端已合入至 `56984a6a`，`main` 不合入）
- **R1 → R2 修订对照**：
  1. **修正 §2.2.4 与 §5 Web 预览多轨行为表述**（响应跨端 R1 必改 1）：核对 `s1_native_cpu_frame_source.dart:1401` 实际写法为 `previewLayerDocumentAt ?? previewDocumentAt`，`tryCreateWasmProgramCompositor` 未注入 `previewLayerDocumentAt` 时会回落到 `previewDocumentAt`、不会抛错；`S5_TRACK_STACK_ADAPTER_UNAVAILABLE` 仅在孤立转场腿采样处（`:745-748`）抛出。因此 Web 预览中的多轨上层调节图层会走同一条 S1 路径（`:1597-1616`）并执行完整调色栈（仅下层轨道经 `previewDocumentAt` 预合成到黑底，不宣称等同桌面覆盖采样 PEC；Web 导出仍在 `:307` 抛 `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED`）。
  2. **落盘非阻塞提醒**（响应跨端与字幕导出 R1 提醒）：
     - `_refuseNativeTransitionIfAdjustmentLayer` 采用先分别求值左右腿再 `||` 的非短路写法，避免左腿非恒等短路跳过右腿损坏配置校验；
     - T3 补充蒙版羽化边缘处阶段 A 调色权重与阶段 B 曝光权重的复合预期；
     - T8 明确真实导出快照同时向两张映射写入共享 `lift` 时，Web 导出按先调色（`:243-250`）后调节层（`:267-282`）的先后顺序断言错误码。
- 规范依据：`docs/studio/DEVELOPMENT-PROCESS.md`、`docs/plans/HANDOFF.md`、`docs/plans/2026-12-31-group-b-pec-adjustment-layer-r3.md`、`docs/plans/group-b-step1-pec-color-grading-20261228-r4.md`
- 跨账号分工防重核对：已只读核对 `e057df93` 下的 `docs/plans/HANDOFF.md`「双账号并行分工认领区」与「正在进行的切片认领表」。另一 bot 账号当前推进的是 `UndoHistoryPanel`（`undo_history_panel.dart` / `workbench_session.dart` / `desktop_workbench_shell.dart`）、Agent 时间线标记编辑（`timeline_a2_capabilities.dart` / `agent_approval_diff_card.dart`）、归档去重与目录重连（`streaming_project_archive.dart` / `streaming_archive_panel.dart` / `offline_media_relink_panel.dart`）以及 M/X/A/C 深色无障碍打磨、`preview_transform_handle_overlay.dart` 与快捷键线；本切片仅触及 `studio_motion_fx`、`studio_sdk`、调色/动效检查器文案与对应测试，**与另一账号在研文件零重叠**。

## 1. 背景与已审计缺口（基线 `e057df93`）

1. **当前上层调节图层仅求值 `color.exposure`，忽略自身完整调色栈**：
   - 在 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:1597-1618` 中，多轨上层轨道（`trackIndex > 0`）命中 `adjSpec != null && adjSpec.enabled` 时，会合成下方全部轨道得到 `belowRgba`，然后仅调用 `applyClipAdjustmentLayerToRgba8`（`packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart:319-387`）施加基于 `lift` 的 `color.exposure` 曝光增益，随后直接 `layers..clear()..add(...)` 并 `continue`。
   - 该分支**完全未读取 `snapshot.clipColorGradesByClipId[point.clipId]`**。用户在调色页为上层调节图层片段设置的三段 LUT（`inputLut` / `creativeLut` / `outputLut` 含 `.cube` 文本与强度/旁路）、色轮（`liftR/G/B`、`gamma*`、`gain*`）、HSL（`hue`、`saturation`、`lightness`）与 Luma/RGB 曲线，在节目监视器预览与桌面离线导出中均被静默忽略。
2. **共享 `'lift'` 键存在潜在双重叠加风险**：
   - `packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart:32-39` 的 `clipAdjustmentLayerWhitelistKeys` 与 `packages/studio_color_hdr/lib/src/clip_color_grade.dart:18-51` 的 `clipColorGradeWhitelistKeys` 均包含 `'lift'` 键。
   - 动效页调节图层将 `config['lift']` 解释为 `color.exposure` 曝光档位（`clip_adjustment_layer.dart:159-170`，钳制 `[-4.0, 4.0]`；与 `professional_workbench_controller.dart:2839-2840` 一致），而调色栈将 `config['lift']` 解释为色轮主暗部偏移（`clip_color_grade.dart:190-191, 237, 267-271`，钳制 `[-0.2, 0.2]`）。
   - 若直接在上层调节图层同时执行 `applyClipColorGradeToRgba8` 与 `applyClipAdjustmentLayerToRgba8`，且不对 `'lift'` 去重，会导致同一个 `'lift'` 滑块值被同时作为色轮 Lift 和曝光档位**重复施加两次**；同样，单轨（`:402/:469/:550` + `:431/:497/:585`）与多轨底轨（`:1642` + `:1689`）在同时携带两张映射表时也需统一去重口径。
3. **纯调色调节图层（`adjustment: true`、`lift: 0`、非恒等调色）的原生转场守卫漏网**：
   - `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:1002-1008` 的 `_hasNonIdentityClipAdjustmentLayer` 当前仅检查 `spec != null && !spec.isIdentity`（即 `exposureStops.abs() > 1e-9`）。
   - 当调节图层 `lift == 0` 但配置了非恒等调色（如 `creativeLut: 'warm'` 或 `saturation: 0.0`）时，`_refuseNativeTransitionIfAdjustmentLayer`（`:317`, `:1503`, `:1567`）会放行，导致转场回落去解码调节图层自身的占位视频而非拒绝，违背 fail-closed 约束。
4. **诚实横幅仍标注调节图层仅支持 `color.exposure`**：
   - `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart:113`、`packages/studio_editor_ui/lib/professional_workbench_panels.dart:683` 仍写「调节图层（color.exposure）」；`professional_workbench_panels.dart:741` 未说明调色栈已覆盖上层调节图层。

## 2. 目标、非目标、依赖图与零 `dart:io` 边界

### 2.1 本切片目标

1. **上层调节图层（`trackIndex > 0`）完整调色栈 PEC**：在节目监视器与桌面离线导出共享的 `S1NativeCpuFrameSource` 中，使已启用的上层调节图层对下方已合成帧 `belowRgba` 施加完整 6 段 D4-r2 `ClipColorGradeSpec`（Input LUT → 色轮 → HSL → Luma/RGB 曲线 → Creative LUT → Output LUT），并严格按调节图层自身的形状蒙版（`mask` / `feather` / `maskInvert`，画布归一化坐标）、`curve['opacity']` 强度关键帧与片段原始 `point.opacityQ16 / 65536.0` 混合回 `belowRgba`，同时保留 Alpha 不变。
2. **`lift` / `color.exposure` 明确去重且 100% 兼容既有曝光测试**：当且仅当调节图层仅启用曝光（无非恒等调色）时，继续直走既有 `applyClipAdjustmentLayerToRgba8`，实现 **0-LSB 逐像素向后兼容**；当同时存在 `lift` 曝光与其他调色参数时，明确去重主 `'lift'` 键，绝不双重曝光。
3. **全路径 fail-closed 守卫闭环**：扩展 `_hasNonIdentityClipAdjustmentLayer` 覆盖「`adjustment: true` 且含非恒等调色（即使 `lift == 0`）」的原生转场拒绝（`CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`）与嵌套拒绝（`NEST_SNAPSHOT_EFFECT_UNSUPPORTED`），并校验 Web 导出守卫与无效 `.cube` LUT 拦截（`CLIP_COLOR_GRADE_LUT_INVALID`）。
4. **诚实文案同步**：同步更新 3 处检查器横幅与 5 个既有测试文件中的 8 处精确文案断言，保持全部 Widget Key、`Semantics(liveRegion: true)` 与既有回归子串不变。

### 2.2 明确不做（Non-Goals）

1. 不新增任何 `pubspec.yaml` 依赖，不改动 `NormalizedTimelineSnapshot` 字段结构（复用现有 `clipAdjustmentLayersByClipId` 与 `clipColorGradesByClipId`）。
2. 不开放调节图层上的原生转场（单轨/底轨/上层仍统一抛出 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`）与嵌套快照调节图层（仍抛出 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`）。
3. 不开放 Web 导出对非恒等调色/调节图层的支持（仍 fail-closed 抛出 `CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED` / `CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED`）。
4. **Web 预览诚实边界**：`s1_native_cpu_frame_source.dart:1401` 实际写法为 `previewLayerDocumentAt ?? previewDocumentAt`。`apps/studio_web/lib/wasm_program_compositor.dart:48-73` 的 `tryCreateWasmProgramCompositor` 未注入 `previewLayerDocumentAt`，因此多轨 Web 预览不会在此处抛错，而是回落到 `previewDocumentAt` 并沿同一条 S1 路径（`:1597-1616`）执行调节图层完整调色栈（下层轨道经 `previewDocumentAt` 预合成到黑底，故**不宣称 Web 预览等同桌面覆盖采样 PEC**；Web 导出多轨仍在 `:307` 抛 `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED`）。`S5_TRACK_STACK_ADAPTER_UNAVAILABLE` 严格仅在孤立转场腿采样路径（`:745-748`）抛出；单轨 Web 预览走 `previewDocumentAt` 保持纯 Dart 兼容。
5. 不修改音频管线、字幕烧录管线（`CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` 等零影响）、`studio_nle_ops`、`studio_document` 依赖图或 GPU 管线。

### 2.3 依赖图与零 `dart:io` 边界（已核对 `e057df93` 各 `pubspec.yaml`）

| 包 | 现有依赖（保持零新增） | 本切片角色 | 跨端 / `dart:io` 约束 |
| --- | --- | --- | --- |
| `packages/studio_document` | `studio_contracts`, `studio_interchange`, `json_canonicalizer`, `crypto` | **零改动**（不引入 `studio_motion_fx` / `studio_color_hdr`） | 纯 Dart，零 `dart:io` |
| `packages/studio_motion_fx` | 无外部包依赖（空 `dependencies`） | 新增纯 Dart `blendClipAdjustmentLayerRgba8`（蒙版/强度/不透明度混合器） | 纯 Dart，零 `dart:io` |
| `packages/studio_color_hdr` | `studio_contracts` | **零改动**（复用现有 `ClipColorGradeSpec` 与 `applyClipColorGradeToRgba8`） | 纯 Dart，零 `dart:io` |
| `packages/studio_sdk` | 已同时依赖 `studio_motion_fx` 与 `studio_color_hdr` | 在 `s1_native_cpu_frame_source.dart` 编排两者、`lift` 去重与守卫扩展 | 纯 Dart（本文件零 `dart:io`） |
| `packages/studio_editor_ui` | 已同时依赖 `studio_sdk` / `studio_motion_fx` / `studio_color_hdr` | 仅同步 3 处诚实横幅文案与测试 | Web/桌面兼容 |

## 3. 数据模型、键契约与 `lift` / 曝光去重规则

### 3.1 现有快照通道（零新增字段，预览与导出已同源）

- 节目监视器（`packages/studio_editor_ui/lib/program_compositor_monitor.dart:612-623`）与桌面离线导出（`packages/studio_editor_ui/lib/professional_workbench_controller.dart:1590-1607` + `packages/studio_document/lib/export_timeline_clone.dart:72-86, 183`）均已同时提取并冻结：
  - `clipColorGradesByClipId`（由 `extractClipColorGradesByClipId` 按 `clipColorGradeWhitelistKeys` 提取，含 `inputLut*`、`creativeLut*`、`outputLut*`、`lift`/`liftR/G/B`、`gamma`/`gammaR/G/B`、`gain`/`gainR/G/B`、`hue`、`saturation`、`lightness`、`rgbCurve`、`luma/red/green/blueCurvePoints`）；
  - `clipAdjustmentLayersByClipId`（由 `extractClipAdjustmentLayersByClipId` 按 `clipAdjustmentLayerWhitelistKeys` 提取，含 `adjustment`、`lift`、`curve`、`mask`、`feather`、`maskInvert`）。

### 3.2 `lift` 键去重与优先级契约（杜绝双重曝光）

在 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 中引入统一辅助方法 `_effectiveClipColorGradeSpec(String clipId, NormalizedTimelineSnapshot snapshot, {ClipAdjustmentLayerSpec? adjustmentSpec})`：

1. 读取 `rawGrade = snapshot.clipColorGradesByClipId?[clipId]`；若为 `null` 或空，返回 `null`。
2. 读取 `adj = adjustmentSpec ?? _clipAdjustmentLayerSpec(clipId, snapshot)`。
3. **去重条件**：当 `adj != null && adj.enabled && adj.exposureStops.abs() > 1e-9 && rawGrade.containsKey('lift')` 时：
   - 复制 `rawGrade` 为新 `Map<String, dynamic>` 并仅移除主 `'lift'` 键（`filtered.remove('lift')`）；
   - **保留**全部其余调色键：`liftR` / `liftG` / `liftB`、`gamma` / `gammaR/G/B`、`gain` / `gainR/G/B`、`hue` / `saturation` / `lightness`、全部曲线键与三段 LUT 键；
   - 对 `filtered` 调用 `ClipColorGradeSpec.fromProfessionalClipConfig(filtered)`。
4. **无曝光或非调节图层时**：直接返回 `ClipColorGradeSpec.fromProfessionalClipConfig(rawGrade)`（与现网行为完全一致）。
5. **语义保证**：
   - 既有仅曝光调节图层（`{'adjustment': true, 'lift': 1.0}`，无论 `clipColorGradesByClipId` 是否同步提取了 `'lift': 1.0`）：移除主 `'lift'` 后 `effectiveGradeSpec.isIdentity == true`，完全跳过调色段，仅走 `applyClipAdjustmentLayerToRgba8`，**与既有单测 0-LSB 一致**。
   - 纯调色调节图层（`{'adjustment': true}` + `lift == 0` + 任意 LUT/色轮/HSL/曲线）：`adj.exposureStops == 0.0`，不剥离任何键，完整 6 段调色栈生效。
   - 曝光 + 调色组合调节图层（`{'adjustment': true, 'lift': 0.5, 'creativeLut': 'warm', 'saturation': 0.6, 'liftR': 0.1}`）：主 `'lift'` 由 `color.exposure` 独占执行一次，其余色轮（含 `liftR`）/HSL/曲线/LUT 由调色栈执行一次，**零双重叠加**。

### 3.3 `studio_motion_fx` 纯 Dart 混合器：`blendClipAdjustmentLayerRgba8`

在 `packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart` 新增并从 `packages/studio_motion_fx/lib/studio_motion_fx.dart` 导出：

```dart
Uint8List blendClipAdjustmentLayerRgba8({
  required Uint8List baseRgba,
  required Uint8List targetRgba,
  required int width,
  required int height,
  required ClipAdjustmentLayerSpec spec,
  required double localTimeSec,
  double layerOpacity = 1.0,
})
```

- **输入校验**：`width <= 0 || height <= 0` 返回 `Uint8List.fromList(baseRgba)`；`baseRgba.length != expected || targetRgba.length != expected` 抛 `ArgumentError`。
- **恒等与零权快路径**：`!spec.enabled` 或 `opacity = layerOpacity.isFinite ? layerOpacity.clamp(0.0, 1.0) : 0.0` 满足 `opacity <= 1e-9`，或 `intensity = spec.evaluateIntensity(localTimeSec).clamp(0.0, 1.0)` 满足 `intensity <= 1e-9` 时，返回 `Uint8List.fromList(baseRgba)`。
- **无蒙版快路径（`spec.masks == null`）**：
  - 令 `w = (intensity * opacity).clamp(0.0, 1.0)`。
  - 当 `w >= 1.0 - 1e-9` 时，直接拷贝 `targetRgba` 的 RGB 并保留 `baseRgba` 的 Alpha（零插值舍入误差）。
  - 否则对每像素直通 RGB 执行 `out[c] = (base[c] * (1.0 - w) + target[c] * w).round().clamp(0, 255)`，Alpha `out[idx + 3] = baseRgba[idx + 3]` 严格不变。
- **有蒙版逐像素路径（`spec.masks != null`）**：
  - 与 `applyClipAdjustmentLayerToRgba8`（`:368-385`）完全一致，使用画布归一化坐标 `nx = (px + 0.5) / width`, `ny = (py + 0.5) / height` 采样 `coverage = masks.coverageAt(nx, ny, time: evalTime).clamp(0.0, 1.0)`。
  - 令 `w = (intensity * opacity * coverage).clamp(0.0, 1.0)`；`w <= 1e-9` 保持 `baseRgba`；`w >= 1.0 - 1e-9` 取 `targetRgba` RGB；其余按上述线性插值混合，Alpha 始终保持 `baseRgba[idx + 3]`。

## 4. `S1NativeCpuFrameSource` 精确求值管线

### 4.1 多轨上层轨道（`trackIndex > 0`，`s1_native_cpu_frame_source.dart:1597-1618`）

当 `trackIndex > 0 && point.secondary == null && !point.isNestedResolved` 且 `adjSpec != null && adjSpec.enabled` 时，替换当前仅调 `applyClipAdjustmentLayerToRgba8` 的 `:1602-1616` 为统一辅助 `_applyUpperAdjustmentLayerStackRgba(...)`：

1. **合成下方画面**：`belowRgba = layers.isEmpty ? opaqueProgramBackgroundRgba(width, height, stackBackground) : await composeCurrentStack(layers)`。
2. **解析参数**：`localTimeSec = _clipLocalTimeSec(docJson, point.clipId, time)`，`layerOpacity = point.opacityQ16 / 65536.0`（继续使用原始 `point.opacityQ16`，禁止复用已乘入 `curve['opacity']` 的 `effectiveOpacityQ16`，防止平方衰减）。
3. **阶段 A（完整 6 段调色栈）**：
   - 解析 `gradeSpec = _effectiveClipColorGradeSpec(point.clipId, input.snapshot, adjustmentSpec: adjSpec)`。
   - 若 `gradeSpec != null && !gradeSpec.isIdentity`：
     - **先调用** `gradedRgba = applyClipColorGradeToRgba8(belowRgba, gradeSpec)`（位于 `opacity` / `intensity` 零值判断之前，确保损坏的 `.cube` LUT 即使在 `opacity == 0` 帧也与普通片段一致 fail-closed 抛出 `CLIP_COLOR_GRADE_LUT_INVALID`）；
     - 再调用 `currentRgba = blendClipAdjustmentLayerRgba8(baseRgba: belowRgba, targetRgba: gradedRgba, width: width, height: height, spec: adjSpec, localTimeSec: localTimeSec, layerOpacity: layerOpacity)`。
   - 否则 `currentRgba = belowRgba`。
4. **阶段 B（`color.exposure` 曝光，与既有行为 0-LSB 对齐）**：
   - 若 `adjSpec.exposureStops.abs() > 1e-9`（即 `!adjSpec.isIdentity`）：
     - `currentRgba = applyClipAdjustmentLayerToRgba8(rgba: currentRgba, width: width, height: height, spec: adjSpec, localTimeSec: localTimeSec, layerOpacity: layerOpacity)`。
5. **回写层栈**：`layers..clear()..add((rgba: currentRgba, opacityQ16: 65536))` 并 `continue;`（仍不解码调节图层自身视频帧）。
6. **多调节图层堆叠**：若 V2 与 V3 均为上层调节图层，V2 写回 `layers` 后，V3 在下一轮迭代中经 `composeCurrentStack(layers)` 读入 V2 的输出作为新的 `belowRgba`，自底向上确定性串行叠加。

### 4.2 单轨与多轨底轨（`trackIndex == 0`）

- 单轨（`:402`, `:469`, `:550` 调色；`:431`, `:497`, `:585` 调节图层曝光）与多轨底轨（`:1642` 调色；`:1689` 调节图层曝光）已有自身视频帧，且**已经**在 `_applyClipAdjustmentLayerRgba` 之前执行了 `_gradeClipRgba`。
- 本切片仅将 `_gradeClipRgba`（`:638-646`）内部改为调用 `_effectiveClipColorGradeSpec(clipId, snapshot)`，使单轨/底轨同时携带 `adjustment: true` 与 `lift != 0` 时同样完成主 `'lift'` 去重（不重复施加色轮 Lift + 曝光）；`_applyClipAdjustmentLayerRgba`（`:1024-1044`）继续仅施加 `color.exposure`，**绝不在 `trackIndex == 0` 重复调色两次**。

### 4.3 节目预览与桌面离线导出逐像素一致（PEC）

- 节目监视器（`program_compositor_monitor.dart:612-623`）与桌面离线导出（`professional_workbench_controller.dart:1590-1607` → `export_timeline_clone.dart:72-86, 183`）均经同一 `S1NativeCpuFrameSource` 执行上述纯 Dart CPU 管线；输入帧相同、快照两张表相同、混合与曝光算术完全确定性，保证 **预览帧 == 桌面离线导出帧（逐像素 0 差异）**。

## 5. Fail-Closed 守卫矩阵

| 场景 | 位置 | 行为 / 异常码 | 变更说明 |
| --- | --- | --- | --- |
| 原生转场含调节图层（仅曝光 / 仅调色 `lift==0` / 两者兼有）— 单轨、底轨、上层 9 类转场 | `s1_native_cpu_frame_source.dart:317, 1002-1022, 1503, 1567` | 抛 `StudioException('CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED')` | **扩展 `_hasNonIdentityClipAdjustmentLayer`**：`spec.enabled` 且 `_effectiveClipColorGradeSpec != isIdentity` 时也返回 `true` |
| 嵌套序列快照含调节图层（仅曝光或仅调色） | `s1_native_cpu_frame_source.dart:313, 1235-1256, 1478` | 抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED')` | 已有 `_hasNonIdentityClipColorGrade` 与 `_hasNonIdentityClipAdjustmentLayer` 双检，自动闭环 |
| 调节图层配置损坏（非 bool `adjustment` / 非有限 `lift` / 损坏 `curve` / 未知 `mask` / 非有限 `feather`） | `clip_adjustment_layer.dart:143-289`, `s1_native_cpu_frame_source.dart:997-999` | 抛 `StudioException('CLIP_ADJUSTMENT_LAYER_INVALID')` | 保持不变 |
| 调节图层携带损坏 `.cube` 文本的活跃 LUT | `clip_color_grade.dart:357-365`, `s1_native_cpu_frame_source.dart` 阶段 A | 抛 `StudioException('CLIP_COLOR_GRADE_LUT_INVALID', stage)` | 在 `opacity/intensity == 0` 之前校验，与普通片段一致 |
| Web 导出含非恒等调色（含 `adjustment: true, lift: 0` + 调色） | `apps/studio_web/lib/wasm_program_compositor.dart:243-250` | 抛 `StudioException('CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED')` | 现网已拦截，补单测回归锁定 |
| Web 导出含非恒等曝光调节图层 / 损坏调节图层 | `apps/studio_web/lib/wasm_program_compositor.dart:267-282` | 抛 `CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED` / `CLIP_ADJUSTMENT_LAYER_INVALID` | 保持不变，补单测回归锁定 |
| Web 预览多轨含调节图层 | `apps/studio_web/lib/wasm_program_compositor.dart:48-73` + `s1_native_cpu_frame_source.dart:1401` | 回落 `previewDocumentAt` 执行 S1 调节图层完整调色栈（不抛错）；仅孤立转场腿路径 `:745-748` 抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE` | 诚实表述现状：下层经 `previewDocumentAt` 预合成到黑底，不宣称等同桌面覆盖采样 PEC；Web 导出多轨仍在 `:307` 抛 `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED` |
| 字幕烧录与音频倒放/定格/保调守卫 | `wasm_program_compositor.dart:283-299`, 音频求值器 | 零改动 | `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` / `CLIP_RETIME_*` 零副作用 |

## 6. UI 诚实横幅文案同步与既有测试断言清单

不新增/改动任何 Widget Key、控件层级或布局；完整保留 `motion-fx-honesty-badge` 外层 `Semantics(liveRegion: true)`（`motion_fx_inspector_panel.dart:97-100`）、`d3-motion-curve-banner` 两条核心回归子串（`12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出` 与 `audio.gainDb 曲线已接入节目音频`）及 `motionPropertyStatus`（`capability_d3_motion_mask_20261228_test.dart:126` 零改动）。

### 6.1 3 处 UI 文案同步（精确行号）

1. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart:113`（`Key('motion-fx-honesty-badge')`）：
   - 现文：`纯 Dart CPU 求值：12 项视觉动效曲线、形状蒙版与调节图层（color.exposure）已接入节目监视器与桌面导出；视频片段倒放/定格已接入节目监视器与桌面导出（画面与该片段节目音频：倒放按采样帧倒序，定格静音；恒定速率变速保调已接入该片段节目音频）；未接 GPU、未接 Web 导出，AI 分割未接线。`
   - 改文：仅将 `调节图层（color.exposure）` 替换为 `调节图层（color.exposure 与完整调色栈）`，其余字句完全不变。
2. `packages/studio_editor_ui/lib/professional_workbench_panels.dart:683`（`Key('d3-motion-curve-banner')`）：
   - 现文：`12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure）已接入节目监视器与桌面离线导出，视频片段倒放/定格已接入节目监视器与桌面离线导出（画面取样与该片段节目音频：倒放按采样帧倒序，定格静音；链接音频片段需自身开启或保留完整链接组），audio.gainDb 曲线已接入节目音频，恒定速率变速保调已接入该片段节目音频（变速曲线与分段 timeMap 保调显式拒绝；原生转场含非恒等调节图层或已启用倒放/定格，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）`
   - 改文：仅将 `调节图层（color.exposure）已接入节目监视器与桌面离线导出` 替换为 `调节图层（color.exposure 与完整调色栈：三段 LUT/色轮/HSL/曲线）已接入节目监视器与桌面离线导出`，其余字句（含两条核心回归子串与转场/Web 拒绝说明）完全不变。
3. `packages/studio_editor_ui/lib/professional_workbench_panels.dart:741`（`Key('pro-color-pec-honesty')`）：
   - 现文：`三段 LUT、色轮、HSL 与曲线已接入节目监视器与桌面离线导出（含单轨与多轨原生转场；Web 导出在含非恒等片段调色时显式拒绝；HDR 实屏与硬编资格仍未验证）`
   - 改文：`三段 LUT、色轮、HSL 与曲线已接入节目监视器与桌面离线导出（含单轨与多轨原生转场及上层调节图层；Web 导出在含非恒等片段调色时显式拒绝；HDR 实屏与硬编资格仍未验证）`

### 6.2 须同步更新的 5 个既有 UI 测试文件（8 处精确整串断言）

1. `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart:129, 137`（`d3-motion-curve-banner`、`motion-fx-honesty-badge`）
2. `packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart:188, 194`（`d3-motion-curve-banner`、`motion-fx-honesty-badge`）
3. `packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart:140, 148`（`d3-motion-curve-banner`、`motion-fx-honesty-badge`）
4. `packages/studio_editor_ui/test/motion_fx_inspector_panel_m30_20261226_test.dart:83`（`motion-fx-honesty-badge`）
5. `packages/studio_editor_ui/test/group_b_step1_color_grade_pec_20261228_test.dart:549`（`pro-color-pec-honesty`）

注：`group_b_audio_pec_20261228_test.dart:346-347`、`group_b_step1_motion_mask_pec_20261228_test.dart:560-564`、`group_b_pec_preserve_pitch_20261231_test.dart:180-187` 与 `capability_d3_motion_mask_20261228_test.dart:126` 均采用 `find.textContaining` 断言保留子串，无需修改且继续全绿。

## 7. 验证矩阵（T1–T10）

| 编号 | 包 / 目标文件 | 验证内容 |
| --- | --- | --- |
| T1 | `packages/studio_motion_fx/test/clip_adjustment_layer_20261231_test.dart`（扩充） | `blendClipAdjustmentLayerRgba8` 纯 Dart 单测：无蒙版 `opacity == 0/0.5/1.0`、`intensityTrack` 关键帧、画布归一化形状蒙版（`rectangle`/`ellipse` + `feather` + `maskInvert`）、Alpha 严格不变、非法长度抛 `ArgumentError` |
| T2 | `packages/studio_sdk/test/preview_export_consistency/group_b_pec_adjustment_layer_full_grade_20261231_test.dart`（新建） | 多轨上层调节图层（`trackIndex > 0`, `lift == 0`）完整 6 段调色栈（Input/Creative/Output LUT 含自定义 `.cube`、色轮 `gamma`/`gain`/`liftR`、HSL `saturation: 0`、Luma/RGB 曲线）对下方合成帧 `belowRgba` 的逐像素精确断言，并与直接调用 `applyClipColorGradeToRgba8` 对齐 |
| T3 | 同上（新建） | 上层调节图层完整调色栈 + 形状蒙版（`mask` / `feather` / `maskInvert`）+ `curve['opacity']` 强度关键帧 + 片段 `point.opacityQ16`（`0`、`32768`、`65536`）混合与 Alpha 保持验证，确认蒙版外像素严格等于下方未调色 `belowRgba`，并在蒙版羽化边缘像素验证阶段 A 调色权重（`blendClipAdjustmentLayerRgba8`）与阶段 B 曝光权重（`applyClipAdjustmentLayerToRgba8`）依次复合的像素预期 |
| T4 | 同上（新建） | `lift` 去重与曝光+调色组合：`adjustment: true, lift: 1.0` 在 `clipColorGradesByClipId` 同步携带 `'lift': 1.0` 时与仅曝光参考值 **0-LSB 一致**（无双重叠加）；同时携带 `lift: 0.5` + `creativeLut: 'warm'` + `liftR: 0.1` 时主 `lift` 仅走曝光、其余调色正常生效；单轨/底轨（`trackIndex == 0`）同步验证不双重施加 `lift` 且不重复调色 |
| T5 | 同上（新建） | 多上层调节图层堆叠（V1 视频 + V2 去饱和调节图层 + V3 暖色 LUT 调节图层）确定性串行叠加，以及**节目监视器路径 vs 桌面离线导出克隆路径（`export_timeline_clone`）逐像素 0 差异 PEC** |
| T6 | 同上（新建） | Fail-closed 守卫全集：纯调色调节图层（`adjustment: true, lift: 0, creativeLut: 'warm'`）在单轨/底轨/上层原生转场均抛 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`；嵌套快照抛 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`；损坏 `.cube`（即使 `opacity == 0`）抛 `CLIP_COLOR_GRADE_LUT_INVALID`；损坏调节配置抛 `CLIP_ADJUSTMENT_LAYER_INVALID` |
| T7 | `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart`（扩充） | `ProfessionalWorkbenchController` / 导出快照同时携带 `clipAdjustmentLayersByClipId` 与 `clipColorGradesByClipId`（含 LUT/HSL/曲线）验证；3 处诚实横幅精确文案、`Key` 与外层 `Semantics(liveRegion: true)` 验证；390×844 与 1280×800 视口零溢出 |
| T8 | `apps/studio_web/test/clip_adjustment_layer_web_export_guard_20261231_test.dart`（扩充） | Chrome（`flutter test --platform chrome`）验证 Web 导出：按实际先后顺序（先调色 `:243-250`、后调节层 `:267-282`），`adjustment: true, lift: 0` + 非恒等调色（以及两张映射同时携带共享 `lift`）时抛 `CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED`，仅调节层映射含非恒等曝光时抛 `CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED`，纯恒等调节图层放行不误杀，且 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` 不受影响 |
| T9 | 既有全量回归 | `packages/studio_motion_fx/test/clip_adjustment_layer_20261231_test.dart`、`packages/studio_sdk/test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart`、`group_b_pec_native_transition_grade_motion_20261231_test.dart`、全部 5 个同步 UI 测试、`group_b_audio_pec_20261228_test.dart`、`group_b_step1_motion_mask_pec_20261228_test.dart`、`group_b_pec_preserve_pitch_20261231_test.dart`、`capability_d3_motion_mask_20261228_test.dart`、以及 `u3` 守卫（`LD_LIBRARY_PATH=/tmp/sqlite-3541-step5`）全绿 |
| T10 | 静态分析 | `flutter analyze` 对本切片全部触及包与测试文件 0 error / 0 新增 warning |

## 8. 完整文件变更清单（批准后实施）

### 8.1 实现文件（5 个，零 `pubspec.yaml` 改动，零 `dart:io`）

1. `packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart`（新增纯 Dart `blendClipAdjustmentLayerRgba8`）
2. `packages/studio_motion_fx/lib/studio_motion_fx.dart`（确认导出 `blendClipAdjustmentLayerRgba8`，如已通过 `clip_adjustment_layer.dart` 整文件导出则仅核验）
3. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`（导入 `blendClipAdjustmentLayerRgba8`；新增 `_effectiveClipColorGradeSpec` 主 `'lift'` 去重；扩展 `_hasNonIdentityClipAdjustmentLayer`；上层调节图层接入 `_applyUpperAdjustmentLayerStackRgba`；`_gradeClipRgba` 复用去重助手）
4. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`（`:113` 同步诚实横幅文案）
5. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（`:683` 与 `:741` 同步两处诚实横幅文案）

### 8.2 测试文件（1 个新建 + 7 个扩充/同步）

1. `packages/studio_sdk/test/preview_export_consistency/group_b_pec_adjustment_layer_full_grade_20261231_test.dart`（新建，覆盖 T2–T6）
2. `packages/studio_motion_fx/test/clip_adjustment_layer_20261231_test.dart`（扩充 T1）
3. `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart`（同步 `:129, 137` 并扩充 T7）
4. `packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart`（同步 `:188, 194`）
5. `packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart`（同步 `:140, 148`）
6. `packages/studio_editor_ui/test/motion_fx_inspector_panel_m30_20261226_test.dart`（同步 `:83`）
7. `packages/studio_editor_ui/test/group_b_step1_color_grade_pec_20261228_test.dart`（同步 `:549`）
8. `apps/studio_web/test/clip_adjustment_layer_web_export_guard_20261231_test.dart`（扩充 T8）

## 9. 风险与回滚

1. **混合空间说明**：`blendClipAdjustmentLayerRgba8` 在直通 sRGB RGBA8 字节空间按 `weight = intensity * opacity * coverage` 线性混合 `baseRgba` 与 `gradedRgba`，与 `applyClipColorGradeToRgba8` 的直通 RGBA8 约定一致，且预览与桌面离线导出共享同一纯 Dart 实现，确保 0-LSB PEC；不引入额外内存或线性光转换偏差。
2. **`lift` 语义边界**：当调节图层同时开启 `lift != 0` 时，主 `'lift'` 仍由既有 `color.exposure` 承担（避免破坏既有曝光滑块与测试），用户仍可通过 `liftR/G/B`、`gamma*`、`gain*`、HSL、曲线与三段 LUT 完整控制调节图层调色；若未来新增独立 `exposure` 键，可在保持向后兼容的前提下平滑迁移。
3. **回滚方案**：本切片完全集中于纯 Dart 帧源求值与 3 处文案，不改文档 Schema、不改依赖图、不改原生 C++ 代码；若需回滚，直接 `git revert` 对应实现与测试提交即可完整恢复至 `e057df93`。
