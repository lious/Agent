# 组 B #1（PEC）切片 ②-c3：递归复合容器高级效果 — 纯规划 R1

> **流程**：遵循 `docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 → 审核优化 → 编码 → 测试）。本次规划使用 Superpowers `brainstorming` 与 `writing-plans`。本提交只新增本规划文档，不改生产代码或测试。须经字幕导出、音频、跨端、美术设计 **4/4 独立只读审查同意**后，才能按纯 RED → GREEN 编码；代码完成后再经 4/4 复测，方可合入 `feat/studio-foundation-20261125`。不合入 `main`。
> **基线与认领**：基线 `d19288ca2e1f15ddd828b5ebc410ac69847bf351`，已包含 ②-c1（实现 `8ad084c0`，合并 `4b463f53`）。已只读核对 `docs/plans/HANDOFF.md` 第 266 行：啾啾已认领「组 B #1 PEC ②-c3：递归复合容器高级效果（纯规划 R1）」，范围 `packages/studio_sdk`。
> **诚实口径**：本规划及后续本地实施仅覆盖云端 Linux 编码前 RGBA 静态分析与串行 Dart 测试；不宣称物理真机验收、桌面 `libstudio_media.so` / 真实 `studio_media.wasm` 最终链接产物像素 0-LSB、付费接口、模型权重下载、商店发行、六端全量可视化交互测试通过、I-023 关闭、默认导出启用 limiter、直接 RTC 可用、任意 ASS 无损往返，或 PEC 整体达成。

**Goal**：让带调色或内部调节层的复合片段（深度 2..8 的离屏合成路径）支持根容器和任意中间容器自身的静态及关键帧 `transform2d`。整个容器连同内部背景、图层和本层调节结果一起缩放、移动、旋转，预览与导出使用同一算法。

**Architecture**：复用 ②-c1 的递归离屏合成树。规划阶段按各容器局部时间求值其自身变换；采样副本只剥离容器上的 `transform2d`，保留叶子自身变换；每一层完成后序合成和本层调色后，对该层离屏画布执行一次逆向双线性采样，再乘本层组透明度并叠入父层。

**Tech Stack**：Dart（`packages/studio_sdk`、`packages/studio_document`），纯 CPU RGBA8。不新增持久化字段，不改 schema，不依赖 `dart:io`。

---

## 1. 已实现、已定规则与真实缺口

以下行号均以基线 `d19288ca` 为准。`S1` 指 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`，`NP` 指 `packages/studio_document/lib/nest_render_projection.dart`。

### 1.1 已实现（不再列为待做）

1. **递归调色与内部纯调色调节层**：②-c1 已合入。`S1` 的 `_CompoundInnerLeafStep`、`_CompoundInnerAdjustmentStep`、`_CompoundInnerNestedStep`（60–111 行）支持深度 2..8；每层初始化透明、半透明或不透明内部背景，自底向上合成，应用本层调色，并由中间层或根栈单次应用组透明度。
2. **时间、循环与深度**：`packages/studio_document/lib/nest.dart` 的 `NestResolver.maxDepth = 8`；逐层时间 `u_d = sourceRange.start + l_(d-1)`；`NEST_CYCLE`、`NEST_DEPTH` 及合法 DAG 复用均已实现。
3. **文档变换定义与投影**：`packages/studio_document/lib/effect_registry.dart` 已有 `identityTransform2d`（242）、`validateTransform2d`（252）、`clipTransform2d`（278）和保持/线性关键帧求值。`NP.composeTransform2d`（970–1055）定义像素坐标中的父子矩阵。
4. **已有的变换渲染路径**：
   - 叶子自身 `transform2d` 已由 `previewLayerDocumentAt` 处理，离屏合成保留叶子变换。
   - 深度 2、单叶、透明内部背景、无内部调节层的快速路径，以及没有路径调色和内部调节层的旧路径，继续把文档投影出的变换交给采样器（`packages/studio_sdk/lib/studio_sdk.dart` 3989、4022–4028 行）。本切片不改这些路径。
   - 根序列自带的运动蒙版、根调节层蒙版和根序列转场已有实现，只复用，不重建。
5. **产品快照透传**：`packages/studio_editor_ui/lib/reachable_document_clip_ids.dart` 已递归采集内部片段的调色、调节层、蒙版和重定时。`transform2d` 本身保存在同一份工程文档的 `effects` 中，预览读 `liveDocument()`，导出读 `fixedProjectJson`。
6. **历史快照解析**：`NP._resolveChildSequence`（221–322）已按 `source.version` 和 `retainedSources` 解析历史文档，并校验 1 MiB 上限、哈希、来源和版本。历史文档通过投影层的 `sourceDocumentJson` 返回；它不是持久化在 `source` 中的字段。

### 1.2 已定规则（直接沿用）

- 深度、循环、半开时间区间、停用条目跳过、调节层只作用于所在序列且位于其下方的轨道，全部沿用 ②-c1。
- 采样前完成全部校验；失败时所有轨道的采样次数均为 0。即使透明度为 0 或容器完全移出画布，非法 LUT 仍抛 `CLIP_COLOR_GRADE_LUT_INVALID`。
- 透明像素规范：`alpha == 0` 的新生成像素写为 `(0,0,0,0)`；透明度缩放 `((a * opacityQ16) + 32768) >> 16`；层内混合使用 `_composeStraightAlphaOverRgba`。
- 根序列透明背景（`a != 1`）继续由 `parseOpaqueSequenceBackgroundRgba` 拒绝为 `TIMELINE_BACKGROUND_UNSUPPORTED`。复合片段**内部**已支持的透明/半透明背景保持不变。
- 不把字幕或标记烧进 MP4 或基础预览帧；不默认启用 limiter；不触碰音频 PulseAudio 路径、`syncLock`、跨端/RTC 协议。
- ②-c1 规划中针对当时范围列出的拒绝项，是该切片的临时边界。用户已明确没有需要冻结的功能，因此本文把这些能力拆成待处理切片；在对应切片合入前，当前代码仍明确报错，不静默丢弃效果。

### 1.3 真实缺口

| 缺口 | 基线代码位置 |
|---|---|
| 离屏复合容器的非恒等或带关键帧 `transform2d` 被拒绝 | `S1._refuseOpaqueInnerOuterTransform` 2964–2981；根容器调用 2734；中间容器调用 2843 |
| 嵌套路径 `motionMask` | `S1._refuseCompoundPathUnsupportedEffects` 2310；`_refuseNestedSnapshotEffects` 3449 |
| 嵌套蒙版调节层 | `S1._validateCompoundInnerAdjustmentClip` 2384–2386；根上轨蒙版调节层位于复合片段上方时 `S1._compoundRootAdjustmentAbove` 3368–3375 |
| 嵌套转场 | `NP._requireNoNestTransitions` 368–407；`S1._admitCompoundGradeTrack` 2570–2581 |
| 历史 snapshot pin 上的调色与调节层 | `S1._admitCompoundGradeTrack` 2631–2634、2680–2692、2716–2718；`S1._buildCompoundInnerSteps` 2821–2823（仅检查 `src['sourceDocumentJson']`，实际历史引用以 `source.version` 表示） |

## 2. 切片拆分

考虑过三种方案：一次实现全部四类能力（评审面过大，且蒙版、转场、历史文档的语义彼此不同）；先做历史快照（用户可感知价值较低且需处理跨文档 ID）；先做容器变换（覆盖画中画、整体缩放和旋转入场等高频剪辑操作，可完全基于现有离屏树）。**采用第三种。**

| 切片 | 范围 | 依赖 |
|---|---|---|
| **②-c3-a（首个可编码切片，本文详述）** | 现有离屏复合合成路径上，深度 2..8 的根容器与中间容器静态及 `hold`/`linear` 关键帧 `transform2d` 离屏仿射变换 | ②-c1，已合入 |
| **②-c3-b** | 嵌套路径叶子与容器的 `motionMask`；嵌套蒙版调节层及复合片段上方的根上轨蒙版调节层；调节层自身 `transform2d` | ②-c3-a |
| **②-c3-c** | 嵌套内部线性叠化 `dissolve` | ②-c3-a；可与 ②-c3-b 分别规划，但编码同一 `S1` 文件时串行 |
| **②-c3-d** | 其余嵌套转场（luma wipe、push、slide、wipe、dip to color、iris、clock wipe、zoom）、根序列上参与转场的复合片段、复合片段上方根调节层转场 | ②-c3-c |
| **②-c3-e** | 历史 snapshot pin 的调色与调节层，并接入此前已实现的变换、蒙版和转场 | ②-c3-a；建议在 ②-c3-b/c/d 后实施 |
| **②-c3-f** | 组合错切（`NEST_TRANSFORM_SHEAR`）的离屏支持，以及无调色复合片段、旧单叶路径中与离屏路径不一致的变换统一核对 | ②-c3-a |
| **②-c3-g** | 嵌套 0 号底轨调节层、I-007 嵌套变速 | 独立评估时间映射；保留在总队列 |

每个后续切片都按同一流程单独审核。并行中的 **②-c2**（多层复合片段进入、面包屑与跨层撤销重做）仍由 `packages/studio_editor_ui` 与 `packages/studio_store` 负责，本文不占用其文件。

### 2.1 后续切片的固定语义（保留，不属于首片编码）

- **②-c3-b**：叶子先完成既有采样、调色和适配，再按 `leafLocalTime` 调用 `applyClipMotionMaskToRgba8`，最后乘叶子透明度。容器在本层调色后、容器变换前，按容器局部时间应用蒙版，使蒙版随容器一起移动。容器蒙版覆盖其内部背景。内部蒙版调节层复用 `blendClipAdjustmentLayerRgba8` / `applyClipAdjustmentLayerToRgba8`，蒙版 0 处逐字节保留原像素；只影响本序列下方轨道。准入时收集完整路径上已准入的蒙版 ID，替代当前全局拒绝。根上轨蒙版调节层使用根时间。不支持的旧记录只在对应新实现完成前报错。
- **②-c3-c / ②-c3-d**：新增 `_CompoundInnerTransitionStep`。转场在其所属序列内，分别渲染左右两侧完整子树，再按该序列时间混合，结果作为该轨道的一个步骤参与自底向上合成，因此上方调节层作用于转场结果。叠化窗口为 `[cut - before, cut + after)`，进度 `(u - (cut - before)) / (before + after)`。需要为 `resolveNestedVideoLayersAt`、`validateNestedClipForRender` 和 `resolveNestedExportAssetRefs` 增加仅由离屏渲染开启的准入选项，默认调用者保持原行为；导出素材引用必须同时收集左右两侧。缺少手柄素材时保持 `missingHandlePolicy` 的既有拒绝。
- **②-c3-e**：为每个递归节点携带所属文档上下文。沿用 `_resolveChildSequence`，在 `packages/studio_document` 增加导出的只读解析入口，保证版本、哈希与来源校验只有一份。历史子树读取历史序列、背景、效果和素材；容器自身的调色和变换仍来自父文档中的该容器。若历史与当前文档存在相同 ID 但内容不同，以「文档版本 + 完整路径」区分节点，不能把当前文档内容替换进历史画面，也不能静默套用错误配置。隔离采样副本保留原始 pin 引用，使采样器继续从历史文档解码。缺少历史字节时沿用 `RESOURCE_BYTES_MISSING` / `NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED`，不回退到当前版本。导出任务的 `fixedProjectJson` 与历史序列 pin 是两个不同概念，测试分别覆盖。
- **②-c3-f**：父容器非等比缩放叠加子容器旋转会产生错切。当前 `composeTransform2d` 在投影阶段抛 `NEST_TRANSFORM_SHEAR`。后续为 `TimelineVideoGraph` 增加默认关闭的离屏投影选项，允许这类组合，仅保留合法的通用矩阵；首片的逐容器渲染算法不依赖把组合结果分解回 7 个参数。导出资产枚举需同步。

## 3. 首片 ②-c3-a 技术设计

### 3.1 适用范围

适用于当前进入离屏合成器的非历史复合片段（`_CompoundGradePlan.innerBackgroundRgba8 != null`）：
- 深度 ≥ 3；
- 含内部调节层；
- 有路径调色，且存在内部背景或多个叶子。

包括多轨工程中位于复合片段上方的根调节层：该调节层作用于变换后的容器画面。

不改变以下路径：`_admitCompoundGradeTrack` 在 2568 或 2702 行返回 `null` 的旧路径；2703–2712 行返回的单叶快速路径；停用容器整棵子树跳过的行为。这些旧路径的统一核对保留在 ②-c3-f。

### 3.2 数据结构

在 `S1` 中修改：

1. `_CompoundInnerNestedStep` 增加字段 `final Map<String, double>? transform2d;`，构造参数为可选 `this.transform2d`。保存该中间容器在本帧的自身变换；几何恒等时为 `null`。
2. `_CompoundGradePlan` 增加两个记录字段：
   - `Map<String, double>? rootTransform2d`：根容器本帧自身变换；
   - `bool offscreenContainerTransforms`：整棵树是否存在需要由离屏合成接管的容器变换。
   2704 行快速路径返回 `rootTransform2d: null, offscreenContainerTransforms: false`。

3. 为 `_renderCompoundNodeRgba` 增加命名参数 `required bool offscreenContainerTransforms`，由 `_renderInnerCompositedCompound` 传入并递归传递。根容器变换只在 `_renderInnerCompositedCompound` 返回根节点结果后应用一次。

### 3.3 求值与准入

新增私有辅助函数：

```dart
static Map<String, double>? _compoundContainerTransform(
  Map<String, dynamic> docJson,
  Map<String, dynamic> clip,
  Q localTime,
) {
  final p = clipTransform2d(docJson, clip, localTime);
  if (p == null) return null;
  if (p['translateX'] == 0 &&
      p['translateY'] == 0 &&
      p['scaleX'] == 1 &&
      p['scaleY'] == 1 &&
      (p['rotationDeg']!.remainder(360.0) == 0)) {
    return null;
  }
  return p;
}
```

若角度为 360 的整数倍，且平移为 0、缩放为 1，几何上就是恒等，锚点不同也不改变结果。

- 2734 行：对根容器调用 `_compoundContainerTransform(docJson, compound, l0)` 保存结果。
- 2843 行：对中间容器调用 `_compoundContainerTransform(docJson, clip, localTime)`，写入 `_CompoundInnerNestedStep`。
- 2405 行：内部调节层继续调用 `_refuseOpaqueInnerOuterTransform`，其非恒等变换留给 ②-c3-b。
- `clipTransform2d` 会校验全部关键帧，包括当前帧之外的关键帧。重复变换、非法参数继续抛既有错误。
- `offscreenContainerTransforms`：遍历已收集的 `compoundIds`，在文档序列中找到对应容器片段。只要任一容器存在启用的 `transform2d`，并且该效果有关键帧或当前值几何上非恒等，即为 `true`。有关键帧的容器即使当前帧恰为恒等，也保持同一种采样隔离方式，避免动画跨过恒等帧时切换路径。
- 所有求值发生在首次 `previewLayerDocumentAt` 之前。多轨继续使用 `_precheckCompoundGradesMultiTrack`，任一轨道失败则所有轨道 0 采样。

### 3.4 隔离采样：每层变换只应用一次

给 `_isolateRecursiveLeafDoc` 增加可选命名参数 `bool stripContainerTransforms = false`。现有参数保持不变。

当 `offscreenContainerTransforms == true` 时，`_renderCompoundNodeRgba` 在隔离叶子时传入 `true`。容器集合为 `rootCompoundId` 加上 `hops` 中除最后一个叶子以外的全部 `clipId`。在深拷贝副本中，按这些容器的 `effectIds` 找出 `type == 'transform2d'` 的效果，从 `effects` 和对应 `effectIds` 同时删除。与现有透明度剥离合并到同一个删除集合，复用 3079–3121 行的引用清理。

- 保留目标叶子自身的 `transform2d`。叶子变换仍由采样器只应用一次。
- 保留原有透明度剥离、背景清空和轨道隔离。
- `offscreenContainerTransforms == false` 时，隔离副本与 ②-c1 完全一致，保证既有工程逐字节不变。
- 原始文档和导出快照不被修改。

### 3.5 坐标与重采样

与 `NP.composeTransform2d` 和 `packages/studio_document/lib/s5_still_alpha_effects.dart` 使用同一坐标系：x 向右、y 向下，原点在画布左上角；`translateX/Y` 单位为画布像素；正角度在屏幕上为顺时针。设 `W = outputWidth`、`H = outputHeight`：

```text
ax = anchorX * W
ay = anchorY * H
rad = rotationDeg.remainder(360) * pi / 180

正向：
X = ax + translateX + cos(rad) * scaleX * (x - ax) - sin(rad) * scaleY * (y - ay)
Y = ay + translateY + sin(rad) * scaleX * (x - ax) + cos(rad) * scaleY * (y - ay)

逆向（目标像素中心 X+0.5, Y+0.5）：
dx = X + 0.5 - translateX - ax
dy = Y + 0.5 - translateY - ay
u = ( cos(rad) * dx + sin(rad) * dy) / scaleX + ax - 0.5
v = (-sin(rad) * dx + cos(rad) * dy) / scaleY + ay - 0.5
```

新增私有函数：

```dart
static Uint8List _transformCompoundContainerRgba({
  required Uint8List rgba,
  required int width,
  required int height,
  required Map<String, double>? transform2d,
})
```

算法：
1. `transform2d == null` 时直接返回原缓冲区。
2. 检查 `rgba.length == width * height * 4`，不符抛 `S5_TRACK_STACK_SIZE_MISMATCH`。分配新的 `Uint8List`。
3. 对每个目标像素计算 `u, v`。若坐标与最近整数的差小于 `1e-9`，吸附到该整数，消除 90° 整数倍旋转的浮点误差。
4. `ix = u.floor()`、`iy = v.floor()`，取四个邻点。画布外邻点视为透明 `(0,0,0,0)`；权重为 0 的邻点跳过。
5. 若某个邻点权重恰为 1，直接复制该像素；源像素 alpha 为 0 或越界则写 `(0,0,0,0)`。这样整数平移和 90° 整数倍旋转不产生颜色舍入。
6. 其余情况使用线性光、预乘 alpha 双线性插值：
   - `w = wx * wy * srcA / 255`；源 alpha 为 0 时跳过；
   - `alphaAcc += w`；
   - `acc[c] += decodeBt709(src[c]) * w`；
   - `outA = (alphaAcc * 255).round().clamp(0, 255)`；
   - `outA == 0` 写 `(0,0,0,0)`，否则颜色写 `encodeBt709(acc[c] / alphaAcc)`。
   - `decodeBt709` 与 `encodeBt709` 已由 `packages/studio_document/lib/s5_video_track_stack.dart` 导出。
7. 超出当前容器画布的内容被裁掉，移走后空出的区域为透明，露出父层内容。每一层使用自身矩形画布边界，对应 Premiere 嵌套序列和 After Effects 未开启「折叠变换」的预合成。被内层裁掉的内容不会被外层恢复。

缩放范围沿用 `validateTransform2d`：`0.000001 <= scale <= 100`，负缩放和镜像不在当前 schema 的可渲染范围内，不新增字段。投影阶段已有的组合缩放越界和 `NEST_TRANSFORM_SHEAR` 错误保持不变；错切由 ②-c3-f 处理。

### 3.6 合成顺序

对每个容器：
1. 初始化本层内部背景；
2. 自底向上合成叶子、子容器和本层调节层；
3. 应用本层容器调色一次；
4. 应用本层容器 `transform2d` 一次；
5. 中间容器单次应用自身组透明度，叠入父画布；根容器的组透明度仍由根栈单次应用。

中间容器的变换在其父层调节层之前完成，因此父层调节层作用于变换后的位置；子容器内部的调节层先完成，再随容器整体变换。停用某个变换效果等同于没有该变换。DAG 中同一子序列被不同容器引用时，各容器使用自己的变换。

可由变换、蒙版等后续算子插入的固定位置是第 3 步之后、第 5 步之前。

### 3.7 预览、导出与数据入口

- 用户在现有画面属性中修改复合片段的位置、缩放、旋转或关键帧，写入工程文档 `effects`。预览从活动文档读取；导出任务从启动时冻结的 `fixedProjectJson` 读取。两者共用 `_admitCompoundGradeTrack` 和 `_renderInnerCompositedCompound`。
- 单轨入口 `S1.call`（457–477 行）与多轨入口 `_composeStackedVideoTracks`（3946–3961 行）都调用同一 `_renderInnerCompositedCompound`，因此单轨和多轨同时生效。
- Agent 时间线路由若写入同一 `transform2d` 文档效果，自动得到相同渲染结果；本切片不新增 Agent 命令。
- 工程保存、归档和跨端打开沿用现有 schema，无迁移。渲染器不缓存跨帧状态，撤销/重做后下一帧直接按对应文档渲染。

## 4. 剪映与 Adobe 的功能规划对齐

| 用户操作 | 剪映 / CapCut | Adobe Premiere Pro / After Effects | Studio 渲染契约 |
|---|---|---|---|
| 缩放、移动、旋转复合片段 | 选中复合片段，在「画面 → 基础」调整缩放、位置、旋转；整体作用于内部所有轨道 | Premiere「效果控件 → 运动」作用于整个嵌套序列；AE 变换预合成图层 | 整个离屏容器一起变换，包括内部背景；不改写内部片段自己的参数 |
| 画中画 | 复合片段缩小后叠加在上层轨道，周围露出下层画面 | 上层嵌套序列缩小后与下方轨道合成 | 变换后空出的区域透明；多轨合成露出下方轨道，单轨露出根背景 |
| 进入内部继续编辑 | 双击进入复合片段，内部位置仍以内部画面为准 | 打开嵌套序列或预合成，内部坐标独立 | 内部叶子变换在容器局部坐标中先应用；外层变换在返回父层前应用 |
| 关键帧动画 | 位置、缩放、旋转可打关键帧，拖动播放头逐帧预览 | 运动属性关键帧；子合成跟随父级时间 | 按容器局部时间求值；修剪起点或 `sourceRange` 偏移后仍使用既有时间映射 |
| 锚点 | 旋转、缩放围绕画面中心 | AE 可调整 Anchor Point | 默认锚点 `(0.5, 0.5)`，支持现有归一化锚点 |
| 停用效果或片段 | 关闭片段或重置画面效果 | 关闭效果开关或隐藏图层 | 停用变换效果即旁路；停用容器跳过整棵子树 |
| 调节层 | 内部调节层只影响复合片段内部；外部调节层影响其下方画面 | Adjustment Layer 作用于所在序列下方图层 | 内部调节层先于容器变换；父层调节层在容器变换之后 |
| 撤销/重做与导出 | 一次拖动为一步撤销；导出与预览一致 | 撤销恢复变换；渲染队列使用相同合成参数 | 不新增历史栈；同一文档数据驱动预览和导出。界面撤销会话归 ②-c2 |
| 蒙版（后续 ②-c3-b） | 蒙版跟随片段移动、缩放 | 图层蒙版位于图层空间 | 容器局部坐标先做蒙版，再做容器变换 |
| 转场（后续 ②-c3-c/d） | 内部相邻片段之间添加转场 | 嵌套序列内部转场只作用于该序列 | 在所属序列内混合两侧完整画面 |
| 历史版本（后续 ②-c3-e） | 恢复历史草稿应看到当时内容 | 项目版本/替换素材保持引用一致 | 固定到历史版本的内容不随后续编辑变化 |

### 平台差异

| 平台 | 本切片行为与验证 |
|---|---|
| Linux | 共用 `S1NativeCpuFrameSource`；本切片在云端 Linux 运行定向与串行回归测试 |
| Windows、macOS | 共用同一纯 Dart 算法和工程数据；桌面鼠标编辑产生的参数不改变渲染公式。本切片不宣称桌面原生库或真机验收 |
| iOS、Android | 共用同一算法；触控缩放产生的参数同样写入 `transform2d`。不新增额外画布分辨率或移动端专用渲染分支 |
| Web | 新增代码不引入 `dart:io`。不修改 `apps/studio_web`；Web 端真实 WASM 导出若走独立路径，需在后续 Web 验收中核对，不把本次 Linux 结果当作 Web 通过。Web 优先级较低但保留 |

阿拉伯语等 RTL 只影响界面布局，不镜像视频画面的 x 坐标。本切片不新增界面文案或颜色；后续界面接入时使用 5 语种和多皮肤动态令牌。

## 5. 精确文件清单与冲突边界

### 5.1 首片严格 6 个文件

1. **修改** `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：第 3 节的数据字段、准入、隔离采样和逐层变换。文件顶部已有 `import 'dart:math' as math;`。
2. **新增** `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_container_transform_20270101_test.dart`：T1–T7。
3. **同步既有测试** `packages/studio_sdk/test/preview_export_consistency/group_b_pec_recursive_compound_clip_grade_20270101_test.dart`
   - 1777–1783 行 T5 第 3 项「Intermediate non-identity transform2d」：`nest-inner` 的 `translateX: 12` 会把 8×8 容器完全移出画布。改为正向渲染：单轨输出等于根背景 `_rootStack`，并另加 `translateX: 2` 的可见正向断言。同时新增一个拒绝用例：给 `nest-inner` 设置合法变换，并给 `adj-grand` 添加蒙版调节层，断言采样前拒绝且 0 采样。
4. **同步既有测试** `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`
   - 1075–1135 行 T3：组名中的拒绝描述改为离屏变换；`1120` 行测试改为正向测试。`translateX: 1.5` 的外层变换与第 3.5 节独立参考结果比较；两个恒等关键帧的结果与无变换结果逐字节一致。单轨、多轨都覆盖。
   - 1575–1601 行「T5: invalid multi-leaf compound on second track prevents sampling first track」：保留第二轨外层变换，并叠加内部叶子的深层 `motionMask`（`clipMotionMasksByClipId`），使该用例继续验证第二轨不被当前切片支持的效果会阻止第一轨采样，且采样次数为 0。
5. **同步既有测试** `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`
   - 1307–1330 行 `T5: outer non-identity transform rejected ($mode)`：改为正向测试。`translateX: 0.2` 必须成功，并与独立参考像素比较；恒等关键帧输出必须等于静态恒等输出。保留静态恒等断言。
   - 1360–1374 行 `T5: unsupported compound on second track prevents sampling first track`：保留 `nest-1` 的 `translateX: 2.0`，给同一复合片段路径添加仍未支持的 `motionMask`，继续断言第一轨之前即失败且 0 采样。该辅助函数对蒙版参数的现有用法见同文件 1295–1305 行。
6. **更新规划记录** `docs/plans/2027-01-01-group-b-pec-nested-container-effects-r1.md`：编码后只追加 RED/GREEN 实测证据和修改记录。

保持不变的既有断言：
- `packages/studio_sdk/test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart` 1393–1403 行：内部调节层自身的非恒等/关键帧变换，留给 ②-c3-b，首片保留拒绝。
- 同批测试中的内部叶子变换正向断言、循环、超深度、转场、蒙版和历史快照断言均保留。

### 5.2 并行切片避让

首片只改上述 6 个文件。不改 `packages/studio_document` 生产代码、共享 barrel、`packages/studio_editor_ui`、`packages/studio_store`、`apps/studio_web` 或原生 C++。

避让对象：
- C48：`offline_media_relink_panel`、`streaming_archive_panel`、`inspector_file_lut_push_controls`；
- X50/X51：`cross_device*`；
- M61：`sequence_background_rgba_strip`、`professional_keymaps`、`live_filter_preview`、`inspector_basic_color_mix_controls`；
- A47（已合入）：`workbench_editing_bay_components`、`studio_workbench_timeline`、`studio_workbench_monitor`、`project_inspector`；
- PEC ②-c2：`packages/studio_editor_ui` 与 `packages/studio_store` 的多层复合片段编辑；
- 另一独立 bot 账号认领的商业化 UI、快捷键、预览画布变换引导等轨道。

编码前和合入前再次获取远端并核对 `docs/plans/HANDOFF.md`。若另一账号届时认领了 同一 `S1` 文件，停止重复开发并重新协调。

## 6. 纯 RED → GREEN 测试矩阵

### 6.1 夹具

新增测试文件复制 `group_b_pec_recursive_compound_clip_grade_20270101_test.dart` 第 1–795 行中所需的私有夹具（文档构建、渲染对、调色参考、根栈参考），并在新文件内扩展变换辅助函数。不新增共享测试文件，也不修改旧测试的辅助函数。

基准工程：8×8、10 fps、时长 4 秒，采用旧递归测试 T1（800–893 行）的结构：
`sequence-main → nest-outer → seq-mid → nest-inner → seq-grand`。
- `seq-grand`：`leaf-v1`、 `leaf-v2`；
- `seq-mid`：下层 `leaf-mid-sib`，上层 `nest-inner`；
- 单轨根序列只有 `nest-outer`；多轨根序列下层增加 `root-base`。

变换效果 JSON 使用旧多叶测试 602–660 行的格式：`type: 'transform2d'`、`pluginVersion: '1.0.0'`、`version: '1'`、`owner: {kind: 'clip', id: ...}`，参数以 `identityTransform2d` 为基础覆盖，并加入对应片段的 `effectIds`。

新测试中的参考变换独立实现第 3.5 节公式，不调用生产私有函数。采样器记录每次收到的隔离文档 JSON，用于检查容器变换已剥离、叶子变换仍保留。每个正向用例分别跑单轨和多轨，预览与 `fixedProjectJson` 导出逐字节比较，并确认原文档 JSON 不变。

### 6.2 矩阵

| 编号 | 输入与操作 | 预期 |
|---|---|---|
| **T1 中间容器整数平移与背景** | `seq-grand` 为半透明背景；`nest-inner` 设 `translateX: 2`；根和叶子分别调色 | `seq-grand` 连同半透明背景整体右移 2 像素；左侧露出 `seq-mid` 的背景和下层 `leaf-mid-sib`；与参考结果 0-LSB 一致。隔离文档中不含容器变换 |
| **T2 根容器缩放、旋转与锚点** | 分别测试根容器 `scaleX = scaleY = 0.5`、`rotationDeg: 90`、非中心锚点 `anchorX: 0, anchorY: 0` 配合 `scaleX: 2, scaleY: 1` | 0.5 缩放形成居中的小画面；+90° 把左上区域转到右上区域；非中心锚点按公式定位。另用非方形 8×4 画布验证锚点分别乘宽和高 |
| **T3 多层组合与叶子变换** | `nest-inner` `translateX: 2`，`nest-outer` 以中心为锚点 `scaleX = scaleY = 0.5`；另一组给 `leaf-v2` 加自身变换、`nest-inner` 设 `translateY: 1` | 先内后外，各应用一次；采样器收到的隔离文档保留 `leaf-v2` 变换。只存在叶子变换时，隔离结果与现有行为一致 |
| **T4 关键帧与局部时间** | `nest-inner` 在 `seq-mid` 中起点为 0；根容器裁剪使 `sourceRange.start` 非零。`nest-inner.translateX`：局部时间 0 → 0，2 秒 → 4，`linear`；另测 `hold` | 按容器局部时间求值；起点、中点 0.5 像素、终点正确；`hold` 在下一关键帧前保持前值。恒等关键帧输出等于无变换输出。停用变换效果等于无变换 |
| **T5 调节层、透明度与分数边缘** | `seq-grand` 内上轨调节层；`seq-mid` 中位于 `nest-inner` 上方的调节层；根上轨调节层；中间容器透明度 0.5、根容器透明度 0.5；`nest-inner` `translateX: 0.5` | 内部调节层随容器移动，父层和根层调节层作用于移动后的画面；每层透明度只乘一次；不透明红色与透明绿色相邻时，分数边缘不出现绿色污染；完全透明区域为 `(0,0,0,0)` |
| **T6 边界失败与兼容** | 深度 8 合法链，每层交替设置平移；同一子序列由两个容器 DAG 引用；第二根轨道上的容器设置非法关键帧（例如关键帧时间不在帧网格）；容器完全移出画布且带非法 LUT；容器带蒙版；历史 pin | 深度 8 和 DAG 正常；非法关键帧沿用 `KEYFRAME_NOT_ON_FRAME`；非法 LUT 抛 `CLIP_COLOR_GRADE_LUT_INVALID`；蒙版抛现有不支持错误；历史 pin 保持现有错误。所有失败用例单轨与多轨均 0 采样。无容器变换、静态恒等、仅改变锚点的恒等变换与原输出逐字节一致 |
| **T7 撤销重做与导出冻结** | 同一 `S1NativeCpuFrameSource` 依次渲染 A（无变换）、B（嵌套变换 + 关键帧）、A、B；导出固定为 B 后把活动文档改为 A | 两次 A、两次 B 分别逐字节一致；导出仍为 B；预览显示 A |

T2 的非方形画布需要同步设置根项目和各序列的 `canvasW`、`canvasH`。若构造夹具时文档解析器先拒绝某个非法值，测试应准确断言该既有错误，并继续断言 0 采样；不得删除该失败场景。

### 6.3 执行步骤

- [x] **步骤 1**：只新增测试文件，编写 T1–T7。同步修改第 5.1 节三份既有测试中的断言，仍不修改 `lib/`。
- [x] **步骤 2**：在 `packages/studio_sdk` 运行纯 RED：
  ```bash
  timeout 120 dart test --concurrency=1 --timeout=30s test/preview_export_consistency/group_b_pec_compound_container_transform_20270101_test.dart
  ```
  预期退出码 1；T1–T5、T7 因现有 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` 出现运行期断言/异常失败。T6 中新增的深度 8 与 DAG 正向部分同样失败，负向部分可保持通过。编译错误不算有效 RED，须先修正测试。
- [x] **步骤 3**：按第 3 节实现 `S1`，每个数据字段和函数名称保持一致。
- [x] **步骤 4**：重跑同一命令，预期 T1–T7 全部通过。
- [x] **步骤 5**：运行下面的静态分析和串行回归。
- [x] **步骤 6**：把实测结果追加到本文修改记录，仅提交第 5.1 节文件，作者为 `Grok Bot <grok-bot@example.invalid>`，然后提交 4/4 代码复测。

### 6.4 静态分析与逐文件串行回归

在 `packages/studio_sdk`：

```bash
timeout 120 dart analyze lib/s1_native_cpu_frame_source.dart test/preview_export_consistency/group_b_pec_compound_container_transform_20270101_test.dart test/preview_export_consistency/group_b_pec_recursive_compound_clip_grade_20270101_test.dart test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart
```

预期 `No issues found!`。以下每个文件单独运行，前一个结束后再运行下一个：

```bash
for f in \
  test/preview_export_consistency/group_b_pec_compound_container_transform_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_recursive_compound_clip_grade_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart \
  test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart \
  test/group_b_i007_step2_nest_render_sdk_20261230_test.dart \
  test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart \
  test/preview_export_consistency/group_b_pec_adjustment_layer_full_grade_20261231_test.dart \
  test/preview_export_consistency/group_b_pec_upper_adjustment_geometric_transitions_20270101_test.dart \
  test/transform_keyframe_render_test.dart; do
  timeout 120 dart test --concurrency=1 --timeout=30s "$f" || break
done
```

循环中任一文件失败即视为回归失败，修复后重新运行失败文件及受影响文件。上述 11 个文件均须退出码为 0。随后只读运行产品快照回归，不修改 UI 文件：

```bash
cd /workspace/studio-jiujiu-pec-nested-container-effects-20270101/packages/studio_editor_ui
timeout 120 flutter test --no-pub --concurrency=1 test/group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart
```

该产品回归只读运行，确认现有产品快照仍能到达渲染器。

## 7. Studio 全局总清单（完整保留）

- **组 A（2026-12-18 五项）**：
  1. Undo/Redo（含面板会话与剪映交互对齐）；
  2. Agent 时间线路由；
  3. 跨端工程互通与归档；
  4. 后台任务中心；
  5. 全量测试（待全部功能与 UI 收口后执行）。
- **组 B（四项主线）**：
  1. 时间线预览与导出一致（PEC），包括并行的 ②-c2、本 ②-c3 全部子切片，以及桌面/WASM 像素一致性验收；
  2. 美术设计与商业化 UI 工作台；
  3. 音频 / 字幕 / 跨端三条专项线收口；
  4. 六端全量可视化交互测试：iOS、Android、Windows、Linux、macOS、Web 各 ≥10000 条互不相同、覆盖全量功能的真实可视化交互用例；先完成跨平台用例设计目录，再按平台分别落地和执行。等待其他功能与 UI 工作完成后再继续，避免返工。Web 降低优先级，但不删除、不标为通过。
- **2026-12-31 两项商业化总清单**：
  1. 全站多语言接入：将 `studio_i18n_a11y` 5 语种 `zh-CN`/`en`/`ja`/`es`/`ar` 与 RTL 逐步接入主工作台及各面板，替代硬编码文案；
  2. 多皮肤动态令牌：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 `EditingBayTokens` 静态色值升级为可动态切换的 ThemeExtension / 令牌层。

## 8. 修改记录

- **R1（2027-01-01，基线 `d19288ca2e1f15ddd828b5ebc410ac69847bf351`）**：新建纯规划。依据 ②-c1 已合入代码区分已实现能力与剩余缺口；选择容器 `transform2d` 离屏仿射变换作为首个可编码切片 ②-c3-a；将其余蒙版、嵌套转场、历史快照、组合错切等保留为 ②-c3-b 至 ②-c3-g；列出 6 个文件、既有断言同步、T1–T7、串行回归、剪映与 Adobe 对齐、平台差异和完整总清单。未编写或运行测试，未修改生产代码。

- **R2（2027-01-01，编码实现 ②-c3-a，基于规划提交 `2b3dbade526c975119186a518cecc8532294190c` / 基线 `d19288ca2e1f15ddd828b5ebc410ac69847bf351`）**：在获得字幕导出、音频、跨端、美术设计 4/4 纯规划审查同意后，严格按纯 RED → GREEN 实现首个切片 ②-c3-a（严格 6 文件，未触碰 `packages/studio_document`、`packages/studio_editor_ui`、`packages/studio_store`、`apps/studio_web` 或原生 C++）：
  - **纯 RED 实测**（未改 `lib/` 前运行 `group_b_pec_compound_container_transform_20270101_test.dart`）：退出码 `1`，零编译错误，`+0 -23` 全部为真实运行期失败（旧拒绝路径 `UNSUPPORTED_EDIT_TECHNIQUE at NEST_SNAPSHOT_EFFECT_UNSUPPORTED`）。
  - **实现要点（`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`）**：
    - `_CompoundInnerNestedStep` 新增可选 `transform2d`；`_CompoundGradePlan` 新增 `rootTransform2d` 与 `offscreenContainerTransforms`（快速路径返回 `null` / `false`）。
    - 新增 `_compoundContainerTransform`、`_hasOffscreenContainerTransforms`、`_transformCompoundContainerRgba`（第 3.5 节逆向双线性线性光预乘 alpha 重采样，含 `1e-9` 整数吸附、权重 1 精确复制、`alpha==0` 写 `(0,0,0,0)` 与越界裁切）。
    - `_isolateRecursiveLeafDoc` 新增 `bool stripContainerTransforms = false`，剥离 `rootCompoundId` 及非叶容器上的 `transform2d`，保留叶子自身 `transform2d`。
    - `_renderCompoundNodeRgba` 与 `_renderInnerCompositedCompound` 在本层调色后、本层组透明度前各应用一次容器变换；内部调节层自身变换仍保留拒绝（留给 ②-c3-b）。
  - **GREEN 与静态分析实测**：
    - `dart analyze`（5 份 Dart 文件）：`No issues found!`（退出码 `0`）。
    - `group_b_pec_compound_container_transform_20270101_test.dart`（T1–T7）：`+23: All tests passed!`（退出码 `0`）。
  - **11 份 `packages/studio_sdk` 逐文件串行回归实测（全部退出码 `0`，合计 `194` 通过、`0` 失败、`1` 跳过）**：
    1. `group_b_pec_compound_container_transform_20270101_test.dart`：`+23`（exit 0）
    2. `group_b_pec_recursive_compound_clip_grade_20270101_test.dart`：`+6`（exit 0）
    3. `group_b_pec_compound_clip_inner_adjustment_20270101_test.dart`：`+19`（exit 0）
    4. `group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`：`+22`（exit 0）
    5. `group_b_pec_compound_clip_color_grade_20261231_test.dart`：`+40`（exit 0）
    6. `group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`：`+67`（exit 0）
    7. `group_b_i007_step2_nest_render_sdk_20261230_test.dart`：`+3`（exit 0）
    8. `clip_adjustment_layer_compositor_pec_20261231_test.dart`：`+3`（exit 0）
    9. `group_b_pec_adjustment_layer_full_grade_20261231_test.dart`：`+5`（exit 0）
    10. `group_b_pec_upper_adjustment_geometric_transitions_20270101_test.dart`：`+6`（exit 0）
    11. `transform_keyframe_render_test.dart`：`+0 ~1: All tests skipped.`（exit 0）
  - **只读产品快照回归（`packages/studio_editor_ui/test/group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart`，未改动 UI 文件）**：`+35 -1`（退出码 `1`）。唯一失败项为基线 `d19288ca` 已存在的 `T4: recursive compound nest collects inner clips but refuses rendering`（该 2026-12-31 旧测试仍断言递归复合片段拒绝渲染，而 ②-c1 已开启递归复合片段渲染）；其余 35 项全部通过。因本切片严守 6 文件边界，不越界修改 `packages/studio_editor_ui`，留待独立 UI 测试同步切片处理。
  - **诚实声明**：仅覆盖云端 Linux 编码前 RGBA 静态分析与串行 Dart 测试；不宣称物理真机验收、桌面 `libstudio_media.so` / 真实 `studio_media.wasm` 最终链接产物像素 0-LSB、付费接口、模型权重下载、商店发行、六端全量可视化交互测试通过、I-023 关闭、默认导出启用 limiter、直接 RTC 可用、任意 ASS 无损往返，或 PEC 整体达成。后续切片 ②-c3-b..g、组 A、组 B 与 2026-12-31 两项商业化总清单完整保留。
