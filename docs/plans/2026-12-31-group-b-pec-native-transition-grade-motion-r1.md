# 组 B #1（PEC）：单轨与底轨原生转场接入片段调色与动效/蒙版（R1）

- 状态：待四方审核（字幕导出、音频、跨端、美术设计 0/4；未齐 4/4 前不编码）
- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 对应双总清单：**组 B 第 1 项（PEC：预览与导出一致性）**；承接 `docs/plans/group-b-step1-pec-color-grading-20261228-r4.md` 与 `docs/plans/group-b-step1-pec-motion-mask-20261228-r3.md` 留下的单轨/底轨原生转场显式拒绝缺口。
- 远端基线：`origin/feat/studio-foundation-20261125` 顶端 `7f884392c79a9aa36d4e1b41e82af86fa4855baa`（含 `preservePitch` R2 实现 `5ba35588`..`1885dfe3` 与台账更新 `5049ec55`..`7f884392`，`main` 仍为 `5b753f0d`）。下文行号均按 `7f884392` 逐行核对。
- 双账号分工与防撞车声明：本切片仅触碰 `studio_sdk`（`s1_native_cpu_frame_source.dart` 及 PEC 单测）与 `studio_editor_ui` 诚实横幅/属性文案（`professional_workbench_panels.dart`、`professional_workbench_controller.dart` 及断言同步），**不触碰**另一 bot 账号认领的 M/X/A/C 剪映深色无障碍 polish 切片、快捷键线、`preview_transform_handle_overlay.dart` 与 `UndoHistoryPanel`。

## 1. 现状与缺口（只读核对）

1. **单轨与多轨底轨原生转场遇调色/动效/蒙版直接拒绝**：
   - `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:309-315`（单轨路径）与 `:2277-2282`（多轨底轨 `trackIndex == 0` 路径）在 `point.secondary != null` 时调用 `_refuseNativeTransitionIfGraded`（`:615-623`，抛 `CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED`）与 `_refuseNativeTransitionIfMotionMasked`（`:650-658`，抛 `CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED`）。
   - 结果：剪辑师在最常见的主视频轨（单轨 V1 或多轨底轨 V1）上为已调色（三段 LUT / 色轮 / HSL / 曲线）或已加 12 项视觉动效曲线/形状蒙版的片段添加任何原生转场（叠化、划像、推动、滑动、浸入颜色、光圈、时钟、亮度划像、缩放），桌面节目监视器与桌面离线导出都会直接报错拒绝。
2. **上轨 9 类纯 Dart 离轨转场合成器已就位且已接入逐腿调色与动效/蒙版**：
   - `s1_native_cpu_frame_source.dart:1180-2276` 对多轨上轨（`trackIndex > 0`）的 9 类原生转场（CrossDissolve `:1284`、Wipe `:1405`、Push `:1528`、Slide `:1650`、DipToColor `:1773`、IrisWipe `:1896`、ClockWipe `:2020`、LumaWipe `:2142`、Zoom `:2265`）均已使用 `projectJsonWithIsolatedTransitionLeg`（`packages/studio_document/lib/s5_upper_dissolve_layer.dart:79`）拆出左右独立单片段文档，经 `coverageSampler = previewIsolatedTransitionLegAt ?? previewLayerDocumentAt` 取样后逐腿执行 `_gradeClipRgba` 与 `_applyClipMotionMaskRgba`，再用 `studio_document` 导出的 9 个纯 Dart `compose*CoverageLayer` 合成。
   - 桌面节目监视器（`packages/studio_sdk/lib/studio_sdk.dart:1281-1315`）与桌面离线导出（`packages/studio_sdk/lib/studio_sdk.dart:6325-6355`）均已共用同一 `S1NativeCpuFrameSource`，且两者都已传入 `previewIsolatedTransitionLegAt`（内含 `_isolatedLegIsDissolveOnly`，`:2968-2998`）与 `previewLayerDocumentAt`。
3. **诚实横幅明确标注了此遗留缺口**：
   - `packages/studio_editor_ui/lib/professional_workbench_panels.dart:741`（`pro-color-pec-honesty`）：「单轨/底轨转场区段若含调色将显式拒绝」。
   - `packages/studio_editor_ui/lib/professional_workbench_panels.dart:683`（`d3-motion-curve-banner`）：「单轨/底轨转场含非恒等动效/蒙版…显式拒绝」。
   - `packages/studio_editor_ui/lib/professional_workbench_controller.dart:2751, 2756`（`motionPropertyStatus`）：「Web 导出与单轨/底轨转场含曲线时显式拒绝」。

## 2. 依赖图与边界（纯 Dart、零 `dart:io`、零 C++）

1. **依赖图零新增**：
   - 不修改任何 `pubspec.yaml`；不新增任何跨包依赖。
   - `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 仅依赖 `dart:typed_data`、`studio_color_hdr`、`studio_motion_fx`、`studio_contracts`、`studio_document`、`studio_interchange`，**保持零 `dart:io`**，Web/WASM 编译与 Chrome Web 测试零受影响。
   - 零原生 C++ `libstudio_media.so` 编译需求，全部逻辑为纯 Dart CPU 求值，可在本机完整单测与桌面/Web 回归验证。
2. **明确不在本切片范围内（保持 fail-closed）**：
   - **调节图层转场**：单轨与多轨仍保留 `_refuseNativeTransitionIfAdjustmentLayer`（`CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`，`:684-696`），因调节图层语义为作用于下方已合成堆栈，跨转场双腿叠加语义留给后续切片。
   - **倒放/定格/保调转场**：视频侧仍保留 `_refuseNativeTransitionIfRetimed`（`:744-753`）与音频侧 `_refuseTransitionProgramAudioClipRetime`（`product_shell_program_audio_evaluator.dart:744-764`），继续抛 `CLIP_RETIME_TRANSITION_UNSUPPORTED`。
   - **嵌套片段快照效果**：仍由 `_refuseNestedSnapshotEffects`（`:307, 1152`）在转场前拒为 `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`。
   - **Web 导出**：`apps/studio_web/lib/wasm_program_compositor.dart` 保持不动，含非恒等片段调色或动效/蒙版时继续显式拒绝（`WEB_WASM_EXPORT_COLOR_GRADE_UNSUPPORTED` / `WEB_WASM_EXPORT_MOTION_MASK_UNSUPPORTED`）。
   - **字幕烧录与节目音频**：字幕烧录位于 `S1ProgramCompositor` 在 `nativeFrameSource` 产出帧之后的叠加阶段，天然叠加在转场调色/动效结果之上；节目音频与 `studio_nle_ops` 零改动。

## 3. 核心设计：统一 9 类转场纯 Dart 离轨合成辅助函数

在 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 内新增两个纯判定辅助与一个统一转场合成方法，供**单轨、多轨底轨与多轨上轨**三处共用（消除上轨 `:1180-2276` 约 1,000 行重复模板代码，同时保证单轨/底轨/上轨逐像素完全同源）：

### 3.1 非恒等判定（先全量解析、防单边掩盖非法配置）

```dart
static bool _transitionHasNonIdentityColorGrade(
  TimelineVideoPoint point,
  NormalizedTimelineSnapshot snapshot,
) {
  final secondary = point.secondary;
  if (secondary == null) return false;
  final left = _hasNonIdentityClipColorGrade(point.clipId, snapshot);
  final right = _hasNonIdentityClipColorGrade(secondary.clipId, snapshot);
  return left || right;
}

static bool _transitionHasNonIdentityMotionMask(
  TimelineVideoPoint point,
  NormalizedTimelineSnapshot snapshot,
) {
  final secondary = point.secondary;
  if (secondary == null) return false;
  final left = _hasNonIdentityClipMotionMask(point.clipId, snapshot);
  final right = _hasNonIdentityClipMotionMask(secondary.clipId, snapshot);
  return left || right;
}
```

- **关键细节**：先分别求值 `left` 与 `right` 再 `||`，避免左腿非恒等短路跳过右腿解析导致右腿损坏 LUT（`CLIP_COLOR_GRADE_LUT_INVALID`）或非法蒙版/曲线（`CLIP_MOTION_MASK_INVALID`）被漏检。

### 3.2 统一离轨转场合成 `_composeIsolatedTransitionCoverageLayer`

- **签名要点**：接收 `singleTrackJson`（单轨传 `docJson`；多轨传 `singleJson`）、`outerDocJson`（固定传 `docJson`，供 `_clipLocalTimeSec` 查询原始时间线起点）、`point`（要求 `point.secondary != null`）、`time`、`width`、`height`、`snapshot`。
- **前置守卫**：
  1. `final coverageSampler = previewIsolatedTransitionLegAt ?? previewLayerDocumentAt;` 若为 `null`，**fail-closed 抛 `StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE')`**（与既有上轨 `:1187` 完全一致，绝不静默退化为未调色/未动效的 `previewDocumentAt`）。
  2. 通过 `projectJsonWithIsolatedTransitionLeg(singleTrackJson, leg: point, time: time)` 与 `projectJsonWithIsolatedTransitionLeg(singleTrackJson, leg: rightPoint, time: time)` 分别构造 `leftDoc` 与 `rightDoc`（`s5_upper_dissolve_layer.dart:79` 仅要求输入为单视频轨文档，天然同时兼容单轨 `docJson` 与多轨 `singleJson`；若柄区不足自动抛 `HANDLE_UNAVAILABLE`）。
- **逐腿取样 + 调色 + 动效/蒙版 + 尺寸适配**（与上轨 `:1204-1283` 逐行等价）：
  1. `leftPreview = await coverageSampler(leftDoc, time)`、`rightPreview = await coverageSampler(rightDoc, time)`；若 `leftPreview.width != rightPreview.width || leftPreview.height != rightPreview.height`，抛 `StudioException('DISSOLVE_SOURCE_MISMATCH')`。
  2. 左腿：`_gradeClipRgba` → `_applyClipMotionMaskRgba` → `_attenuateStraightRgbaAlpha(lMotion.rgba, lMotion.opacityFactor)`。
  3. 右腿：`_gradeClipRgba` → `_applyClipMotionMaskRgba` → `effectiveRightOpacityQ16 = _effectiveOpacityQ16(rightPoint.opacityQ16, rMotion.opacityFactor)`。
  4. 若 `lw != width || lh != height`，双腿均经 `fitProgramRgbaIntoOutput(..., outputWidth: width, outputHeight: height, padAlpha: 0)` 适配至画布尺寸；随后校验 `lw == width && lh == height && rw == width && rh == height && lRgba.length == expectedBytes && rRgba.length == expectedBytes`，否则抛 `S5_TRACK_STACK_SIZE_MISMATCH`。
- **9 类转场分发**：
  1. `isCrossDissolvePoint(point)` → `composeDissolveCoverageLayer`
  2. `isWipeTransitionPoint(point)` → `composeWipeCoverageLayer`
  3. `isPushTransitionPoint(point)` → `composePushCoverageLayer`
  4. `isSlideTransitionPoint(point)` → `composeSlideCoverageLayer`
  5. `isDipToColorTransitionPoint(point)` → `composeDipToColorCoverageLayer`
  6. `isIrisWipeTransitionPoint(point)` → `composeIrisWipeCoverageLayer`
  7. `isClockWipeTransitionPoint(point)` → `composeClockWipeCoverageLayer`
  8. `isLumaWipeTransitionPoint(point)` → `composeLumaWipeCoverageLayer`
  9. `isZoomTransitionPoint(point)` → `composeZoomCoverageLayer`
  - **兜底**：若未来扩展出以上 9 类之外的未识别转场，保留 fail-closed（含调色抛 `CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED`，否则含动效/蒙版抛 `CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED`）。

## 4. 单轨与多轨底轨接入路径（逐行核对）

### 4.1 单轨路径（`s1_native_cpu_frame_source.dart:309-355`）

1. 在 `:309-315` 移除 `_refuseNativeTransitionIfGraded` 与 `_refuseNativeTransitionIfMotionMasked`，保留 `_refuseNativeTransitionIfAdjustmentLayer` 与 `_refuseNativeTransitionIfRetimed`。
2. 在 `:325` 解析 `singleBackground = parseOpaqueSequenceBackgroundRgba(seq['backgroundRGBA'])` 后，立即校验 `if (singleBackground == null) throw const StudioException('TIMELINE_BACKGROUND_UNSUPPORTED');`（确保非法背景在进入离轨转场分支前即拒绝）。
3. 计算：
   ```dart
   final singleTransitionGradedOrMasked =
       !point.isGap &&
       point.secondary != null &&
       !point.isNestedResolved &&
       !point.secondary!.isNestedResolved &&
       (_transitionHasNonIdentityColorGrade(point, input.snapshot) ||
           _transitionHasNonIdentityMotionMask(point, input.snapshot));
   ```
4. 当 `singleTransitionGradedOrMasked == true`：
   - `cw = graph.previewWidth; ch = graph.previewHeight;`
   - `composed = await _composeIsolatedTransitionCoverageLayer(singleTrackJson: docJson, outerDocJson: docJson, point: point, time: time, width: cw, height: ch, snapshot: input.snapshot);`
   - `rgba = await _stackOverBackground(width: cw, height: ch, backgroundRgba8: singleBackground, layers: [(rgba: composed, opacityQ16: point.opacityQ16)]);`
   - 同时正确支持纯黑与非纯黑 `singleBackground`（透明蒙版区域/缩放裁切边缘透出实际序列背景色），不重复叠乘 `point.opacityQ16`。
5. 当 `singleTransitionGradedOrMasked == false`（双腿均为恒等调色且恒等动效/蒙版）：完全沿用原有 `previewDocumentAt(doc, time)` 快路径，零性能回归、零像素漂移。

### 4.2 多轨底轨路径（`s1_native_cpu_frame_source.dart:1175-2285`）

1. 保留 `:1162-1179` 的 `admitMultiTrackLayerTransition`、`_refuseNativeTransitionIfAdjustmentLayer` 与 `_refuseNativeTransitionIfRetimed`。
2. 上轨 9 类转场分支（`:1180-2276`）统一委托给 `_composeIsolatedTransitionCoverageLayer` 并 `layers.add((rgba: composed, opacityQ16: point.opacityQ16)); continue;`。
3. 底轨（`trackIndex == 0`）在 `:2277-2282` 移除 `_refuseNativeTransitionIfGraded` 与 `_refuseNativeTransitionIfMotionMasked`，改为：
   - 若 `point.secondary != null && !point.isNestedResolved && !point.secondary!.isNestedResolved && (_transitionHasNonIdentityColorGrade(point, input.snapshot) || _transitionHasNonIdentityMotionMask(point, input.snapshot))`：
     调用 `_composeIsolatedTransitionCoverageLayer(singleTrackJson: singleJson, outerDocJson: docJson, point: point, time: time, width: width, height: height, snapshot: input.snapshot)`，将 `(rgba: composed, opacityQ16: point.opacityQ16)` 压入 `layers` 并 `continue`，交由底部 `composeCurrentStack(layers)` 在 `stackBackground` 上与上方视频轨一起按线性光 source-over 合成。
   - 若双腿均为恒等，仍沿用原 `sampleLayer(previewDoc, time)` 快路径。

### 4.3 桌面预览与桌面离线导出同源确认

- 桌面节目监视器（`studio_sdk.dart:1281-1315`）与桌面离线导出（`studio_sdk.dart:6325-6355`）均已注入 `previewIsolatedTransitionLegAt`（内部调用 `_isolatedLegIsDissolveOnly(outerJson, isolatedLegDoc, time)`，`:2968-2998` 仅按隔离单轨活动片段 ID 在外层 JSON 中反查是否属于 dissolve 转场，天然兼容单轨与底轨）及 `previewLayerDocumentAt`。
- 因此桌面监视器与桌面离线导出自动 100% 共享本切片代码路径，`studio_sdk.dart` 零改动。

## 5. 守卫矩阵与跨端/音频/字幕边界

| 场景 | 桌面节目监视器 / 桌面离线导出 | Web 导出（`wasm_program_compositor.dart`） | 说明 |
| --- | --- | --- | --- |
| 单轨/底轨原生转场 + 双腿恒等调色与动效 | 通过（沿用原生快路径） | 通过（恒等透传） | 零回归 |
| 单轨/底轨 9 类原生转场 + 任一腿非恒等调色或动效/蒙版（有 `coverageSampler`） | 通过（纯 Dart 离轨逐腿求值 + 对应 `compose*CoverageLayer`） | 显式拒绝 `WEB_WASM_EXPORT_COLOR_GRADE_UNSUPPORTED` / `WEB_WASM_EXPORT_MOTION_MASK_UNSUPPORTED` | 桌面预览与离线导出逐像素同源 |
| 单轨/底轨转场含调色/动效/蒙版但缺少 `coverageSampler` | 显式拒绝 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE` | 同上 | 禁止静默退化 |
| 转场任一腿含非法 LUT 或非法蒙版/曲线 | 显式拒绝 `CLIP_COLOR_GRADE_LUT_INVALID` / `CLIP_MOTION_MASK_INVALID` | 同上 | 左右双腿均解析校验 |
| 任意原生转场含非恒等调节图层 | 显式拒绝 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED` | 拒绝 `WEB_WASM_EXPORT_ADJUSTMENT_LAYER_UNSUPPORTED` | 维持现有边界 |
| 任意原生转场含倒放/定格或变速保调 | 显式拒绝 `CLIP_RETIME_TRANSITION_UNSUPPORTED` | 倒放/定格拒绝 `WEB_WASM_EXPORT_RETIME_UNSUPPORTED` | 维持视频与音频双侧守卫 |
| 嵌套片段携带调色/动效/蒙版 | 显式拒绝 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_SNAPSHOT_EFFECT_UNSUPPORTED`） | 拒绝 `WEB_WASM_EXPORT_NEST_UNSUPPORTED` | 维持现有边界 |
| 字幕烧录 + 单轨/底轨调色/动效转场 | 正常叠加（字幕在 `S1ProgramCompositor` 叠于合成帧之后） | Web 字幕烧录继续拒绝 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` | 零冲突 |

## 6. UI 诚实文案与既有测试断言同步

不改变任何 Widget Key、布局、色板或 `Semantics(liveRegion: true)`，仅同步 3 处已过时的「单轨/底轨转场拒绝」描述：

1. `packages/studio_editor_ui/lib/professional_workbench_panels.dart:741`（`Key('pro-color-pec-honesty')`）：
   - 更新为：`三段 LUT、色轮、HSL 与曲线已接入节目监视器与桌面离线导出（含单轨与多轨原生转场；Web 导出在含非恒等片段调色时显式拒绝；HDR 实屏与硬编资格仍未验证）`
2. `packages/studio_editor_ui/lib/professional_workbench_panels.dart:683`（`Key('d3-motion-curve-banner')`）：
   - 更新为：`12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure）已接入节目监视器与桌面离线导出，视频片段倒放/定格已接入节目监视器与桌面离线导出（画面取样与该片段节目音频：倒放按采样帧倒序，定格静音；链接音频片段需自身开启或保留完整链接组），audio.gainDb 曲线已接入节目音频，恒定速率变速保调已接入该片段节目音频（变速曲线与分段 timeMap 保调显式拒绝；原生转场含非恒等调节图层或已启用倒放/定格，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）`
3. `packages/studio_editor_ui/lib/professional_workbench_controller.dart:2751, 2756`（`motionPropertyStatus`）：
   - `opacity`：`文档通道已接入；本页曲线已接入节目监视器与桌面导出（Web 导出含曲线时显式拒绝）`
   - 其余 11 项视觉属性：`本页曲线已接入节目监视器与桌面导出（Web 导出含曲线时显式拒绝）`
   - `audio.gainDb`（`:2754`）与 `motion-fx-honesty-badge`（`motion_fx_inspector_panel.dart:114`）本就未提及单轨/底轨转场拒绝，保持不变。
4. **必须同步的既有测试断言（共 6 处）**：
   - `packages/studio_sdk/test/preview_export_consistency/clip_color_grade_compositor_pec_20261228_test.dart:591-682`（原 T6 断言 `CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED` → 改为验证缺少 `coverageSampler` 时抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`，提供 `coverageSampler` 后单轨与底轨均正确逐腿调色合成）；
   - `packages/studio_sdk/test/preview_export_consistency/clip_motion_mask_compositor_pec_20261228_test.dart:856-905`（原 T7 断言 `CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED` → 同上同步）；
   - `packages/studio_editor_ui/test/group_b_step1_color_grade_pec_20261228_test.dart:549`（精确匹配 `pro-color-pec-honesty`）；
   - `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart:129`（精确匹配 `d3-motion-curve-banner`）；
   - `packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart:140`（精确匹配 `d3-motion-curve-banner`）；
   - `packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart:188`（精确匹配 `d3-motion-curve-banner`）。

## 7. 验证矩阵（T1–T10）

- **T1（单轨调色 × 转场逐腿正确性）**：单轨 CrossDissolve 中分别验证「仅左腿调色」「仅右腿调色」「双腿不同调色」「双腿恒等」四组像素输出，且与手动逐腿 `applyClipColorGradeToRgba8` 后调用 `composeDissolveCoverageLayer` + `_stackOverBackground` 的期望像素完全一致。
- **T2（单轨动效/蒙版 × 转场逐腿正确性）**：单轨 CrossDissolve 中分别验证「仅左腿圆形蒙版」「仅右腿 2D 平移/透明度曲线」「双腿同时含调色 + 蒙版/透明度曲线」，断言左右腿独立生效且不双重乘算文档透明度。
- **T3（单轨 9 类全转场矩阵）**：单轨分别覆盖 CrossDissolve、Wipe、Push、Slide、DipToColor、IrisWipe、ClockWipe、LumaWipe、Zoom 全部 9 类转场，均携带非恒等调色或动效/蒙版，全部正常出帧且相对未调色/未动效基线产生预期差异。
- **T4（多轨底轨转场 + 上轨叠层合成）**：双视频轨中底轨（`trackIndex == 0`）存在 CrossDissolve / Wipe 且底轨片段含非恒等调色与形状蒙版、上轨含半透明前景，验证底轨转场先逐腿调色/蒙版合成再与上轨按线性光 source-over 正确叠加。
- **T5（单轨非纯黑背景色）**：单轨非纯黑 `backgroundRGBA`（如深蓝）下转场片段含形状蒙版/透明边缘，验证蒙版外透明区域正确透出序列背景色而非黑底。
- **T6（桌面预览与桌面离线导出同源 PEC）**：同一含单轨/底轨调色与蒙版转场的文档与快照，分别经实时 `liveDocument` 预览模式与冻结 `fixedProjectJson` 离线导出模式求值，逐字节完全一致。
- **T7（Fail-closed 守卫全集）**：
  - 缺少 `previewIsolatedTransitionLegAt` 与 `previewLayerDocumentAt` 时抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`；
  - 左腿非恒等 + 右腿损坏 LUT / 非法蒙版时仍抛 `CLIP_COLOR_GRADE_LUT_INVALID` / `CLIP_MOTION_MASK_INVALID`；
  - 单轨与底轨转场含非恒等调节图层继续抛 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`；
  - 单轨与底轨转场含倒放/定格继续抛 `CLIP_RETIME_TRANSITION_UNSUPPORTED`；
  - 嵌套片段含调色/动效继续抛 `UNSUPPORTED_EDIT_TECHNIQUE`。
- **T8（UI 诚实文案与属性状态单测）**：验证 `pro-color-pec-honesty`、`d3-motion-curve-banner`、`d3-motion-property-status-*` 全部 13 项与 `motion-fx-honesty-badge` 渲染及语义正确，无异常。
- **T9（Web 端 Chrome 编译与守卫回归）**：运行 `apps/studio_web` Chrome Web 测试，确认 Web 导出对非恒等调色与动效/蒙版继续 fail-closed 且无 `dart:io` 污染。
- **T10（全量定向回归与静态分析）**：回归 `clip_color_grade_compositor_pec_20261228_test.dart`、`clip_motion_mask_compositor_pec_20261228_test.dart`、`group_b_step1_color_grade_pec_20261228_test.dart`、`group_b_step1_motion_mask_pec_20261228_test.dart`、`group_b_audio_pec_20261228_test.dart`、`group_b_pec_adjustment_layer_20261231_test.dart`、`group_b_pec_reverse_freeze_20261231_test.dart`、`group_b_pec_audio_reverse_freeze_20261231_test.dart`、`group_b_pec_preserve_pitch_20261231_test.dart`、`capability_d3_motion_mask_20261228_test.dart`，并对全部修改文件执行 `flutter analyze` / `dart analyze` 0 问题。

## 8. 预计改动文件清单

1. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`（新增 `_transitionHasNonIdentityColorGrade`、`_transitionHasNonIdentityMotionMask`、`_composeIsolatedTransitionCoverageLayer`；接入单轨与底轨并复用至上轨 9 类转场）
2. `packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_grade_motion_20261231_test.dart`（新增 T1–T7 专项 PEC 单测）
3. `packages/studio_sdk/test/preview_export_consistency/clip_color_grade_compositor_pec_20261228_test.dart`（同步 T6 断言）
4. `packages/studio_sdk/test/preview_export_consistency/clip_motion_mask_compositor_pec_20261228_test.dart`（同步 T7 断言）
5. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（更新 `pro-color-pec-honesty` 与 `d3-motion-curve-banner` 文案）
6. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（更新 `motionPropertyStatus` 文案）
7. `packages/studio_editor_ui/test/group_b_step1_color_grade_pec_20261228_test.dart`（同步 `:549` 断言）
8. `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart`（同步 `:129` 断言）
9. `packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart`（同步 `:140` 断言）
10. `packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart`（同步 `:188` 断言）

## 9. 风险与回退

- **柄区不足风险**：单轨/底轨转场走 `projectJsonWithIsolatedTransitionLeg` 时若转场柄区超界（负源时间）会抛 `HANDLE_UNAVAILABLE`，这与既有上轨及原生转场语义完全一致，属于正确的 fail-closed。
- **上轨重构回归风险**：将上轨 9 类转场同步委托给 `_composeIsolatedTransitionCoverageLayer` 时，须逐一核对每类转场入参（尤其是 `DipToColor` 的 `colorRgb`、`LumaWipe` 的 `matte`、`Zoom` 的 `mode` 与 `rightOpacityQ16` 传递）并跑全既有 `studio_sdk` 多轨转场 PEC 回归集。
- **回退方式**：所有改动集中在 `s1_native_cpu_frame_source.dart` 与 UI 诚实文案，无 schema 或存储格式变更，可按单笔提交无损回退。
