# 组 B #1（PEC）切片 ②-c：递归嵌套复合片段调色与内部调节层 — 纯规划与实现方案（R1）

> **遵循流程**：严格遵守 `docs/studio/DEVELOPMENT-PROCESS.md` 四步规范（规划设计 → 4/4 审核优化 → 编码 → 测试），本次纯规划阶段已加载并遵循 Superpowers `brainstorming`、`writing-plans`、`using-git-worktrees`。本提交为 **R1 纯规划文档（0 生产代码改动）**；须经字幕导出、音频、跨端、美术设计 **4/4 独立只读审查同意**后，方可按纯 RED → GREEN TDD 进入编码。
> **前置认领核对**：已核对 `/workspace/agent-foundation-20261125/docs/plans/HANDOFF.md`（第 251 行），确认 `组 B #1 PEC ②-c：递归嵌套复合片段调色与调节层（纯规划 R1）` 已由 `@啾啾` 认领；与并行在途的 **PEC ③-b**（`apps/studio_web`）及 **Slice A46 / C47 / M59**（`packages/studio_editor_ui`）严格 **0 文件冲突**。
> **诚实口径声明**：本规划及后续实施仅覆盖云端 Linux 编码前 RGBA 静态分析与串行 Dart 单元测试口径；**不宣称**物理真机验收、桌面 `libstudio_media.so` / 真实 `studio_media.wasm` 最终链接产物像素 0-LSB、付费接口、模型权重下载、商店发行、六端全量可视化交互测试通过、I-023 关闭、默认导出启用 limiter、直接 RTC 可用、任意 ASS 无损往返，或 **PEC 整体达成**。

**Goal**：在已合入的 PEC ②-b（单层复合片段内部上轨纯调色调节层，`1cede131`）所预留的 `sealed class _CompoundInnerStep` 架构之上，打通递归嵌套复合片段（`pathClipIds.length > 2`，覆盖深度 `3..NestResolver.maxDepth`，即深度 3 至 8）的端到端预览与导出 0-LSB 一致调色与各层内部上轨纯调色调节层合成，保持循环/超深度拒绝与采样前 Fail-Closed（0 samples）。

**Architecture**：在 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 中为 `sealed class _CompoundInnerStep` 补齐递归子复合节点 `_CompoundInnerNestedStep`，将单层 `_admitCompoundGradeTrack` 与 `_renderInnerCompositedCompound` 演进为后序递归离屏合成树（每层独立初始化背景画布、自底向上合成叶子/内部调节层/子复合节点、单次应用该层复合片段调色、并向父画布单次应用该层组透明度），所有叶子采样沿完整祖先容器路径做纯只读单轨单叶隔离，且预览态与导出态共用同一套纯 CPU 定点执行链。

**Tech Stack**：Dart（`packages/studio_sdk`、`packages/studio_document`、`packages/studio_color_hdr`、`packages/studio_motion_fx`、`packages/studio_contracts`），纯 CPU RGBA8 定点合成（无 `dart:io` 生产依赖、无原生 C++ / Web / UI 改动）。

---

## 1. 对照设计与代码：已完成、已定规则与真实缺口

### 1.1 已完成能力（已进代码，不重报为待做缺口）
1. **文档语义层循环与超深度校验**：`packages/studio_document/lib/nest.dart` 已定义 `NestResolver.maxDepth = 8`、`nestCycle = 'NEST_CYCLE'`、`nestDepth = 'NEST_DEPTH'`，并在 `NestResolver.validate` / `sourceAt` 中完成校验。
2. **递归嵌套视频层投影**：`packages/studio_document/lib/nest_render_projection.dart` 的 `resolveNestedVideoLayersAt` 已支持深度 `2..NestResolver.maxDepth`（8）递归投影：逐层推进 `childTime = sourceRange.start + clipSourceOffsetAt(clip, localTime)`、输出完整 `pathClipIds = [c_0, c_1, ..., c_{k-1}]`（非透明子序列背景层 `isBackground == true` 且 `pathClipIds = [c_0, ..., c_{m-1}]`）、构造 `NestedOpacityGroup` 的 `groupStack`、并在 `depth > NestResolver.maxDepth` 抛出 `NEST_DEPTH`、在 `visiting.contains(childSeqId)` 抛出 `NEST_CYCLE`、拒绝带转场或非法嵌套效果的节点。
3. **UI 产品快照多层可达 ID 采集**：`packages/studio_editor_ui/lib/reachable_document_clip_ids.dart` 的 `collectReachableDocumentClipIds` 已按 `NestResolver.maxDepth = 8` 递归遍历子序列并校验 `NEST_CYCLE` / `NEST_DEPTH`，因此 `NormalizedTimelineSnapshot` 已自动透传任意合法深度内部所有片段的 `clipColorGradesByClipId`、`clipAdjustmentLayersByClipId`、`clipMotionMasksByClipId`、`clipRetimeByClipId`，本切片**无需**改动 `studio_editor_ui`。
4. **单层复合片段离屏合成器（PEC ②-a / ②-b，已合入 `1cede131`）**：`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 已建立 `sealed class _CompoundInnerStep`（`_CompoundInnerLeafStep`、`_CompoundInnerAdjustmentStep`）与 `_CompoundGradePlan`，支持深度 2（`pathClipIds.length == 2`）的透明/默认不透明/半透明内部背景、多叶子自底向上直通 Alpha Over、内部上轨纯调色调节层（`trackOrder > 0`）、叶子/外层调色、单次外层组透明度、采样前 Fail-Closed 与预览/导出 0-LSB 一致。
5. **单层只读面包屑 UI 壳**：`packages/studio_editor_ui/lib/closed_items_entry_shell.dart` 已存在 `NestedTimelineBreadcrumbSurface`（单层只读、显式提示「只读 · 不可持久化编辑」）。

### 1.2 已定规则（直接沿用，不重新送审）
1. **严禁放开 I-007 变速嵌套**：任意层级（根复合片段、中间层子复合片段或最内层叶子）存在 `rate != 1`、`speedCurve` 或非恒等 `clipRetimeByClipId`，继续在采样前拒绝 `UNSUPPORTED_EDIT_TECHNIQUE / NEST_SNAPSHOT_EFFECT_UNSUPPORTED`。
2. **严禁放开嵌套转场**：根复合片段、任意子序列内部、或复合片段上方活跃根调节层处于转场窗口中，继续拒绝 `UNSUPPORTED_EDIT_TECHNIQUE / NEST_TRANSITION_UNSUPPORTED`。
3. **严禁放开未支持效果**：嵌套路径任意节点上的 `motionMask`、蒙版调节层、0 号底轨调节层、非恒等容器 `transform2d`、快照/历史 pin（`sourceDocumentJson != null`）上的调色/调节层，继续在采样前拒绝 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`。
4. **产品红线与零串线**：绝不把字幕或标记烧进 MP4 或预览帧；不启用 limiter；不触碰 PulseAudio `pa_mainloop_prepare/poll/dispatch`、`syncLock`、跨端/RTC 协议、`apps/studio_web` 或 `packages/studio_editor_ui`。
5. **定点像素一致性**：`alpha == 0` 透明像素在调色与调节层处理后保持 `(0, 0, 0, 0)` 不污染；背景量化严格采用 `u8(c) = (c * 255).round()`；透明度缩放采用 `((a * opacityQ16) + 32768) >> 16`；混合统一调用 `_composeStraightAlphaOverRgba`。

### 1.3 真实缺口（本切片 ②-c 要解决的问题）
1. **硬编码深度上限为 2**：`s1_native_cpu_frame_source.dart` 的 `_compoundHasActiveInnerAdjustment`（行 2316：`layer.pathClipIds.length != 2`）与 `_admitCompoundGradeTrack`（行 2544-2548：`if (layer.pathClipIds.length > 2) throw _nestSnapshotEffectUnsupported;`）直接封堵了所有深度 `3..NestResolver.maxDepth` 的递归嵌套复合片段。
2. **缺少递归子复合步骤与多层画布合成**：`sealed class _CompoundInnerStep` 尚未落入 `_CompoundInnerNestedStep`；`_renderInnerCompositedCompound` 当前仅隔离第 1 层 `plan.childSeqId`，无法沿完整路径 `[c_0, c_1, ..., c_{k-1}]` 逐层隔离至任意深度的叶子，也无法对中间层子复合片段执行「内部背景 + 子步骤合成 → 中间层调色 → 中间层组透明度 → 叠入父画布」。
3. **多层组透明度与内层背景耦合**：深度 ≥ 3 时，每层子复合片段可能同时具备非透明/半透明背景、独立组透明度、自身调色与本层上轨调节层，必须通过嵌套离屏画布保证「本层背景与子元素先在子画布融合并调色，再作为一个整体单次应用本层组透明度叠入父画布」，杜绝透明度二次叠加或背景被错误穿透。
4. **3 份既有测试含旧版 3 层拒绝断言**：`group_b_pec_compound_clip_color_grade_20261231_test.dart`（行 1151）、`group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`（行 1267）、`group_b_i007_step2_nest_render_sdk_20261230_test.dart`（行 322）仍断言 3 层递归嵌套抛出 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`，需在编码阶段同步更新为正面 0-LSB 递归断言或精准非法拒绝断言。

---

## 2. 切片拆分与边界（可扩展基座）

为保证单次评审粒度清晰、零文件冲突并保持技术基座可扩展，将 ②-c 明确拆分为 **首个可编码切片 ②-c1** 与 **2 个后续独立切片 ②-c2 / ②-c3**：

| 切片编号 | 范围与职责 | 涉及包 | 状态与前置关系 |
|---|---|---|---|
| **②-c1（本 R1 首个可编码切片）** | SDK 引擎层递归嵌套复合片段（深度 `3..NestResolver.maxDepth = 8`）的逐层时间映射、各层背景/调色/上轨纯调色调节层/组透明度、循环与超深度拒绝、采样前 Fail-Closed、单轨/多轨与预览/导出 0-LSB 一致 | 仅 `packages/studio_sdk`（严格 6 文件含本规划） | 本 R1 齐 4/4 后即可按纯 RED → GREEN 编码，与 ③-b / A46 / C47 / M59 零冲突 |
| **②-c2（后续独立切片，另案立项）** | 对齐剪映与 Adobe 的 UI 多层可编辑交互：双击/按钮逐层进入多层复合片段、可点击逐层面包屑返回（`主时间线 › 复合 A › 复合 B`）、各层片段/调节层启用停用切换、跨层 Undo/Redo 历史栈与播放头时间同步 | `packages/studio_editor_ui` + `packages/studio_store` | 依赖 ②-c1 引擎合入，并避开当前 UI 皮肤/多语言并行切片 |
| **②-c3（后续独立切片，另案立项）** | 递归复合容器上的非恒等 `transform2d` 离屏仿射变换、嵌套路径 `motionMask` / 蒙版调节层、嵌套转场及历史 snapshot pin（`sourceDocumentJson != null`）调色与调节层 | `packages/studio_sdk` + `packages/studio_document` | 复用 ②-c1 的 `_CompoundInnerNestedStep` 树形基座横向扩展 |

---

## 3. 核心技术设计（②-c1 引擎契约）

### 3.1 数据结构扩展（基于 ②-b 预留 `sealed class _CompoundInnerStep`）

在 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 中保持既有 `_CompoundInnerLeafStep` 与 `_CompoundInnerAdjustmentStep` 语义不变，新增递归容器节点与祖先路径隔离描述：

```dart
/// 递归隔离一条祖先容器链时定位单层子序列所需的三元组。
typedef _CompoundContainerHop = ({
  String seqId,
  String trackId,
  String clipId,
});

final class _CompoundInnerNestedStep extends _CompoundInnerStep {
  const _CompoundInnerNestedStep({
    required this.clipId,
    required this.trackId,
    required this.childSeqId,
    required this.opacityQ16,
    required this.innerBackgroundRgba8,
    required this.innerSteps,
  });

  final String clipId;
  final String trackId;
  final String childSeqId;
  final int opacityQ16;
  final List<int> innerBackgroundRgba8;
  final List<_CompoundInnerStep> innerSteps;
}
```

- **可扩展性**：后续 ②-c3 如需支持容器级 `transform2d`、混合模式或蒙版，只需在 `_CompoundInnerNestedStep` 上追加字段并在后序出栈阶段插入对应离屏算子，无需推翻整套递归树规划与隔离机制。
- **单层快速路径兼容**：深度为 2、单叶、无内层背景、无内层调节层的历史快速路径保持零回归；**凡涉及深度 ≥ 3（任意 `layer.pathClipIds.length > 2` 或背景层 `pathClipIds.length > 1`）且命中调色/调节层/根上轨调节层的复合片段，统一进入递归离屏合成器**（`innerBackgroundRgba8 != null`），避免多分支语义漂移。

### 3.2 深度约定、循环与超深度拒绝

与 `packages/studio_document/lib/nest.dart` 及 `nest_render_projection.dart` 严格保持一致：
- 根序列 `rootSeq` 记为 `depth = 1`；根复合片段 $c_0$ 指向的子序列 `seq_1` 为 `depth = 2`；以此类推，第 $k$ 层序列为 `depth = k`。
- **合法最大深度**：`NestResolver.maxDepth = 8`，即最深合法叶子路径满足 `pathClipIds.length <= 8`（`[c_0, c_1, ..., c_7]`，共 7 次复合下钻 + 1 个叶子），最深合法子序列背景层满足 `pathClipIds.length <= 7`。
- **超深度拒绝**：规划期若出现 `depth > NestResolver.maxDepth` 或 `layer.pathClipIds.length > NestResolver.maxDepth`（或背景层 `pathClipIds.length >= NestResolver.maxDepth`），立即抛出 `StudioException('NEST_DEPTH', offendingSeqOrClipId)`。
- **循环拒绝**：规划期维护 `Set<String> visitingSeqIds`（初始含 `rootSeqId`）；每进入子序列 `childSeqId` 前检查 `if (visitingSeqIds.contains(childSeqId)) throw StudioException('NEST_CYCLE', childSeqId)`，递归返回后出栈（支持合法 DAG 菱形复用同一子序列而仅拒绝有向环，与 `NestResolver.validate` 及 `collectReachableDocumentClipIds` 一致）。

### 3.3 逐层时间映射（严格无变速）

给定帧时间 `time` 与帧率 `fps`：
1. **根层（$d = 0$）**：
   - $t_0 = \text{fps.quantize}(time, \text{Rounding.floor})$
   - $l_0 = t_0 - c_0.\text{timelineRange.start}$，必须满足 $0 \le l_0 < c_0.\text{timelineRange.duration}$。
2. **任意复合下钻层（$d \ge 1$，由复合片段 $c_{d-1}$ 进入子序列 $S_d$）**：
   - 校验 $c_{d-1}$ 无变速/重定时（`rate == 1`、无 `speedCurve`、无非恒等 `clipRetimeByClipId`）。
   - 计算子序列时间：$u_d = c_{d-1}.\text{sourceRange.start} + l_{d-1}$。
   - 若 $u_d < 0$ 或 $u_d \ge S_d.\text{duration}$，该子序列在该帧无活跃子步骤（保留本层非透明背景若存在，不合成越界条目）。
   - 对 $S_d$ 内按可见视频轨升序（`trackOrder` 由底向上）位于 $u_d$ 处的活跃条目 $c_d$（`enabled != false` 且 `source != null`）：
     - $l_d = u_d - c_d.\text{timelineRange.start}$，必须满足 $0 \le l_d < c_d.\text{timelineRange.duration}$。
     - 若 $c_d$ 为**叶子**：与投影层的 `layer.leafLocalTime` 精确核验 `l_d == layer.leafLocalTime`；若不一致则 Fail-Closed 抛出 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`。
     - 若 $c_d$ 为**内部上轨调节层**（`adj != null && adj.enabled`）：校验 `trackOrder > 0`（严禁 0 号底轨），以 `l_d` 作为局部时间 `localTime` 校验并记录 `_CompoundInnerAdjustmentStep`。
     - 若 $c_d$ 为**子复合片段**（`source['kind'] == 'sequence'`）：以 `l_d` 校验本层 `transform2d` 恒等、求值 `opacityQ16 = _outerCompoundOpacityQ16(docJson, c_d, l_d)`、校验本层子序列背景、并递归构建 `_CompoundInnerNestedStep`。
3. **停用条目（`enabled == false`）**：无论位于哪一层级，停用的叶子、子复合片段或调节层均被跳过，不进入 `innerSteps`，不触发像素采样；若某层复合片段整体被停用，其整个子树均跳过（对齐剪映与 Adobe 行为）。

### 3.4 递归合成顺序、背景、调节层、内外层调色与组透明度

对任意复合节点 $N$（含根复合片段 $N_0$ 与任意中间层 `_CompoundInnerNestedStep` $N_d$），执行严格**后序递归离屏合成** `_renderCompoundNodeRgba(node, containerPath, ...)`：

1. **初始化本层离屏画布**：分配 `outputWidth * outputHeight * 4` 字节的 `inner`（`Uint8List`），以 `node.innerBackgroundRgba8` 填充（若 4 通道全 0 则为全透明画布）。每层子序列的背景仅在**本层画布**底部初始化一次，与 `nest_render_projection` 投影的背景层一致且校验 4 通道有限且在 `[0, 1]`。
2. **自底向上遍历 `node.innerSteps`**（按当前序列可见视频轨 `order` 升序）：
   - **`_CompoundInnerLeafStep(L)`**：
     1. 基于 `sampleDoc.toJson()` 构造只读隔离副本 `copyJson`：沿完整祖先链 `containerPath = [(seq_1, track_1, clip_1), ..., (seq_d, track_d, L.leafId)]` 逐层隔离——将路径上每一级子序列的 `backgroundRGBA` 临时置为 `[0, 0, 0, 0]`，仅保留路径对应的单条视频轨与单个目标片段（剥离同层其余轨道/片段及其关联的 `effects` / `transitions` / `linkGroups` / `selectionGroups` / `markers`），同时剥离祖先复合片段及目标叶子自身的 `opacity` 效果，确保 `previewLayerDocumentAt` 仅返回未乘透明度的原始叶子帧。
     2. 调用 `previewLayerDocumentAt!(ProjectDocument.fromJson(copyJson), time)` 获取叶子 RGBA。
     3. 对叶子 RGBA 应用叶子自身调色 `_gradeCompoundPathClipRgba(rgba, L.leafId, snapshot)`（`alpha == 0` 像素保持 `(0, 0, 0, 0)`）。
     4. 若尺寸不等于 `(outputWidth, outputHeight)`，调用 `fitProgramRgbaIntoOutput(..., padAlpha: 0)` 并将 `alpha == 0` 像素 RGB 清零。
     5. 单次应用叶子自身透明度 `L.opacityQ16`：`a = ((a * oL) + 32768) >> 16`。
     6. 调用 `_composeStraightAlphaOverRgba(inner, x)` 将叶子叠入当前层 `inner`。
   - **`_CompoundInnerAdjustmentStep(A)`**：
     - 直接对当前层 `inner`（已包含当前层背景 + 轨道序低于 `A` 的所有叶子及已合成子复合片段）执行 `_applyInnerAdjustmentStepRgba(innerRgba: inner, width: outputWidth, height: outputHeight, step: A, snapshot: snapshot)`。
     - **作用域隔离**：`A` 仅作用于其所在序列的 `inner` 画布，绝不穿透影响父层同级更低轨道或根轨道。
   - **`_CompoundInnerNestedStep(C)`**：
     1. 递归调用 `_renderCompoundNodeRgba(C, [...containerPath, (C.childSeqId, ...)])`，得到已完成「内部背景 + 子步骤合成（含更深层调节层/调色）+ `C` 自身调色」的离屏画布 `childRgba`。
     2. 对 `childRgba` 的 Alpha 通道单次应用 `C.opacityQ16`：`a = ((a * oC) + 32768) >> 16`（保证 `C` 内部背景与子元素先作为一个整体合成并调色，再整体乘一次组透明度）。
     3. 调用 `_composeStraightAlphaOverRgba(inner, childRgba)` 叠入当前父层 `inner`。
3. **应用本层复合片段自身调色**：所有 `innerSteps` 合成完毕后，对 `inner` 执行一次 `_gradeCompoundPathClipRgba(inner, node.clipId, snapshot)`（`alpha == 0` 像素保持 `(0, 0, 0, 0)`）。
4. **外层根组透明度**：最外层根复合片段 $N_0$ 的 `outerOpacityQ16` 不在 `_renderCompoundNodeRgba` 内提前相乘，仍由现有单轨/多轨根栈 `_stackOverBackground` 单次应用（与 ②-a/②-b 保持 100% 兼容）。

### 3.5 采样前 Fail-Closed（严格 0 samples）

在单轨与多轨渲染循环的**预检阶段**（首次调用 `previewLayerDocumentAt` 之前），完整执行以下校验；任一项失败立即抛错且保证 `previewLayerDocumentAt` 调用次数为 **0**：
1. 路径完整性与深度/循环校验（`NEST_DEPTH` / `NEST_CYCLE`）。
2. 递归遍历整棵 `_CompoundInnerStep` 树收集所有 `compoundIds`、`leafIds`、`innerAdjustmentIds`（替代旧版仅扫 2 层的 `_admittedInnerAdjustmentIds` 与 `pathIds`）。
3. 对所有 `compoundIds ∪ leafIds` 调用 `_refuseCompoundPathUnsupportedEffects`（拒绝 `motionMask`、`retime`、非 1x 速率等）与 `_validateCompoundGradeLut`（即使某层复合片段或叶子透明度为 0，非法 3D LUT 仍必须抛出 `CLIP_COLOR_GRADE_LUT_INVALID`）。
4. 对所有 `innerAdjustmentIds` 校验非 0 号轨、纯调色无蒙版、无 `motionMask` / `retime` / 非恒等 `transform2d` / 非 1x 速率、以及规格合法性（含 0 透明度调节层的非法 LUT 抛出 `CLIP_COLOR_GRADE_LUT_INVALID` / 非法调节层抛出 `CLIP_ADJUSTMENT_LAYER_INVALID`）。
5. 对路径上每一级复合片段（含根复合片段与所有中间层子复合片段）调用 `_refuseOpaqueInnerOuterTransform`（非恒等容器 `transform2d` 拒绝 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`）。
6. `_refuseNestedSnapshotEffects` 放行整棵树内所有已准入的 `allowedInnerAdjustmentIds`，对任何未准入的调节层/动效/重定时继续拒绝 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`。
7. 若存在有效 `_CompoundGradePlan` 但 `previewLayerDocumentAt == null`，采样前抛出 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`。

### 3.6 预览与导出 0-LSB 一致性

- 预览态使用 `liveDocument()`，导出态使用 `snapshot.fixedProjectJson`；二者进入同一条 `S1NativeCpuFrameSource.call` → `_admitCompoundGradeTrack` → `_renderInnerCompositedCompound` → `_renderCompoundNodeRgba` 路径。
- 同一帧下预览输出与导出输出在宽、高与每个 RGBA 字节上严格满足 `orderedEquals`（0-LSB 差值），且采样过程绝不就地修改 `doc.toJson()`（只读不可变断言）。

---

## 4. 剪映（CapCut）与 Adobe（Premiere Pro / After Effects）交互对齐

| 交互维度 | 剪映 / Adobe 行为标准 | ②-c1 引擎层契约（本 R1 覆盖） | ②-c2 UI 交互层承接（后续切片） |
|---|---|---|---|
| **多层进入复合片段** | 剪映双击复合片段进入内部时间线、支持复合片段内再嵌套复合片段逐级进入；Premiere Pro 双击嵌套序列打开子序列标签页 | 引擎按任意深度 `3..8` 真实解析并渲染嵌套层级，无深度 2 截断，确保用户进入任意一层编辑调色/调节层后回到主时间线所见即所得 | 升级 `NestedTimelineBreadcrumbSurface`，支持在工作台内连续多层进入可编辑子序列而非仅单层只读壳 |
| **逐层面包屑返回** | 顶部面包屑展示 `主时间线 › 复合 A › 复合 B`，点击任意祖先节点直接跳回该层并保持对应时间游标映射 | 逐层时间映射 $u_d = c_{d-1}.\text{sourceRange.start} + l_{d-1}$ 可逆，为面包屑返回时将子时间换算回父时间游标提供精确有理数公式 | UI 面包屑节点绑定栈式序列导航与时间游标双向换算，不丢播放头位置 |
| **启用 / 停用（Eye / Disable）** | 剪映与 Adobe 均支持对任意层级的单个叶子、内部调节层或中间复合片段独立启用/停用；停用中间复合片段时其整棵子树不参与画面合成 | 引擎严格遵守每层 clip 的 `enabled == false` 与调节层 `spec.enabled == false`：停用叶子跳过采样、停用调节层跳过滤镜、停用中间复合片段跳过整棵子树（且不触发已停用子树内的无效采样） | UI 轨道头与片段右键菜单提供各层启用/停用开关并实时触发预览帧重绘 |
| **撤销 / 重做（Undo / Redo）** | 调色/调节层参数修改、启用/停用与嵌套编辑均支持单步撤销与重做，画面与导出一键回退到上一状态 | `S1NativeCpuFrameSource` 纯函数式读取文档与 `NormalizedTimelineSnapshot`、零可变缓存残留、不修改入参 JSON；因此任意一层调色/调节层/启用状态经 Undo/Redo 变更后，下一帧预览与导出立即 0-LSB 回到历史态 | 跨层 Undo/Redo 面板会话栈与面包屑自动定位到被撤销操作所在层级 |

---

## 5. 精确文件边界与旧测试断言同步（②-c1 严格 6 文件）

### 5.1 严格文件边界（零跨包、零共享 barrel、零 UI / Web / C++ 改动）
1. **修改（生产代码，1 文件）**：`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`
   - 扩展 `sealed class _CompoundInnerStep` 增加 `_CompoundInnerNestedStep`；
   - 将 `_compoundHasActiveInnerAdjustment`、`_admitCompoundGradeTrack`、`_admittedInnerAdjustmentIds`、`_renderInnerCompositedCompound` 演进为支持深度 `3..NestResolver.maxDepth`（8）的递归规划与后序离屏合成；
   - 新增递归容器路径隔离辅助函数（隔离每级子序列背景、单轨单叶、剥离祖先/叶子 `opacity` 避免二次应用）。
2. **新增（测试文件，1 文件）**：`packages/studio_sdk/test/preview_export_consistency/group_b_pec_recursive_compound_clip_grade_20270101_test.dart`
   - 覆盖 T1–T6（详见 §6）。
3. **同步旧断言（既有测试，3 文件）**：
   - `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart`（行 1151 `T5: recursive nest pathClipIds.length > 2 rejected`）：原 3 层纯调色递归嵌套（`seq-main -> seq-child -> seq-grand`）现已被 ②-c1 合法支持，同步改为正面 0-LSB 递归调色断言（单轨 + 多轨），并保留真正的非法场景（如嵌套带 `motionMask` / 超深度 9 层）拒绝断言。
   - `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`（行 1267 `T5: recursive 3-level nest rejected with 0 samples`）：同上，同步为 3 层递归嵌套正面 0-LSB 断言，并将 0-sample 拒绝覆盖移至超深度（depth = 9，`NEST_DEPTH`）或非法内部效果。
   - `packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`（行 322 `// Rejection: recursive 3-level nest (pathClipIds.length > 2) still refuses.`）：同步更新该处 3 层嵌套断言为通过（或改为超深度拒绝断言，严守不弱化任何合法性校验）。
4. **更新（规划文档，1 文件）**：`docs/plans/2027-01-01-group-b-pec-recursive-compound-clip-grade-r1.md`（编码完成后仅补录 R2 纯 RED / GREEN 实测证据与修改记录）。

---

## 6. 纯 RED → GREEN 测试矩阵与串行回归计划

### 6.1 纯 RED 阶段（未修改 `lib/` 前先落地新测试并实跑）
- 新增 `packages/studio_sdk/test/preview_export_consistency/group_b_pec_recursive_compound_clip_grade_20270101_test.dart` 后，在**未修改** `s1_native_cpu_frame_source.dart` 时执行：
  `timeout 90s dart test --concurrency=1 --timeout=30s test/preview_export_consistency/group_b_pec_recursive_compound_clip_grade_20270101_test.dart`
- **预期 RED 结果**：`exitCode = 1`，T1–T4 与 T6 中的递归嵌套用例在现行 `s1_native_cpu_frame_source.dart:2544`（`if (layer.pathClipIds.length > 2) throw _nestSnapshotEffectUnsupported;`）真实失败。

### 6.2 新增测试套件设计（T1–T6，单轨 + 多轨 + 预览/导出 0-LSB）
- **T1：3 层递归嵌套基础合成顺序与内外层调色（单轨 + 多轨）**
  - 拓扑：`root -> nest-outer (seq-mid) -> nest-inner (seq-grand) -> leaf-v1 / leaf-v2`。
  - 验证：最内层叶子调色 → `seq-grand` 内层背景与叶子 Alpha Over → `nest-inner` 中间层调色 → `seq-mid` 中间层背景与同级叶子 Alpha Over → `nest-outer` 外层调色 → 根画布；与手算 CPU 参考缓冲区字节级 `orderedEquals`（0-LSB），且预览态与导出态（`fixedProjectJson`）0-LSB 一致、`doc.toJson()` 零变异。
- **T2：逐层时间映射（`sourceRange.start` 偏移 + `timelineRange.start` 偏移）与多级内部调节层作用域隔离**
  - 拓扑：`seq-grand` 内上轨含 `adj-grand`（非零 `timelineRange.start` 偏移），`seq-mid` 内与 `nest-inner` 同级下方有 `leaf-mid-bg`、上方有 `adj-mid`，根序列上方另有 `adj-root`。
  - 验证：`adj-grand` 仅影响 `seq-grand` 内部且按 $l_2 = u_2 - c_2.\text{start}$ 精确求值；`adj-mid` 影响 `leaf-mid-bg` 与合成后的 `nest-inner` 而不外泄至根低轨；`adj-root` 作用于整个根合成栈；支持 `enabled == false` 停用叶子/调节层/中间复合片段后零采样且精确回退。
- **T3：多层组透明度（`NestedOpacityGroup`）与非透明/半透明各层背景**
  - 验证：`seq-grand` 含半透明背景 + `nest-inner` 透明度 `0.5` + `seq-mid` 含不透明/半透明背景 + `nest-outer` 透明度 `0.5`；严格证明每层先合成内层背景与子步骤再应用该层调色，最后单次应用该层组透明度（无二次相乘、无背景穿透、无透明像素色污染）。
- **T4：最大深度边界（深度 8 = `NestResolver.maxDepth`，`pathClipIds.length == 8`）与合法 DAG 复用**
  - 验证：8 层合法递归嵌套（含顶/中/底层调色与深层调节层）正常通过且预览/导出 0-LSB 一致；同一子序列在父序列中被两条不同轨道合法复用（非环 DAG）正常合成不误报 `NEST_CYCLE`。
- **T5：循环、超深度与采样前 Fail-Closed（严格 0 samples）**
  - 深度 9（`pathClipIds.length == 9 > NestResolver.maxDepth`）抛出 `NEST_DEPTH` 且 `sampler.totalCalls == 0`；
  - 存在序列引用环（`seq-mid -> seq-grand -> seq-mid`）抛出 `NEST_CYCLE` 且 `sampler.totalCalls == 0`；
  - 中间层/深层存在非恒等 `transform2d`、0 号轨调节层、蒙版调节层、`motionMask`、非 1x 变速、`retime`、转场（`NEST_TRANSITION_UNSUPPORTED`）、快照 pin 调色、零透明度非法 3D LUT（`CLIP_COLOR_GRADE_LUT_INVALID`）、非法调节层（`CLIP_ADJUSTMENT_LAYER_INVALID`）、缺失 `previewLayerDocumentAt`（`CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`）均在采样前 Fail-Closed 且 `sampler.totalCalls == 0`。
- **T6：无损 Undo/Redo 状态往返与多帧切换确定性**
  - 同一 `S1NativeCpuFrameSource` 实例依次渲染状态 A（仅叶子调色）→ 状态 B（叠加中间层调节层 + 外层调色）→ 回退状态 A（模拟 Undo）→ 重做状态 B（模拟 Redo），验证两次状态 A 字节级 `orderedEquals`、两次状态 B 字节级 `orderedEquals`，零状态串扰。

### 6.3 GREEN 静态分析与串行回归命令（每文件独立进程，`--concurrency=1 --timeout=30s`）
1. 静态分析：
   `timeout 60s dart analyze lib/s1_native_cpu_frame_source.dart test/preview_export_consistency/group_b_pec_recursive_compound_clip_grade_20270101_test.dart test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`
2. 串行逐文件回归（8 文件）：
   - `test/preview_export_consistency/group_b_pec_recursive_compound_clip_grade_20270101_test.dart`（新增）
   - `test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart`
   - `test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`
   - `test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart`
   - `test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`
   - `test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`
   - `test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart`
   - `test/preview_export_consistency/group_b_pec_adjustment_layer_full_grade_20261231_test.dart`

---

## 7. Studio 全局总清单保留（严禁丢项）

按用户 2026-12-24 与 2026-12-31 要求，完整保留以下三组规划，任何切片推进均不得顶掉其他项：

- **组 A（2026-12-18 五项）**：
  1. Undo/Redo（含面板会话与剪映交互对齐）；
  2. Agent 时间线路由；
  3. 跨端工程互通与归档；
  4. 后台任务中心；
  5. 全量测试（待全部功能与 UI 收口后执行）。
- **组 B（四项主线）**：
  1. 时间线预览与导出一致（PEC）——含本切片 ②-c（递归嵌套复合片段调色与内部调节层）及后续 ③-b、桌面/WASM 像素 0-LSB 验收等；
  2. 美术设计与商业化 UI 工作台；
  3. 音频 / 字幕 / 跨端三条专项线收口；
  4. 六端全量可视化交互测试（iOS / Android / Windows / Linux / macOS / Web 各 ≥10000 条互不相同真实交互用例，待其余工作全部完成后按目录落地与执行；Web 保持降低优先级但不删除、不标通过）。
- **2026-12-31 两项商业化总清单**：
  1. 全站多语言接入（将 `studio_i18n_a11y` 5 语种 `zh-CN`/`en`/`ja`/`es`/`ar` 与 RTL 逐步接入主工作台及各面板，替代硬编码文案）；
  2. 多皮肤动态令牌（深色 / 浅色 / 高对比度 + 品牌强调色预设，将 `EditingBayTokens` 静态色值升级为可动态切换的 ThemeExtension / 令牌层）。

---

## 8. 修改记录

- **R1（2027-01-01，基线 `1cede131`）**：
  - 对照 `s1_native_cpu_frame_source.dart`、`nest.dart`、`nest_render_projection.dart`、`reachable_document_clip_ids.dart`、`closed_items_entry_shell.dart` 及既有 PEC 复合片段测试，梳理已完成能力、已定规则与真实缺口；
  - 定义 `sealed class _CompoundInnerStep` 递归扩展 `_CompoundInnerNestedStep`、深度 `3..NestResolver.maxDepth`（8）后序离屏合成顺序、逐层时间映射、各层背景/调色/上轨纯调色调节层/组透明度、循环与超深度拒绝、采样前 Fail-Closed（0 samples）与预览/导出 0-LSB 一致性契约；
  - 明确对齐剪映与 Adobe 的多层进入复合片段、逐层面包屑返回、启用/停用与 Undo/Redo 交互，并将工作拆分为首个可编码切片 **②-c1**（严格 6 文件、纯 `studio_sdk`、零冲突）与后续切片 **②-c2**（UI 多层可编辑面包屑）/**②-c3**（容器变换/蒙版/转场/snapshot pin）；
  - 列出 3 份需同步旧断言的既有测试文件与精确行号、T1–T6 纯 RED → GREEN 测试矩阵、8 文件串行回归清单、完整 Studio 全局总清单及诚实口径声明。

- **R2（2027-01-01，②-c1 实施与实测记录）**：R1 `4fa90a79` 获字幕导出、音频、跨端、美术设计 4/4 独立只读审查通过后，按纯 RED → GREEN 完成首个可编码切片 **②-c1**；后续 **②-c2** / **②-c3** 未在本切片实施。
  - **纯 RED**：仅新增递归测试、未修改 `lib/` 时，串行运行新增测试，退出码为 **1**（**+0 -6**，6 项运行期失败，非编译错误）。T1、T2、T3、T4、T6 在原 `_admitCompoundGradeTrack`（原行 2544 / 2546）抛出 `UNSUPPORTED_EDIT_TECHNIQUE at NEST_SNAPSHOT_EFFECT_UNSUPPORTED`；T5 中深层蒙版调节层未被拒绝，渲染返回了帧。该轮之前修正了新测试的编译错误与夹具时长、循环错误码预期。
  - **GREEN 实现**：新增 `_CompoundContainerHop` 与 `_CompoundInnerNestedStep`，支持深度 `3..NestResolver.maxDepth`（8）的递归后序离屏合成、无变速逐层时间映射、各层背景/调色/内部上轨纯调色调节层、组透明度单次应用、`NEST_CYCLE`/`NEST_DEPTH` 与采样前 Fail-Closed。3 份既有测试已同步为 3 层正向断言，并保留超深度或非法效果的 0 采样拒绝断言。GREEN 阶段继续修正了新测试中的调节层、变速、转场与历史快照夹具。
  - **拒绝路径说明**：深度 9 抛出 `NEST_DEPTH`；测试中的循环文档由文档解析层以 `REFERENCE_CYCLE` 拒绝；深层转场夹具由时间线准入以 `TRANSITION_PROFILE_UNSUPPORTED` 拒绝；历史快照夹具继续拒绝。上述场景均断言 0 采样。
  - **静态分析**：全部 5 份修改/新增 Dart 文件执行 `dart analyze` → `No issues found!`。
  - **串行回归**：以下 8 份文件逐个独立执行 `timeout 120 dart test --concurrency=1 --timeout=30s <file>`，退出码均为 0，合计 **165/165 通过**：
    1. `test/preview_export_consistency/group_b_pec_recursive_compound_clip_grade_20270101_test.dart` → **6/6 All tests passed!**
    2. `test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart` → **19/19 All tests passed!**
    3. `test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart` → **22/22 All tests passed!**
    4. `test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart` → **40/40 All tests passed!**
    5. `test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart` → **67/67 All tests passed!**
    6. `test/group_b_i007_step2_nest_render_sdk_20261230_test.dart` → **3/3 All tests passed!**
    7. `test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart` → **3/3 All tests passed!**
    8. `test/preview_export_consistency/group_b_pec_adjustment_layer_full_grade_20261231_test.dart` → **5/5 All tests passed!**
  - **诚实口径**：仅限云端 Linux 编码前 RGBA 静态分析与串行 Dart 单元测试；不宣称物理真机验收、桌面 `libstudio_media.so` / 真实 `studio_media.wasm` 最终链接产物像素 0-LSB、付费接口、模型权重下载、商店发行、六端全量可视化交互测试通过、I-023 关闭、默认导出启用 limiter、直接 RTC 可用、任意 ASS 无损往返，或 PEC 整体达成。
