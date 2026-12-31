# 组 B #1（PEC）：单层复合片段内部上轨纯调色调节层（R1 纯规划）

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task after prerequisite merge and 4/4 review approval. Steps use checkbox (`- [ ]`) syntax for tracking.

- **状态**：R2 实现与自测完成（R1 `03571c58` 已获 4/4 独立审查通过且依赖 ②-a 已合入 `feat/studio-foundation-20261125`；已完成纯 RED → GREEN 编码、静态分析零问题与 7 文件 159/159 串行回归，待 4/4 独立只读复测）
- **目标分支**：`feat/studio-foundation-20261125`（**不合入 `main`**）
- **规划工作区 / 分支 / 基线**：`/workspace/studio-jiujiu-pec-compound-inner-adjustment-20270101` · `jiujiu/pec-compound-inner-adjustment-20270101` · 基线 `2825854f44f61e9833ae5979599070846d50e9f5`（②-a 代码提交）
- **流程依据**：遵循 `docs/studio/DEVELOPMENT-PROCESS.md` 四步顺序（规划设计 `brainstorming` / `writing-plans` / `using-git-worktrees` → 审核优化 → 编码 → 测试），本提交为纯规划文档，零生产代码改动。
- **简称**：`FS` = `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`；错误 `N` = `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED')`；错误 `T` = `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_TRANSITION_UNSUPPORTED')`；错误 `L` = `StudioException('CLIP_COLOR_GRADE_LUT_INVALID')`；错误 `A` = `StudioException('CLIP_ADJUSTMENT_LAYER_INVALID')`。
- **诚实边界声明**：本规划及后续实现仅覆盖云端 Linux 环境下编码前 RGBA 的确定性静态检查与单元测试口径，**不宣称**物理真机 `libstudio_media.so` / `studio_media.wasm` 像素验收、付费接口、商店发行、六端全量可视化交互测试或 PEC 整体目标已达成。

**Goal:** 在 ②-a 的单层复合片段离屏内部合成累加器之上，开放单层复合片段（`pathClipIds.length == 2`）内部上轨纯调色调节层（支持完整 6 段调色栈三段 LUT / 色轮 / HSL / 曲线与 `color.exposure` 曝光、调节层强度关键帧与片段透明度），覆盖单叶与多叶复合片段、透明与非透明/半透明内部背景、外层调色与离屏组透明度及根上轨调节层叠加，保证桌面/SDK 预览与离线导出编码前 RGBA 0-LSB 逐字节一致，并为 ②-c 递归嵌套复合片段预留统一内层步骤接口。

**Architecture:** 将 ②-a 的 `List<_CompoundLeafPlan> leaves` 泛化为有序内层步骤 `List<_CompoundInnerStep> innerSteps`（`sealed class _CompoundInnerStep`：叶子步骤 `_CompoundInnerLeafStep`、上轨纯调色调节层步骤 `_CompoundInnerAdjustmentStep`，并为 ②-c 预留 `_CompoundInnerNestedStep` 扩展槽）。在 `_admitCompoundGradeTrack` 中按子序列可见视频轨自底向上顺序校验并构建 `innerSteps`，在 sampling 前完成全部轨道位置、无遮罩/无变速/无非恒等变换、有效 LUT 与调节层配置校验；在 `_renderInnerCompositedCompound` 中，以 `innerBackgroundRgba8` 初始化 `inner` 后按 `innerSteps` 顺序执行——遇到叶子步骤执行隔离采样、叶子调色、画布适配、单次叶子透明度与 straight-alpha over；遇到调节层步骤直接在当前 `inner` 上按子序列本地时间 `l1 = u1 - adj.timelineRange.start` 施加两阶段调节层调色并保护 `alpha == 0` 透明留白——全部内层步骤完成后统一施加外层复合片段调色 `G'[compound]`，最后交回主时间线施加单次外层离屏组透明度 `outerOpacityQ16` 与根上轨调节层。

**Tech Stack:** Dart (`packages/studio_sdk`), `TimelineVideoGraph` / `resolveNestedVideoLayersAt` (`packages/studio_document`), `ClipAdjustmentLayerSpec` / `blendClipAdjustmentLayerRgba8` / `applyClipAdjustmentLayerToRgba8` (`packages/studio_motion_fx`), `applyClipColorGradeToRgba8` / `fitProgramRgbaIntoOutput` / `_composeStraightAlphaOverRgba`。

---

## 一、全局总清单保留（只增不丢）

本切片属于 **组 B #1（PEC）** 剩余队列第 ② 项的第二刀（②-b），以下总清单完整保留，本刀不推进也不删除其余各项：

### 组 A（2026-12-18 用户定下的五项）
1. **Undo/Redo 面板会话**（剪映交互对齐与非破坏性撤销/重做闭环）
2. **Agent 时间线路由**（自然语言/Agent 驱动时间线操作与审校）
3. **跨端工程互通与归档**（工程包导入导出、资产重连与跨端一致）
4. **后台任务中心**（本地 AI 后台任务持久化、调度与顶栏进度徽章）
5. **全量测试**（所有功能与 UI 收口后执行）

### 组 B（四项既有主线）
1. **时间线预览与导出一致（PEC）**（本切片推进其中 ②-b）
2. **美术设计与商业化 UI 工作台**（界面视觉语言、预制资源库、多端适配与商业化 UI 风格对齐）
3. **音频 / 字幕 / 跨端三条专项线收口**（A/C/X 专项能力与动态皮肤/多语言收口）
4. **六端全量可视化交互测试**（iOS / Android / Windows / Linux / macOS / Web 各自 ≥10000 条互不相同的可视化交互用例，待其余工作全部完成后再启动；Web 降低优先级但不删除也不标通过）

### 2026-12-31 两项商业化总清单
1. **全站多语言接入**：将 `studio_i18n_a11y` 5 语种（`zh-CN` / `en` / `ja` / `es` / `ar`）与 RTL 逐步接入主工作台及各面板，替代硬编码文案
2. **多皮肤动态令牌**：`darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 四皮肤 + 品牌强调色预设 `iceBlue` / `emerald` / `amber` / `coral`，将 `EditingBayTokens` 静态色值升级为可动态切换的 `ThemeExtension` / `EditingBayPalette` 令牌层

---

## 二、现状核对：已完成 / 已定规则 / 真实缺口与拆分

### 2.1 已完成（不重复列为缺口）
1. **产品快照递归透传已到位**：`packages/studio_editor_ui/lib/reachable_document_clip_ids.dart` 中的 `collectReachableDocumentClipIds` 已从 `rootSequenceId` 递归收集所有可达子序列内片段 ID，产品预览与导出已将子序列内调节层（`clipAdjustmentLayersByClipId`）与调色（`clipColorGradesByClipId`）透传进 `NormalizedTimelineSnapshot`。本切片**无需修改 `studio_editor_ui`**。
2. **根上轨调节层完整调色栈已到位**：`FS:1886-1934`（`_applyUpperAdjustmentLayerStackRgba`）已实现 Stage A（完整 6 段调色栈 `applyClipColorGradeToRgba8` + `blendClipAdjustmentLayerRgba8`）与 Stage B（`exposureStops` `applyClipAdjustmentLayerToRgba8`），并在 `exposureStops != 0` 时自动从 `clipColorGradesByClipId` 剥离重复 `lift`（`FS:752-760`）。
3. **②-a 单层多叶子复合片段调色与离屏内层合成器已完成代码（`2825854f`，待齐 4/4 合入）**：`_renderInnerCompositedCompound`（`FS:2604-2768`）已具备透明/不透明/半透明内部背景初始化、单叶隔离采样、叶子调色、画布适配、单次叶子透明度、straight-alpha over 累加、外层统一调色与离屏组透明度。
4. **文档层进入复合片段与多轨投影已到位**：`CompoundClipManager.stepInEdit`（`studio_nle_ops`）与 `resolveNestedVideoLayersAt`（`packages/studio_document/lib/nest_render_projection.dart`）已按子序列可见视频轨 `(order, id)` 升序投影全部活跃内容层与内部背景层，且 `TimelineVideoGraph` 已过滤 `enabled == false` 片段与 `muted == true` 轨道。

### 2.2 已定规则（直接遵守，不重审）
- 透明留白保护：任何调色或调节层算子都不得污染 `alpha == 0` 的透明像素（`alpha == 0` 像素在算子后必须恢复原始 `(r, g, b, 0)`）；`alpha > 0` 像素的 alpha 通道在调节层作用后保持严格不变。
- 采样前 Fail-Closed：非法调节层配置（`A`）、非法 `.cube` LUT（`L`，即便 `opacity == 0`、`intensity == 0` 或下方全透明）与不支持的编辑技术（`N` / `T`）必须在任何 `previewDocumentAt` / `previewLayerDocumentAt` 调用之前抛出（0 次采样）。
- 严禁打开已关闭项：不开放复合片段变速/倒放/定格（I-007 运行时仍关闭）、不开放调节层遮罩（`adj.masks != null && adj.masks!.entries.isNotEmpty` 仍拒绝 `N`）、不开放源字幕裁切、MP4/预览烧录或默认导出 limiter。
- 严禁将调节层直接挂在复合片段外层节点本身（`clipId == compoundId`）或子序列最底可见视频轨（`visibleTrackIndex == 0`）——两类场景继续保持 `N` 诚实拒绝。

### 2.3 真实缺口与第 ② 项拆分路线
对照 ②-a 代码（`2825854f`），当前存在 4 处精确缺口阻止单层复合片段内部上轨调节层工作：
1. **`FS:2275-2295`（`_refuseCompoundInnerAdjustmentLayers`）** 与 **`FS:2904-2923`（`_refuseNestedSnapshotEffects`）**：无条件拒绝子序列中任意已启用的调节层片段，抛出 `N`。
2. **`FS:2357-2358` 与 `FS:2402-2403`（`_admitCompoundGradeTrack`）**：仅凭 `pathGrade`（叶子/外层有调色）决定是否进入离屏内层合成器；当复合片段内部仅有纯曝光调节层（无 `clipColorGradesByClipId`）或仅有已启用的恒等调节层时，不会触发内层合成器，甚至会把调节层占位片段当作普通媒体叶采样覆盖下方画面。
3. **`FS:56-72` 与 `FS:2604-2768`（`_CompoundGradePlan` / `_renderInnerCompositedCompound`）**：数据结构仅为 `List<_CompoundLeafPlan> leaves`，无法在任意轨道高度穿插「对当前累加画面 `inner` 施加调节层」的步骤。
4. **`FS:2925-2951`（`_clipLocalTimeSec`）**：当前用根时间 `time` 减去片段 `timelineRange.start`，对子序列内部调节层未换算为子序列局部时间 `u1 = compound.sourceRange.start + (t - compound.timelineRange.start)` 再减去 `adjClip.timelineRange.start`，会导致 `compound` 偏移或非零 `sourceRange.start` 时强度关键帧求值错位。

第 ② 项三刀递进路线（剩余拆分清晰可追踪）：
- **②-a（已完成代码 `2825854f`，待齐 4/4 合入）**：单层多叶子复合片段调色与离屏组透明度对齐。
- **②-b（本规划）**：单层复合片段内部上轨纯调色调节层（依赖 ②-a 合入且本规划齐 4/4 后开工）。
- **②-c（下一刀）**：递归嵌套复合片段调色（`pathClipIds.length > 2`，深度 `3..NestResolver.maxDepth`，复用本切片 `sealed class _CompoundInnerStep` 扩展 `_CompoundInnerNestedStep` 递归调用 `_renderInnerCompositedCompound`）。
- **后续 PEC 队列（保持不变）**：③-a 原生 `sm_export` 连续子段解码器复用与 `rasterEffectsFrames`（独立编码中，不与本规划重叠）；③-b 视需要跟进 Web/原生剩余子段收敛；④ 真机 `libstudio_media.so` / `studio_media.wasm` 像素 0-LSB 验收与未开平台端口 I-016–I-020；⑤ 组 A #5 全量测试与组 B #4 六端可视化交互测试。

---

## 三、剪映与 Adobe Premiere Pro 交互与渲染顺序对齐

本切片在产品交互心智模型与像素渲染语义上严格对齐剪映（CapCut）与 Adobe Premiere Pro：

1. **进入复合片段编辑调节层（Step-In Adjustment Layer）**：
   - **剪映**：双击进入「复合片段」内部时间线后，在素材轨上方新增「调节」轨（调节层片段），拉动其起止时间覆盖局部片段，可对该调节层设置亮度/曝光/LUT/色轮/HSL/曲线与不透明度；退出回到主时间线后，该调节层效果被封包在复合片段内部，不会泄漏影响主时间线中复合片段下方的其他轨道。
   - **Premiere Pro**：双击打开嵌套序列（Nested Sequence）Tab，在 V2/V3 放置 Adjustment Layer 并挂接 Lumetri Color 与 Opacity；该 Adjustment Layer 仅作用于嵌套序列内部位于其下方的轨道，切回主序列后被当作单个复合画面参与外层 Lumetri Color、外层 Opacity 与主序列上轨 Adjustment Layer。
2. **调节层只影响其下方轨道（Strict Below-Only Scope）**：
   - 设子序列可见视频轨自底向上为 `T0, T1, T2, T3`：若 `T0` 为叶 `L1`、`T1` 为内部调节层 `Adj1`、`T2` 为画中画叶 `L2`、`T3` 为内部调节层 `Adj2`，则：
     - `Adj1` 仅作用于「内部背景 + `L1`（含 `G'[L1]` 与 `oL1`）」，**绝不影响**位于其上方的 `L2`；
     - `L2` 在自身几何覆盖上施加 `G'[L2]` 与 `oL2` 后，以 straight-alpha over 叠在已被 `Adj1` 调色后的画面之上；
     - `Adj2` 再对「已包含 `Adj1` 与 `L2` 的全部下方合成画面」生效；
     - 退出内层循环后，外层复合片段调色 `G'[compound]` 对整个内部成品生效一次；
     - 主时间线以单次外层离屏组透明度 `outerOpacityQ16` 将复合片段叠入主栈，随后主时间线上轨调节层（若存在）对主栈下方全部轨道（含该复合片段）生效。
3. **单叶与多叶复合片段统一语义**：
   - **单叶 + 内部上轨调节层**（如 `T0: leaf-v1` + `T1: inner-adj`）：无论 `innerBackgroundRGBA` 是透明 `[0,0,0,0]` 还是默认不透明 `[0,0,0,1]` / 彩色背景，无论 `leaf-v1` 或 `nest-1` 自身是否带调色，均进入离屏内层合成器，禁止采样调节层占位媒体。
   - **仅内部背景 + 内部上轨调节层**（当前帧 `u1` 下方叶子处于 gap）：若内部背景不透明/半透明（`alpha > 0`），调节层直接作用于内部背景画布；若内部背景全透明（`[0,0,0,0]`），调节层完成采样前 LUT 校验后保持全透明留白不被污染。
4. **时间范围与有理数帧精确边界**：
   - 内部调节层仅在其子序列时间区间 `[adj.timelineRange.start, adj.timelineRange.start + adj.timelineRange.duration)` 覆盖 `u1` 时生效；`u1` 在区间外（区间前或恰好等于 `end`）时 `TimelineVideoGraph` 不投影该调节层，画面恢复无该调节层结果。
   - 调节层自身关键帧强度（`curve` / `intensityTrack`）按有理数局部时间 `l1 = u1 - adj.timelineRange.start` 换算 `localTimeSec = l1.n / l1.d` 求值，支持 24 fps 与 29.97 fps（`30000/1001`）且不受主时间线 `compound.timelineRange.start` 与 `compound.sourceRange.start` 偏移影响。
5. **启用 / 停用（Enable / Disable）与轨静音（Mute）**：
   - **文档级停用**：将调节层片段 `enabled` 设为 `false` 或将其所在子序列轨道 `muted` 设为 `true` 时，`TimelineVideoGraph` 自动跳过该片段，0 采样、0 调色副作用，画面与删除该调节层逐字节一致（0-LSB）。
   - **调节层开关关闭**：若 `clipAdjustmentLayersByClipId[id]` 中 `adjustment: false`（或条目移除），`extractClipAdjustmentLayersByClipId` 省略该条目，`spec` 为 `null`（按普通叶子或已停用片段处理）。
   - **已启用但参数恒等（Identity）**：若 `adjustment: true` 且 `exposureStops == 0` 且无非恒等调色，仍被识别为调节层步骤（对 `inner` 为 0-LSB 恒等直通），**绝不**把占位片段当作普通媒体叶采样遮挡下方画面。
6. **撤销 / 重做（Undo/Redo）与非破坏性隔离**：
   - 所有隔离采样仍对 `sampleDoc.toJson()` 执行 `_deepCopyJson`，不修改调用方传入的 `ProjectDocument` 或 `liveDocument`。与组 A #1 Undo/Redo 面板会话联动，切换调节层启用状态、修改曝光/LUT/透明度或撤销重做后，同一帧预览与导出 RGBA 100% 确定性 0-LSB 复现。

---

## 四、精确技术设计、像素语义与 Fail-Closed 边界

### 4.1 精确文件边界（零冲突核验）
本切片严格限定在 `packages/studio_sdk`（1 份实现 + 1 份新测试 + 3 份旧测试同步）与本规划文档共 **6 个文件**；**零 `native/studio_media`、零 `apps/studio_web`、零 `packages/studio_editor_ui`、零 `packages/studio_document`、零 `packages/studio_motion_fx`、零 `studio_sdk.dart`、零 `pubspec.yaml`、零 `dart:io`、零 C/FFI 改动**。已核验与 PEC ③-a（`native/studio_media`、`apps/studio_web`）及在途 UI 切片（`A45`、`X46`、`X47`、`M57`、`C46`、`C47`）**零文件重叠**：
- **Modify**: `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`
- **Create**: `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart`
- **Modify（同步 3 处既有旧内部调节层拒绝断言）**:
  - `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`（`:1320-1345` 原 `T5: inner adjustment layer rejected with 0 samples` 改为验证**底轨 `order: 0` 内部调节层**与**带遮罩内部调节层**仍 0-sample 拒绝 `N`）
  - `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart`（`:1239-1275` 保留外层 `nest-1` 与底轨 `leaf-v1` 直接挂调节层拒绝 `N`，原 `vt-child-adj` `order: 1` 用例改为带 `'mask': 'circle'` 的内部调节层拒绝 `N`）
  - `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`（`:1263-1282` 原 `T5: inner adjustment layer rejected ($mode)` 改为带 `'mask': 'circle'` 的内部调节层拒绝 `N`）
- **Create**: `docs/plans/2027-01-01-group-b-pec-compound-clip-inner-adjustment-r1.md`（本规划文档）
- **确认不改动的既有守卫测试**（外层复合片段挂调节层继续拒绝 `N`）：`group_b_pec_adjustment_layer_full_grade_20261231_test.dart:927-1048`、`clip_adjustment_layer_compositor_pec_20261231_test.dart:810-845`、`group_b_i007_step2_nest_render_sdk_20261230_test.dart`。

### 4.2 可扩展数据结构（为 ②-c 递归预留接口）
将 `FS:56-72` 的 `_CompoundLeafPlan` / `_CompoundGradePlan` 升级为封闭联合步骤类型：
```dart
/// Ordered inner step for the offscreen compound compositor (PEC 2-b).
/// Future PEC 2-c extends this sealed hierarchy with a recursive nested step.
sealed class _CompoundInnerStep {
  const _CompoundInnerStep();
}

final class _CompoundInnerLeafStep extends _CompoundInnerStep {
  const _CompoundInnerLeafStep({
    required this.leafId,
    required this.trackId,
    required this.opacityQ16,
  });
  final String leafId;
  final String trackId;
  final int opacityQ16;
}

final class _CompoundInnerAdjustmentStep extends _CompoundInnerStep {
  const _CompoundInnerAdjustmentStep({
    required this.clipId,
    required this.trackId,
    required this.opacityQ16,
    required this.localTime,
    required this.spec,
  });
  final String clipId;
  final String trackId;
  final int opacityQ16;
  final Q localTime;
  final ClipAdjustmentLayerSpec spec;
}

typedef _CompoundGradePlan = ({
  String compoundId,
  String? leafId, // 仅单叶无内部调节层且透明内部背景快路径使用
  List<_CompoundInnerStep> innerSteps,
  List<int>? innerBackgroundRgba8, // 非 null 表示走离屏内部合成器
  int outerOpacityQ16,
  String? childSeqId,
});
```
- **②-c 扩展点说明**：②-c 只需新增 `final class _CompoundInnerNestedStep extends _CompoundInnerStep { final _CompoundGradePlan childPlan; }`，在 `_renderInnerCompositedCompound` 的 `switch (step)` 中增加一个分支递归调用 `_renderInnerCompositedCompound(plan: step.childPlan, ...)` 并施加一次 `step.childPlan.outerOpacityQ16` 后叠入当前 `inner`，无需改动既有叶子与调节层步骤逻辑。

### 4.3 准入规则与 `_refuseNestedSnapshotEffects` 协同
1. **活跃内部调节层判定**（`_compoundHasActiveInnerAdjustment(nested, snapshot)`）：
   - 遍历 `nested` 中非背景层（`!l.isBackground`）；若 `l.pathClipIds.length == 2`，调用 `_clipAdjustmentLayerSpec(l.pathClipIds[1], snapshot)`（畸形配置立即抛 `A`），若 `adj != null && adj.enabled` 则返回 `true`。
2. **入口门控与离屏路径选择**（`_admitCompoundGradeTrack`）：
   - `final pathGrade = _compoundPathHasColorGrade(nested, snapshot);`
   - `final hasInnerAdjustment = _compoundHasActiveInnerAdjustment(nested, snapshot);`
   - `if (!pathGrade && !hasInnerAdjustment && !rootAdjustmentAbove) return null;`
   - `if (hasSnapshotDoc && (pathGrade || hasInnerAdjustment)) throw _nestSnapshotEffectUnsupported;`
   - `final useInnerCompositor = hasInnerAdjustment || (pathGrade && (hasInnerBackground || content.length > 1));`
3. **子序列可见视频轨排序与上轨判定**：
   - 辅助函数 `_visibleChildVideoTrackOrder(Map<String, dynamic> childSeq)` 提取 `kind == 'video'` 且 `muted != true` 的轨道，按 `(order, id)` 升序排序并建立 `Map<String, int> trackIndexById`（与 `nest_render_projection.dart` `_visibleVideoTracksSorted` 完全一致）。
   - 对 `content` 中每一活跃层（按 `TimelineVideoGraph.sampleLayersAt` 返回的自底向上顺序遍历）：
     - 校验 `id` 不重复、位于 `childSeq` 中、`l1 = u1 - clip.timelineRange.start` 在 `[0, duration)` 且与 `layer.leafLocalTime` 一致；
     - 若 `adj != null && adj.enabled`：
       - 查 `trackIndex = trackIndexById[located.trackId]`；若 `trackIndex == null || trackIndex == 0`（底轨，无下方轨道），抛 `N`；
       - 校验无遮罩（`adj.masks != null && adj.masks!.entries.isNotEmpty` 抛 `N`）、无 `motionMask` / `retime`、无非恒等/关键帧 `transform2d`（复用 `_refuseOpaqueInnerOuterTransform(docJson, located.clip, l1)`）、无非 `1x` 线性速度或 `speedCurve`、无除 `opacity` 外的已启用文档效果；
       - 采样前校验有效调色 LUT：`final gradeSpec = _effectiveClipColorGradeSpec(id, snapshot, adjustmentSpec: adj); if (gradeSpec != null && !gradeSpec.isIdentity) applyClipColorGradeToRgba8(Uint8List(4), gradeSpec);`（畸形 LUT 立即抛 `L`，0 采样）；
       - 生成 `_CompoundInnerAdjustmentStep(clipId: id, trackId: located.trackId, opacityQ16: clipOpacityQ16(docJson, located.clip, l1), localTime: l1, spec: adj)`；
     - 否则（普通叶子）：沿用 ②-a 路径效果拒绝（外层 `compoundId` 与所有普通叶子 ID 均不得带启用调节层、动效/蒙版、变速或非 `opacity`/`transform2d` 文档效果）与 `_validateCompoundGradeLut`，生成 `_CompoundInnerLeafStep`。
   - 移除旧的 `_refuseCompoundInnerAdjustmentLayers(childSeq, snapshot)` 全表扫描（已被上述按活跃层精确分流与底轨/遮罩/畸形校验取代；未在当前帧 `u1` 激活、或 `enabled == false` / `muted == true` 的内部调节层不再误杀当前帧）。
4. **`_refuseNestedSnapshotEffects` 精准协同**：
   - 为 `_refuseNestedSnapshotEffects` 增加可选参数 `Set<String> allowedInnerAdjustmentIds = const {}`：仅对 `id` 属于 `allowedInnerAdjustmentIds`（由已通过 `_admitCompoundGradeTrack` 的 `_CompoundGradePlan.innerSteps` 提取）跳过 `_hasNonIdentityClipAdjustmentLayer` 拒绝，其余任何路径上的调节层（包括外层 `compoundId`、深度 > 2 节点、历史引脚快照、未准入路径）以及一切动效/蒙版/变速均继续立即抛出 `N`。
   - 单轨根路径（`FS:333-348`）调整为先调用 `_admitCompoundGradeTrack` 得到 `singleCompoundPlan`，再调用 `_refuseNestedSnapshotEffects(pointLayers, input.snapshot, allowedInnerAdjustmentIds: _admittedInnerAdjustmentIds(singleCompoundPlan))`；多轨根路径（`FS:3105, 3161`）直接复用已预检的 `compoundPlans[trackIndex]` 传入 `allowedInnerAdjustmentIds`。
   - 注意：当 `rootAdjustmentAbove == true` 且 `!pathGrade && !hasInnerAdjustment` 时，`_admitCompoundGradeTrack` 仍返回 `null`（与 ②-a 完全一致）；一旦 `hasInnerAdjustment == true`，无论 `pathGrade` 真假均返回非空 `plan` 且 `innerBackgroundRgba8 != null`。

### 4.4 像素合成数学（`_renderInnerCompositedCompound`）
设输出画布为 `W × H`：
1. **初始化内层累加缓冲 `inner`**：用 `plan.innerBackgroundRgba8!` 填充 `W × H × 4`（透明背景为 `[0, 0, 0, 0]`；默认/彩色/半透明背景为量化后的 `[r, g, b, a]`）。
2. **按 `plan.innerSteps` 自底向上遍历**：
   - **`case _CompoundInnerLeafStep leaf`**：与 ②-a 逐字节一致——深拷贝隔离单叶单轨透明背景 `ProjectDocument` → `previewLayerDocumentAt!` → `_gradeCompoundPathClipRgba(rgba, leaf.leafId, snapshot)` → 画布适配 `fitProgramRgbaIntoOutput(padAlpha: 0)` 并清零 `alpha == 0` RGB → 应用一次 `leaf.opacityQ16`（`((a * oL) + 32768) >> 16`）→ `_composeStraightAlphaOverRgba(inner, x)`。
   - **`case _CompoundInnerAdjustmentStep adjStep`**：**不调用 `previewLayerDocumentAt!`**；直接在当前 `inner` 上执行 `_applyInnerAdjustmentStepRgba`：
     - 计算 `localTimeSec = _secondsFromQ(adjStep.localTime)` 与 `layerOpacity = adjStep.opacityQ16 / 65536.0`；
     - Stage A：若 `gradeSpec = _effectiveClipColorGradeSpec(adjStep.clipId, snapshot, adjustmentSpec: adjStep.spec)` 非空且非恒等，先 `graded = applyClipColorGradeToRgba8(inner, gradeSpec)`，再 `current = blendClipAdjustmentLayerRgba8(baseRgba: inner, targetRgba: graded, width: outputWidth, height: outputHeight, spec: adjStep.spec, localTimeSec: localTimeSec, layerOpacity: layerOpacity)`；
     - Stage B：若 `adjStep.spec.exposureStops.abs() > 1e-9`，执行 `current = applyClipAdjustmentLayerToRgba8(rgba: current, width: outputWidth, height: outputHeight, spec: adjStep.spec, localTimeSec: localTimeSec, layerOpacity: layerOpacity)`；
     - 透明留白保护：逐像素检查原始 `inner[i + 3] == 0` 的位置，恢复原始 `(inner[i], inner[i+1], inner[i+2], 0)`；将结果写回 `inner`。
3. **外层统一调色**：`inner = _gradeCompoundPathClipRgba(inner, plan.compoundId, snapshot)`（仍保护 `alpha == 0`）。
4. **外层离屏组透明度与根上轨调节层**：返回 `inner` 给主时间线单轨/多轨合成器，主栈以 `opacityQ16: plan.outerOpacityQ16` 叠入根背景/下轨一次，其后再由主栈既有逻辑依次施加根上轨调节层。

### 4.5 Fail-Closed 边界总表（采样前抛出，零 `previewDocumentAt` / `previewLayerDocumentAt` 调用）
| 场景 | 异常 | 采样次数 |
| --- | --- | --- |
| 内部调节层位于子序列最底可见视频轨（`visibleTrackIndex == 0`） | `N` (`NEST_SNAPSHOT_EFFECT_UNSUPPORTED`) | `0` |
| 内部调节层携带遮罩（`adj.masks != null && adj.masks!.entries.isNotEmpty`） | `N` | `0` |
| 内部调节层携带 `motionMask`、`retime`、非 `1x` 线性速度、`speedCurve`、非恒等/关键帧 `transform2d` 或非 `opacity` 已启用文档效果 | `N` | `0` |
| 外层复合片段节点本身（`compoundId`）挂载启用调节层 | `N` | `0` |
| 递归深度 `pathClipIds.length > 2`（留待 ②-c） | `N` | `0` |
| 历史引脚快照复合片段（`hasSnapshotDoc == true`）携带内部调节层或路径调色 | `N` | `0` |
| 复合片段（外层或内部）或上方根调节层存在原生转场 | `T` (`NEST_TRANSITION_UNSUPPORTED`) | `0` |
| 内部调节层配置畸形（如非 bool `adjustment`、非法 `lift`/`curve`） | `A` (`CLIP_ADJUSTMENT_LAYER_INVALID`) | `0` |
| 内部调节层携带畸形 `.cube` LUT（即使 `opacity == 0`、`intensity == 0` 或下方全透明） | `L` (`CLIP_COLOR_GRADE_LUT_INVALID`) | `0` |
| 仅提供 `previewDocumentAt` 而未提供 `previewLayerDocumentAt` 且触发内层合成器 | `StudioException('CANVAS_RENDER_POLICY_NOT_IMPLEMENTED')` | `0` |

---

## 五、分步 TDD 实现计划（纯 RED → GREEN，依赖 ②-a 合入且齐 4/4 后执行）

### Global Constraints
- **前置门控**：必须等待 ②-a（`2825854f`）合入 `feat/studio-foundation-20261125` 且本规划获 4/4 独立只读审查通过后，再基于最新主线开分支/rebase 执行本计划；本轮纯规划提交零 `.dart` 改动。
- 严格遵守 `docs/studio/DEVELOPMENT-PROCESS.md`：纯 RED（仅新增测试，不改 `lib/`）→ 实跑确认 RED → 最小 GREEN 实现 → 同步 3 份旧测试断言 → `dart analyze` + 串行回归（`--concurrency=1 --timeout=30s`）。
- 仅修改 §4.1 所列 6 个文件，严禁触碰 `native/studio_media`、`apps/studio_web`、`packages/studio_editor_ui`、`pubspec.yaml` 或引入 `dart:io`。
- 保持诚实边界：不宣称物理真机、付费接口、商店发行、六端全量或 PEC 整体达成。

### Task 1: 编写单层复合片段内部上轨调节层 TDD 测试并验证纯 RED
**Files:**
- Create: `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart`

**Interfaces:**
- Consumes: `S1NativeCpuFrameSource`, `S1ProgramCompositor`, `encodeS1ProgramFrameSequence`, `NormalizedTimelineSnapshot`, `applyClipColorGradeToRgba8`, `blendClipAdjustmentLayerRgba8`, `applyClipAdjustmentLayerToRgba8`, `composeVideoTrackStackLinearLightReference`。
- Produces: T1–T6 确定性 0-LSB 测试套件（覆盖预览与离线导出编码前 RGBA 一致性）。

- [x] **Step 1: 编写 T1–T6 完整测试矩阵**
  - **T1（单叶 + 内部上轨调节层 & 内部背景）**：单叶透明背景 `[0,0,0,0]`、默认不透明黑 `[0,0,0,1]`、彩色不透明与半透明内部背景；覆盖仅 `exposureStops`（无 `clipColorGradesByClipId`）、仅完整调色栈（LUT / 色轮 / HSL / 曲线）、调色栈 + 曝光叠加（验证 `lift` 去重不双算）、已启用恒等调节层（验证不采样占位媒体且 0-LSB 直通）及透明留白 `alpha == 0` 零污染。
  - **T2（多叶 + 穿插调节层只影响下方轨道）**：子序列 4 轨 `T0: leaf-v1` → `T1: inner-adj-1` → `T2: leaf-v2 (PiP transform2d)` → `T3: inner-adj-2`，逐像素比对纯 Dart 参考数学，证明 `inner-adj-1` 仅作用于 `innerBg + leaf-v1` 而不影响 `leaf-v2`，`inner-adj-2` 作用于全部下方画面；同时覆盖下方叶子处于 gap 时调节层作用于不透明背景与透明背景的精确行为。
  - **T3（外层调色 + 离屏组透明度 + 根上轨调节层全栈顺序）**：内叶调色 → 内部调节层（带强度关键帧与片段透明度 `0.5`）→ 外层复合片段调色 → 外层离屏组透明度 `0.5`（防内部重叠穿透）→ 根上轨纯调色调节层；单轨与多轨根序列双形态验证 0-LSB。
  - **T4（时间范围、启用/停用、轨静音与有理时间 24 / 29.97 fps）**：内部调节层仅覆盖局部时间段 `[1, 3)` 时在区间前/内/后（含右开端点 `u1 == 3`）精确切换；`compound.timelineRange.start != 0` 与 `compound.sourceRange.start != 0` 下在 24 fps 与 `30000/1001` fps 验证调节层强度关键帧按 `l1 = u1 - adj.start` 求值；验证 `item.enabled == false`、`track.muted == true` 与 Undo/Redo 状态往返 0-LSB 一致且非破坏性（`doc.toJson()` 前后一致）。
  - **T5（采样前 0-sample Fail-Closed 全矩阵）**：底轨（`visibleTrackIndex == 0`）内部调节层、带遮罩内部调节层、带 `motionMask` / `retime` / 非恒等 `transform2d` / 非 `1x` 速度的内部调节层、外层 `compoundId` 直接挂调节层、历史引脚快照复合片段带内部调节层、畸形调节层配置（`A`）、零透明度/零强度内部调节层畸形 `.cube` LUT（`L`）、缺失 `previewLayerDocumentAt` —— 全部断言抛出精确异常且 `previewDocumentAt` / `previewLayerDocumentAt` 调用次数均为 `0`。
  - **T6（预览与离线导出 0-LSB 逐字节一致）**：对多叶 + 穿插内部调节层 + 外层调色 + 根上轨调节层工程，并行运行 `S1ProgramCompositor.composePixels` 与 `encodeS1ProgramFrameSequence`，断言全帧 `rgba` `orderedEquals` 0-LSB 逐字节一致。
- [x] **Step 2: 纯 RED 验证（未改 `lib/` 前运行）**
  Run: `dart test --concurrency=1 --timeout=30s test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart`
  Expected: FAIL（T1–T4、T6 在 `_refuseNestedSnapshotEffects` / `_refuseCompoundInnerAdjustmentLayers` 抛出 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`）。

### Task 2: 在 `S1NativeCpuFrameSource` 实现有序内层步骤并同步 3 份既有测试
**Files:**
- Modify: `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`
- Modify: `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`
- Modify: `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart`
- Modify: `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`

- [x] **Step 1: 升级数据结构与准入逻辑**
  在 `FS` 引入 `sealed class _CompoundInnerStep`（`_CompoundInnerLeafStep` / `_CompoundInnerAdjustmentStep`），新增 `_compoundHasActiveInnerAdjustment`、`_visibleChildVideoTrackOrder`、`_admittedInnerAdjustmentIds` 与 `_applyInnerAdjustmentStepRgba`，按 §4.3 更新 `_admitCompoundGradeTrack` 与 `_refuseNestedSnapshotEffects`（含单轨与多轨两处调用点）。
- [x] **Step 2: 升级 `_renderInnerCompositedCompound`**
  按 §4.4 遍历 `plan.innerSteps`，对 `_CompoundInnerLeafStep` 复用 ②-a 隔离采样与叠图逻辑，对 `_CompoundInnerAdjustmentStep` 直接就地施加两阶段调节层与 `alpha == 0` 保护。
- [x] **Step 3: 同步 3 份既有测试的旧内部调节层拒绝断言**
  按 §4.1 精确更新 3 处旧断言为底轨/带遮罩内部调节层 0-sample 拒绝 `N`，保持外层与路径其余拒绝用例不变。
- [x] **Step 4: 运行新测试至全绿**
  Run: `dart test --concurrency=1 --timeout=30s test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart`
  Expected: PASS（0 failures）。

### Task 3: 静态检查与复合片段/调节层专项串行回归（Verification Before Completion）
- [x] **Step 1: 静态分析**
  Run:
  ```bash
  dart analyze \
    lib/s1_native_cpu_frame_source.dart \
    test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart \
    test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart \
    test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart \
    test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart
  ```
  Expected: `No issues found!`
- [x] **Step 2: 串行专项回归（7 份测试，`--concurrency=1 --timeout=30s`）**
  Run:
  ```bash
  dart test --concurrency=1 --timeout=30s \
    test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart \
    test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart \
    test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart \
    test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart \
    test/group_b_i007_step2_nest_render_sdk_20261230_test.dart \
    test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart \
    test/preview_export_consistency/group_b_pec_adjustment_layer_full_grade_20261231_test.dart
  ```
  Expected: All tests passed!
- [x] **Step 3: 核验 diff 边界与红线**
  确认仅改动 §4.1 所列 6 个文件，零 `native/studio_media`、零 `apps/studio_web`、零 `studio_editor_ui`、零 `pubspec.yaml`、零 `dart:io`，作者 `Grok Bot <grok-bot@example.invalid>`，不推送不合入 `main`，提请 4/4 独立只读复测。

---

## 六、修改记录

| 版本 | 日期（UTC+8） | 修改内容 | 审核状态 |
| --- | --- | --- | --- |
| R1 | 2027-01-01 | 初稿：基于 ②-a（`2825854f`）起草单层复合片段内部上轨纯调色调节层（②-b）纯规划；明确依赖 ②-a 合入且齐 4/4 后编码；定义 `sealed class _CompoundInnerStep` 可扩展内层步骤结构（预留 ②-c 递归扩展槽）、内部调节层与叶子/内部背景/外层调色/根调节层合成顺序、子序列局部时间 `l1 = u1 - adj.start` 求值、透明留白 `alpha == 0` 保护、剪映/Premiere Pro 交互对齐、采样前 0-sample Fail-Closed 边界、精确 6 文件边界及 3 处旧测试同步清单。 | 待 4/4 独立只读审查 |
| R2 | 2027-01-01 | 完成纯 RED → GREEN TDD 编码与验证：在 `s1_native_cpu_frame_source.dart` 引入 `sealed class _CompoundInnerStep`（`_CompoundInnerLeafStep` / `_CompoundInnerAdjustmentStep`），实现子序列上轨纯调色调节层准入与采样前 0-sample Fail-Closed、`_refuseNestedSnapshotEffects` 已准入 ID 精准协同、按子序列局部时间 `l1 = u1 - adj.start` 求值与 `alpha == 0` 透明留白保护；新增 T1–T6 19 条测试并同步 3 份旧测试中的 3 处旧内部调节层拒绝断言；`dart analyze` 5 文件零问题，7 份串行回归 159/159 全绿。 | 待 4/4 独立只读代码复测 |

---

## 七、纯 RED / GREEN 实测证据（2027-01-01，云端 Linux 编码前 RGBA 口径）

- **纯 RED（未改 `lib/` 前）**：
  - 命令：`timeout 60s dart test --concurrency=1 --timeout=30s test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart`
  - 结果：`exitCode=1`，`+3 -16: Some tests failed.`（T1–T4、T6 及 T5 零透明度非法 LUT / 缺失 `previewLayerDocumentAt` 用例均在 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:2917:11` `_refuseNestedSnapshotEffects` 抛出 `UNSUPPORTED_EDIT_TECHNIQUE at NEST_SNAPSHOT_EFFECT_UNSUPPORTED`，或因恒等调节层未入内层合成器而未隔离采样 `leaf-v1`）。
- **静态分析（GREEN）**：
  - 命令：`timeout 60s dart analyze lib/s1_native_cpu_frame_source.dart test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`
  - 结果：`exitCode=0`，`No issues found!`
- **串行单进程逐文件回归（每文件独立进程 + `timeout 90s` + `--concurrency=1 --timeout=30s`，合计 159/159 全绿）**：
  1. `test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart`：**19/19 All tests passed!**
  2. `test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`：**22/22 All tests passed!**
  3. `test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart`：**40/40 All tests passed!**
  4. `test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`：**67/67 All tests passed!**
  5. `test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`：**3/3 All tests passed!**
  6. `test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart`：**3/3 All tests passed!**
  7. `test/preview_export_consistency/group_b_pec_adjustment_layer_full_grade_20261231_test.dart`：**5/5 All tests passed!**
