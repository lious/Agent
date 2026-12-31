# 组 B #1（PEC）：单层多叶子复合片段调色与离屏组透明度对齐（R1 纯规划）

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task after 4/4 review approval. Steps use checkbox (`- [ ]`) syntax for tracking.

- **状态**：R2 实现与自测完成（已获 4/4 纯规划审查通过并完成纯 RED → GREEN TDD 编码、静态检查与 6 文件串行回归，待 4/4 独立只读复测）
- **目标分支**：`feat/studio-foundation-20261125`（**不合入 `main`**）
- **规划工作区 / 分支 / 基线**：`/workspace/studio-jiujiu-pec-compound-multileaf-20270101` · `jiujiu/pec-compound-multileaf-20270101` · 基线 `1cedcb002174e5116b32d69ea65511b986624cd3`
- **简称**：`FS` = `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`；错误 `N` = `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED')`；错误 `T` = `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_TRANSITION_UNSUPPORTED')`。
- **诚实边界声明**：本规划及后续实现仅覆盖云端 Linux 环境下编码前 RGBA 的确定性静态检查与单元测试口径，**不宣称**物理真机 `libstudio_media.so` / `studio_media.wasm` 像素验收、付费接口、商店发行、六端全量可视化交互测试或 PEC 整体目标已达成。

**Goal:** 在 `S1NativeCpuFrameSource` 中开放单层多叶子复合片段（`pathClipIds.length == 2`、`content.length >= 2`）的逐叶子独立调色、自底向上内部合成、外层统一调色与离屏组透明度，使多轨复合片段在桌面/SDK 预览与离线导出编码前 RGBA 达到 0-LSB 逐字节一致，并为后续内部上轨调节层（②-b）与递归复合片段（②-c）提供可扩展的内层合成器原语。

**Architecture:** 复合并泛化既有单层非透明内部背景复合片段的离屏内层合成路径（`FS:2575-2680`）：对单层多叶子复合片段，按子序列可见视频轨自底向上顺序，通过深拷贝隔离单叶单轨且透明背景的 `ProjectDocument` 逐叶调用 `previewLayerDocumentAt!` 获取纯几何覆盖 RGBA，依次施加叶子调色栈 `G'[leaf_j]`、画布透明留白适配与单次叶子透明度 `oL_j`，以 straight-alpha over 累加到以 `innerBackgroundRgba8`（透明 `[0,0,0,0]`、默认不透明或半透明）初始化的内部画布 `inner`，最后统一施加外层复合片段调色栈 `G'[compound]`，再由主时间线单轨/多轨合成器以离屏组透明度施加一次 `outerOpacityQ16`。

**Tech Stack:** Dart (`packages/studio_sdk`), `TimelineVideoGraph` / `resolveNestedVideoLayersAt` (`packages/studio_document`), `applyClipColorGradeToRgba8` / `fitProgramRgbaIntoOutput` / `_composeStraightAlphaOverRgba`。

---

## 一、全局总清单保留（只增不丢）

本切片属于 **组 B #1（PEC）** 剩余队列第 ② 项的第一刀（②-a），以下总清单完整保留，本刀不推进也不删除其余各项：

### 组 A（2026-12-18 用户定下的五项）
1. **Undo/Redo 面板会话**（剪映交互对齐与非破坏性撤销/重做闭环）
2. **Agent 时间线路由**（自然语言/Agent 驱动时间线操作与审校）
3. **跨端工程互通与归档**（工程包导入导出、资产重连与跨端一致）
4. **后台任务中心**（本地 AI 后台任务持久化、调度与顶栏进度徽章）
5. **全量测试**（所有功能与 UI 收口后执行）

### 组 B（四项既有主线）
1. **时间线预览与导出一致（PEC）**（本切片推进其中 ②-a）
2. **美术设计与商业化 UI 工作台**（界面视觉语言、预制资源库、多端适配与商业化 UI 风格对齐）
3. **音频 / 字幕 / 跨端三条专项线收口**（A/C/X 专项能力与动态皮肤/多语言收口）
4. **六端全量可视化交互测试**（iOS / Android / Windows / Linux / macOS / Web 各自 ≥10000 条互不相同的可视化交互用例，待其余工作全部完成后再启动；Web 降低优先级但不删除也不标通过）

### 2026-12-31 两项商业化总清单
1. **全站多语言接入**：将 `studio_i18n_a11y` 5 语种（`zh-CN` / `en` / `ja` / `es` / `ar`）与 RTL 逐步接入主工作台及各面板，替代硬编码文案
2. **多皮肤动态令牌**：`darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 四皮肤 + 品牌强调色预设 `iceBlue` / `emerald` / `amber` / `coral`，将 `EditingBayTokens` 静态色值升级为可动态切换的 `ThemeExtension` / `EditingBayPalette` 令牌层

---

## 二、现状核对：已完成 / 已定规则 / 真实缺口与拆分

### 2.1 已完成（不重复列为缺口）
1. **产品快照递归透传已到位**：`packages/studio_editor_ui/lib/reachable_document_clip_ids.dart` 中的 `collectReachableDocumentClipIds` 已从 `rootSequenceId` 递归遍历所有 `source.kind == 'sequence'` 且 `source.id` 可达子序列（含循环检测 `doc.nestCycle` 与深度上限 `doc.NestResolver.maxDepth`），产品预览（`program_compositor_monitor.dart`）与产品导出（`professional_workbench_controller.dart`）已自动把多叶子与嵌套子序列内所有片段的调色/调节层/变速/蒙版快照透传进 `NormalizedTimelineSnapshot`。本切片**无需修改 `studio_editor_ui`**。
2. **文档层多叶子嵌套投影已到位**：`packages/studio_document/lib/nest_render_projection.dart:1319-1410` 的 `resolveNestedVideoLayersAt` 已按 `_visibleVideoTracksSorted(childSeq)` 自底向上输出多叶子 `ResolvedNestedVideoLayer`（携带 `pathClipIds`、`leafClipId`、`leafLocalTime`、`transform2d`、`opacityQ16`、`isBackground`、`backgroundRGBA`、`groupStack`），且 `FS` 与 `studio_sdk.dart` 所有 `TimelineVideoGraph` 构造均已开启 `allowOffscreenGroupOpacity: true`。
3. **单叶子复合片段调色（透明 + 默认不透明 + 半透明内部背景）已合入**：`b8ae30d2..cca18f36`（`docs/plans/2026-12-31-group-b-pec-compound-clip-color-grade-r2.md` 与 `docs/plans/2026-12-31-group-b-pec-compound-clip-opaque-inner-bg-grade-r1.md`）已闭合单叶子复合片段全链路调色与根上轨纯调色调节层。
4. **根上轨调节层 Push/Slide/Zoom 几何转场已合入**：`3087fe58`（合入至 `df3e49c3`）。

### 2.2 已定规则（直接遵守，不重审）
- 复合片段调色遵循自内而外（inner-to-outer）叠加顺序，透明像素 `alpha == 0` 保护不被调色/LUT 污染，非法 LUT 即使在全透明帧或零透明度叶子上仍须在采样前抛出 `CLIP_COLOR_GRADE_LUT_INVALID`。
- 覆盖采样（`previewLayerDocumentAt!` -> `studio_sdk.dart:1170-1195`）不向原生层传 `opacityQ16`，由帧源层精确应用一次透明度，杜绝双重透明。
- 严禁打开已关闭项（I-007 复合片段变速/倒放/定格、源字幕裁切、MP4/预览烧录、默认导出 limiter 等）。

### 2.3 真实缺口与第 ② 项拆分路线
当前 `FS:2362` 在 `_admitCompoundGradeTrack` 中无条件拒绝多叶子复合片段：
```dart
final content = nested.where((l) => !l.isBackground).toList();
if (content.length > 1) throw _nestSnapshotEffectUnsupported;
```
这意味着只要创作者把两条及以上视频轨（例如 V1 主画面 + V2 画中画/贴纸/前景叠加）打包为复合片段，无论给内部任一叶子还是给复合片段整体调色，或仅在复合片段上方叠加主时间线调节层，都会在采样前直接抛出 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`。

将 PEC 剩余队列第 ② 项拆为三个可独立验收、零冲突递进的子切片：
- **②-a（本切片）**：**单层多叶子复合片段调色与离屏组透明度对齐**（`pathClipIds.length == 2`、`content.length >= 2`，含透明/默认不透明/半透明内部背景、内部叶子独立 `transform2d`/透明度/调色、外层统一调色与离屏组透明度、根上轨纯调色调节层、单轨/多轨根序列、预览与导出 0-LSB 一致）。
- **②-b（下一刀）**：**单层复合片段内部上轨纯调色调节层**（放行子序列内非底轨调节层，复用 ②-a 的自底向上累加器 `inner` 在对应轨道位置对下方已合成画面施加调节层调色与强度/透明度混合）。
- **②-c（再下一刀）**：**递归嵌套复合片段调色**（放行 `pathClipIds.length > 2`、深度 `3..NestResolver.maxDepth`，将 ②-a/②-b 的单层子序列渲染器泛化为递归 `_renderCompoundSequence`，自内而外逐层合成与调色）。
- **后续 PEC 队列（保持不变）**：③ 原生 `sm_export` 连续子段解码器复用 / `rasterEffectsFrames`（解除 Web 密集线性光栅动画 32/64 子段保护上限）；④ 真机 `libstudio_media.so` / `studio_media.wasm` 像素 0-LSB 验收与平台端口 I-016–I-020；⑤ 组 A #5 全量测试与组 B #4 六端可视化交互测试。

---

## 三、剪映与 Adobe Premiere Pro 交互与渲染顺序对齐

本切片不仅对齐底层像素数学，也在交互心智模型与行为预期上严格对齐剪映（CapCut）与 Adobe Premiere Pro：

1. **进入复合片段内部多轨独立调色（Step-In Grading）**：
   - **剪映**：将 V1 底轨与 V2 画中画/贴纸打组为「复合片段」后，双击进入复合片段内部可分别选中 V1、V2 调节独立亮度/饱和度/HSL/LUT 与位置缩放（画中画）；退出回到主时间线后，再对整个复合片段应用统一风格滤镜或 LUT。
   - **Premiere Pro**：选中多轨素材执行 "Nest..." 生成嵌套序列后，双击打开嵌套序列 Tab 对 V1/V2 各片段单独施加 Lumetri Color，切回主序列后对 Nest 片段整体施加外层 Lumetri Color，并可在主序列上轨继续叠加 Adjustment Layer。
   - **本工程闭环**：文档层 `CompoundClipManager.stepInEdit` 与产品快照层 `collectReachableDocumentClipIds` 已保留各内部叶子片段 ID 与调色参数；本切片打通帧源渲染与离线导出一致性，使上述完整交互在预览与导出中呈现完全一致的画面。
2. **父子调色与合成叠加顺序（严禁交换顺序）**：
   - LUT、HSL、色轮与曲线均为非线性算子，不满足交换律。必须严格按「**各叶子先在自身几何覆盖上独立调色 `G'[L_j]` → 按子序列可见轨自底向上叠到内部背景 `inner` → 对合成为一体的内部画面施加一次外层调色 `G'[compound]` → 主时间线施加外层离屏组透明度 → 主时间线上轨调节层**」执行。
   - 若内部上层叶子为局部画中画（通过自身 `transform2d` 缩放平移后四周透明 `alpha == 0`），其透明区域不被 `G'[L_2]` 污染，叠到下层叶子 `L_1` 上后仅覆盖画中画区域，随后 `G'[compound]` 同时对画中画与背景生效。
3. **离屏组透明度（Offscreen Group Opacity）**：
   - 在剪映与 Premiere Pro 中，将多轨复合片段外层透明度调至 50% 时，整个复合画面作为一个整体半透明淡出，**内部重叠的 V2 画中画不会因为 V1 也半透明而透出底下的 V1 内容**。
   - 本切片先在离屏缓冲 `inner` 上完成所有内部叶子的 straight-alpha over 合成与外层调色，再把单张 `gradedInner` 交给主时间线施加一次 `outerOpacityQ16`，天然实现与剪映 / Premiere Pro 一致的离屏组透明度语义。
4. **撤销 / 重做（Undo/Redo）与非破坏性隔离**：
   - 隔离采样每次均对 `sampleDoc.toJson()` 执行 `_deepCopyJson`，绝不修改调用方传入的 `ProjectDocument` 或 `liveDocument`。配合组 A #1 面板编辑会话的撤销/重做栈，任意回退叶子或外层调色参数后，同一帧预览与导出 RGBA 100% 确定性复现。
5. **面向 ②-b / ②-c 的可扩展结构**：
   - 将 `_CompoundGradePlan` 扩展为携带有序叶子列表 `List<_CompoundLeafPlan> leaves` 与布尔/显式标志 `useInnerCompositor`（透明单叶保留既有零拷贝快路径；非透明内部背景或 `leaves.length > 1` 统一走 `_renderInnerCompositedCompound`）。后续 ②-b 只需把 `leaves` 升级为 `List<_CompoundInnerStep>`（叶子步骤 + 调节层步骤）；②-c 只需将单叶采样步骤泛化为递归子序列渲染调用，架构零推倒重来。

---

## 四、精确技术设计、像素语义与 Fail-Closed 边界

### 4.1 精确文件边界（零冲突核验）
本切片仅涉及 `packages/studio_sdk` 与规划文档，**零 `studio_editor_ui`、零 `studio_document`、零 `studio_sdk.dart`、零 `pubspec.yaml`、零 `dart:io`、零 C/FFI 改动**，与所有在途切片（组 A #4 后台任务持久化、A43/A44 音频、C45 字幕、M55 美术、X45 跨端）**零文件重叠**：
- **Modify**: `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`
- **Create**: `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`
- **Modify (同步既有拒绝断言)**:
  - `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart`（`:1116-1134` 原 `T5: multi-leaf compound rejected` 改为验证多叶子放行或保留其余拒绝用例，具体见 Task 2）
  - `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`（`:1248-1257` 与 `:1365-1376` 原 `T5: multi-leaf rejected` / `second track multi-leaf` 同步更新为验证多叶子放行或替换为递归深度拒绝，具体见 Task 2）
  - `packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`（`:178, :286-320` 原 multi-leaf 拒绝夹具改为递归深度 `pathClipIds.length > 2` 拒绝夹具并保留多叶子放行覆盖）
- **Create**: `docs/plans/2027-01-01-group-b-pec-compound-clip-multileaf-grade-r1.md`（本规划文档）

### 4.2 数据结构与准入规则（`_admitCompoundGradeTrack`）
1. **数据结构**：
   ```dart
   typedef _CompoundLeafPlan = ({
     String leafId,
     String trackId,
     int opacityQ16,
   });

   typedef _CompoundGradePlan = ({
     String compoundId,
     String? leafId, // 仅单叶透明快路径使用
     List<_CompoundLeafPlan> leaves, // 内层合成器有序叶子（自底向上）
     List<int>? innerBackgroundRgba8, // 非 null 表示进入内层合成器（透明背景为 [0,0,0,0]）
     int outerOpacityQ16,
     String? childSeqId,
   });
   ```
2. **准入与路径校验（采样前统一执行，含多轨 `_precheckCompoundGradesMultiTrack`）**：
   - 取消 `if (content.length > 1) throw _nestSnapshotEffectUnsupported;`；
   - 保留 `layer.pathClipIds.length > 2` 拒绝（递归嵌套留待 ②-c）；
   - 背景层仍须 `layer.pathClipIds.length == 1`，内容层每层均须 `layer.pathClipIds.length == 2` 且 `pathClipIds[0] == compoundId`；
   - 收集所有活跃叶子 `leafIds = [for (final l in content) l.pathClipIds[1]]`，若存在重复 `leafId` 则抛 `N`；
   - 非快照文档下，对每个活跃叶子在 `childSeq['tracks']` 中定位 `(leafTrackId, leafClip)`，逐一校验有理时间 `l1 = u1 - leafStart` 满足 `0 <= l1 < l1Dur` 且 `leaf.leafLocalTime == l1`，任一不满足抛 `N`；
   - 保留 `_refuseCompoundInnerAdjustmentLayers(childSeq, snapshot)`（子序列任意启用的内部调节层仍抛 `N`，留待 ②-b）；
   - 对 `pathIds = <String>{compoundId, ...leafIds}` 统一执行 `_refuseCompoundPathUnsupportedEffects`（拒绝任一节点上的非恒等 motion/mask、非恒等 retime/speedCurve/rate!=1、直接挂接的启用调节层）与 `_validateCompoundGradeLut`（非法 LUT 在采样前即抛 `CLIP_COLOR_GRADE_LUT_INVALID`）；
   - 若 `!pathGrade`（仅上方存在根调节层，无复合路径调色）：准入通过后返回 `null`，交由既有 `sampleLayer`（`_composeNestedVideoLayers`）正常多叶合成并由根上轨调节层统一调色；
   - 若 `pathGrade && !hasInnerBackground && content.length <= 1`：继续走既有单叶透明零拷贝快路径（`innerBackgroundRgba8: null`），保持对单叶外层 `transform2d` 的既有兼容；
   - 若 `pathGrade && (hasInnerBackground || content.length > 1)`：进入统一内层合成器路径：
     - 校验 `childSeq != null`、`childSeqId is String`、零 `sourceDocumentJson`；
     - 若 `hasInnerBackground`：校验 `backgrounds.length == 1` 并用 `_quantizeOpaqueInnerBackground` 量化背景；否则 `innerBackgroundRgba8 = const [0, 0, 0, 0]`；
     - 执行 `_refuseOpaqueInnerOuterTransform(docJson, compound, l0)`：外层复合片段自身启用的 `transform2d` 须缺省、禁用或无关键帧且恒等，否则采样前抛 `N`（内部各叶子的 `transform2d` 完整放行）；
     - 逐叶求值 `leafOpacityQ16 = clipOpacityQ16(docJson, leafClip, l1)`，并求值 `outerOpacityQ16 = _outerCompoundOpacityQ16(docJson, compound, l0)`，返回完整 `_CompoundGradePlan`。

### 4.3 像素合成数学（`_renderInnerCompositedCompound`）
设输出尺寸为 `(W, H)`，`expectedBytes = W * H * 4`：
1. **初始化内部画布**：`inner` 填充 `plan.innerBackgroundRgba8!`（若为 `[0,0,0,0]` 则全零透明；否则每像素填充 `[bgR, bgG, bgB, bgA]`）。若 `plan.leaves.isEmpty`（内部空档），跳过全部采样直接进入第 3 步。
2. **自底向上逐叶隔离采样、调色与合成**（按 `plan.leaves` 顺序，`j = 0 .. k-1`）：
   - 深拷贝 `copyJson = _deepCopyJson(sampleDoc.toJson())`；
   - 在 `copyJson['sequences']` 中定位 `id == plan.childSeqId` 的子序列：
     - 置 `rawSeq['backgroundRGBA'] = <num>[0, 0, 0, 0]`；
     - 将 `rawSeq['tracks']` 裁剪为**仅含 `track['id'] == leaf.trackId` 的单条视频轨**，且该轨 `items` 仅保留 **`item['id'] == leaf.leafId` 的单个片段**（保证 `resolveNestedVideoLayersAt` 精确解析出单层 `[leaf]`，不触发多图层预合成）；若未命中则抛 `N`；
   - 调用 `layer = await previewLayerDocumentAt!(ProjectDocument.fromJson(copyJson), time)` 获取该叶子的纯几何覆盖 RGBA `X_j`（已含 `leaf` 自身 `transform2d`、`rasterEffects`、静态图 alpha 与片段蒙版，且不乘 `opacityQ16`）；
   - **叶子调色**：`Y_j = _gradeCompoundPathClipRgba(Uint8List.fromList(layer.rgba), leaf.leafId, snapshot)`（保留 `alpha == 0` 像素不受污染）；
   - **尺寸校验与透明留白适配**：若 `(lw, lh) != (W, H)`，调用 `fitProgramRgbaIntoOutput(..., padAlpha: 0)` 并将 `alpha == 0` 的 RGB 清零；若字节数不符抛 `S5_TRACK_STACK_SIZE_MISMATCH`；
   - **单次叶子透明度**：若 `leaf.opacityQ16 != 65536`，对每像素 alpha 执行 `a' = ((a * leaf.opacityQ16) + 32768) >> 16`；
   - **直通 Alpha 合成**：`_composeStraightAlphaOverRgba(inner, Y_j)`。
3. **外层统一调色**：`gradedInner = _gradeCompoundPathClipRgba(inner, plan.compoundId, snapshot)`（若 `inner` 某像素 `alpha == 0` 则保持透明不被污染）。
4. **主时间线离屏组透明度**：单轨路径经 `_stackOverBackground(..., layers: [(rgba: gradedInner, opacityQ16: plan.outerOpacityQ16)])`，多轨路径加入 `layers.add((rgba: gradedInner, opacityQ16: plan.outerOpacityQ16))`，外层透明度仅施加一次，且在主时间线上轨调节层之前完成。

### 4.4 Fail-Closed 边界总表（采样前抛出，零 `previewLayerDocumentAt!` 调用）
| 场景 | 错误码 / 路径 | 说明 |
| --- | --- | --- |
| 递归嵌套 `pathClipIds.length > 2` | `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` | 留待 ②-c |
| 子序列任意启用内部调节层 | `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` | 留待 ②-b |
| 外层或任一活跃叶子含非恒等 motion/mask、retime/speedCurve/rate!=1、直接挂接调节层 | `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` | 既有红线不变 |
| 外层复合片段自身含非恒等或关键帧 `transform2d`（多叶子或非透明内部背景） | `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` | 内部叶子 `transform2d` 放行 |
| 外层或任一活跃叶子含非法 LUT（含零透明叶子/全透明帧） | `CLIP_COLOR_GRADE_LUT_INVALID` | 采样前预检 |
| 复合片段自身、子序列内或上方根调节层存在转场 | `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_TRANSITION_UNSUPPORTED` | 既有红线不变 |
| 快照子序列（`sourceDocumentJson != null`）含路径调色 | `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` | 既有红线不变 |
| 存在有效复合调色计划但 `previewLayerDocumentAt == null` | `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED` | 既有红线不变 |

---

## 五、分步 TDD 实现计划（纯 RED → GREEN，齐 4/4 后执行）

### Global Constraints
- 严禁修改 `pubspec.yaml`、严禁新增 `dart:io`、严禁修改 `studio_editor_ui` / `studio_document` / `studio_sdk.dart`。
- 用户可见文案及注释中严禁使用禁用后缀文案（不得把「剪映」与「式」拼接成营销词）。
- 严格执行纯 RED → GREEN：先写新测试并在未改 `lib/` 前运行确认失败，再实现最小生产代码至全绿。
- 所有验证命令在 `packages/studio_sdk` 下串行执行（`dart test --concurrency=1` / `dart analyze`）。

### Task 1: 编写多叶子复合片段调色 TDD 测试并验证纯 RED
**Files:**
- Create: `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`

**Interfaces:**
- Consumes: `S1NativeCpuFrameSource`, `ProgramCompositorInput`, `NormalizedTimelineSnapshot`, `applyClipColorGradeToRgba8`, `fitProgramRgbaIntoOutput`。
- Produces: T1–T6 完整测试矩阵（单轨 + 多轨根序列双口径）：
  - **T1（基础 2 叶与 3 叶独立调色 + 外层统一调色，透明与默认不透明 `[0,0,0,1]` / 半透明内部背景）**：验证下叶 `G'[L1]` 与上叶 `G'[L2]`（含局部半透明/画中画覆盖）先按自底向上 straight-alpha over 合成到内部背景，再统一施加 `G'[nest-1]`；反序断言（先外后内或漏掉叶子调色均与输出不等）；验证隔离采样传入的文档每次子序列仅含 1 条目标轨 + 1 个目标片段且 `backgroundRGBA == [0,0,0,0]`，原 `doc.toJson()` 未被修改。
  - **T2（内部叶子独立透明度 + 外层离屏组透明度 + 关键帧时间对齐 24 fps / 29.97 fps）**：验证 `L1(opacity=0.8)` + `L2(opacity=0.5)` 各自仅乘一次，再由外层 `outerOpacity=0.5` 作为整体离屏组淡出（显式断言与「逐叶各乘 `outerOpacity` 后再叠」的结果不等）；验证非零 `timelineRange.start` / `sourceRange.start` 下的精确有理时间对齐。
  - **T3（内部叶子独立 `transform2d` 放行 + 画布尺寸不一致透明留白 + LUT 透明保护）**：验证上叶带画中画 `transform2d` 或较小源尺寸（经 `fitProgramRgbaIntoOutput(..., padAlpha: 0)`）时透明区不被 LUT 污染且正确露出下叶；验证外层非恒等或关键帧 `transform2d` 采样前抛 `N`（0 次采样）。
  - **T4（主时间线根上轨调节层叠加）**：覆盖「多叶子仅根上轨调节层（无路径调色）」与「多叶子路径调色 + 根上轨多层调节层（含强度曲线）」两种路径，单轨与多轨根序列均精确匹配参考像素。
  - **T5（Fail-Closed 采样前守卫，0 次采样）**：递归 3 层 `pathClipIds.length > 2` 抛 `N`；子序列启用内部调节层抛 `N`；任一活跃叶子含非法 LUT（含 `opacity == 0` 叶子）抛 `CLIP_COLOR_GRADE_LUT_INVALID`；任一活跃叶子含 non-identity motion/mask 或 retime 抛 `N`；复合片段上方调节层转场抛 `T`；多轨中第二条轨含非法多叶复合片段时第一条轨亦 0 次采样。
  - **T6（预览 vs 离线导出 0-LSB RGBA 逐字节一致）**：对多叶子透明/不透明/半透明内部背景 + 离屏组透明度 + 根上轨调节层，对比 live 预览与 `fixedProjectJson` 离线导出路径输出的 RGBA 逐字节完全相等。

- [x] **Step 1: 创建测试文件 `group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`**（实现 T1–T6 与本地像素参考函数 `_referenceMultiLeafCompound`）。
- [x] **Step 2: 运行纯 RED 验证**
  Run: `dart test --concurrency=1 test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`
  Expected: FAIL（T1–T4、T6 因 `FS:2362` 抛出 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` 失败，T5 部分通过，进程退出码非 0）。

### Task 2: 实现 `S1NativeCpuFrameSource` 多叶子复合片段内层合成器并同步 3 份既有测试
**Files:**
- Modify: `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`（`_CompoundGradePlan`、`_admitCompoundGradeTrack`、`_renderOpaqueInnerBackgroundCompound` 重构泛化为 `_renderInnerCompositedCompound`、单轨 `:392` 与多轨 `:3302` 调用点）
- Modify: `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart`（`:1116-1134` 原多叶拒绝断言更新为多叶成功断言）
- Modify: `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`（`:1248-1257` 与 `:1365-1376` 原多叶拒绝断言更新为多叶成功 / 第二轨递归拒绝守卫断言）
- Modify: `packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`（`:178, :286-320` 原多叶拒绝夹具改为递归深度 `pathClipIds.length > 2` 拒绝验证）

- [x] **Step 1: 在 `s1_native_cpu_frame_source.dart` 扩展 `_CompoundLeafPlan` / `_CompoundGradePlan` 并更新 `_admitCompoundGradeTrack`**（取消 `content.length > 1` 拒绝，逐叶做时间与路径/特效/LUT 预检，多叶或非透明内部背景统一生成 `innerBackgroundRgba8 != null` 的内层合成计划）。
- [x] **Step 2: 将 `_renderOpaqueInnerBackgroundCompound` 泛化为 `_renderInnerCompositedCompound`**（支持 `0..N` 叶子隔离采样、逐叶 `G'`、透明留白适配、单次叶子透明度、straight-alpha over 累加与外层统一 `G'`）。
- [x] **Step 3: 同步更新 3 份既有测试中的 4 处旧多叶拒绝断言**。
- [x] **Step 4: 运行新测试至全绿**
  Run: `dart test --concurrency=1 test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`
  Expected: PASS（0 failures）。

### Task 3: 全量回归与静态检查（Verification Before Completion）
- [x] **Step 1: 静态分析**
  Run: `dart analyze lib/s1_native_cpu_frame_source.dart test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`
  Expected: `No issues found!`
- [x] **Step 2: 复合片段与 PEC 专项串行回归**
  Run:
  ```bash
  dart test --concurrency=1 \
    test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart \
    test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart \
    test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart \
    test/group_b_i007_step2_nest_render_sdk_20261230_test.dart \
    test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart \
    test/preview_export_consistency/group_b_pec_upper_adjustment_geometric_transitions_20270101_test.dart
  ```
  Expected: All tests passed!
- [x] **Step 3: 核验 diff 边界与红线**
  确认仅改上述 5 个代码/测试文件 + 本规划文档，零 `pubspec.yaml`、零 `dart:io`、零 UI 改动、零禁用后缀文案残留，作者为 `Grok Bot <grok-bot@example.invalid>`，提交后提请 4/4 独立只读复测。

---

## 六、修改记录

| 日期 | 文档 | 节次 | 改前 | 改后 |
| --- | --- | --- | --- | --- |
| 2027-01-01 | `docs/plans/2027-01-01-group-b-pec-compound-clip-multileaf-grade-r1.md` | 全文（R1 初稿） | 无（`FS:2362` 拒绝全部 `content.length > 1` 的多叶子复合片段调色） | 新建组 B #1 PEC ②-a 纯规划 R1：选定单层多叶子复合片段调色与离屏组透明度对齐作为独立可落地切片，明确剪映与 Adobe 交互/渲染顺序对齐、可扩展架构（衔接 ②-b 内部调节层与 ②-c 递归复合片段）、精确 5 文件边界、像素合成数学、Fail-Closed 表、纯 RED→GREEN TDD 矩阵与完整总清单保留 |
| 2027-01-01 | `docs/plans/2027-01-01-group-b-pec-compound-clip-multileaf-grade-r1.md` | 状态、Task 1–3 与第七节（R2 实测闭环） | R1 纯规划（待 4/4 审查） | 获 4/4 审查后完成纯 RED → GREEN TDD 实现：泛化 `_renderInnerCompositedCompound`（含单轨隔离及关联 `effects`/`transitions`/`linkGroups`/`selectionGroups`/`markers` 悬空引用裁剪，保留目标轨完整 `items` 避免 `IMPLICIT_GAP`）、同步 3 份既有测试旧多叶拒绝断言、`dart analyze` 0 issues、6 份 PEC 专项测试串行 141/141 全绿 |

---

## 七、纯 RED / GREEN 实测证据（2027-01-01，云端 Linux 编码前 RGBA 口径）

- **纯 RED（未改 `lib/` 前）**：
  - 命令：`dart test --concurrency=1 --timeout=30s test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`
  - 结果：`exitCode=1`，`+5 -17: Some tests failed.`（T1–T4、T6 及 T5 零透明叶子非法 LUT 用例均在 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:2362:29` 抛出 `UNSUPPORTED_EDIT_TECHNIQUE at NEST_SNAPSHOT_EFFECT_UNSUPPORTED`）。
- **静态分析（GREEN）**：
  - 命令：`dart analyze lib/s1_native_cpu_frame_source.dart test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`
  - 结果：`exitCode=0`，`No issues found!`
- **串行回归（`--concurrency=1 --timeout=30s`，合计 141/141 全绿）**：
  1. `test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`：**22/22 All tests passed!**
  2. `test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart`：**40/40 All tests passed!**
  3. `test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`：**67/67 All tests passed!**
  4. `test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`：**3/3 All tests passed!**
  5. `test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart`：**3/3 All tests passed!**
  6. `test/preview_export_consistency/group_b_pec_upper_adjustment_geometric_transitions_20270101_test.dart`：**6/6 All tests passed!**
