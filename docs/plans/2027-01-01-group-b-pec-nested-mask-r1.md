# 组 B #1（PEC）切片 ②-c3-b：嵌套路径运动蒙版与蒙版调节层 — 纯规划 R1

> **流程**：遵循 `docs/studio/DEVELOPMENT-PROCESS.md`，使用 Superpowers `brainstorming` 与 `writing-plans`。本次只新增本规划。字幕导出、音频、跨端、美术设计 **4/4 独立只读审查同意**后，才按纯 RED → GREEN 编码；代码再经 4/4 复测后合入 `feat/studio-foundation-20261125`。不合入 `main`。
> **基线**：`6142df5535d3a7206c50c0b44df0c78482356159`。已 `git fetch` 并只读核对远端及 `docs/plans/HANDOFF.md`；②-c3-a（`2e28f278`，合并 `6dd0a9a0`）已完成并释放 `S1`。
> **认领**：啾啾，`/workspace/studio-jiujiu-pec-nested-mask-20270101`，分支 `jiujiu/pec-nested-mask-20270101`。共享检出正在合并 A48 与 PEC ②-c2-a，因此本提交不改 `HANDOFF.md`；由合并方在下次更新台账时，于「## 当前有效规划」之前登记本切片。
> **诚实口径**：本文及后续本地验证仅限云端 Linux 编码前 RGBA 静态分析与串行 Dart 测试。不宣称物理真机、桌面 `libstudio_media.so` 或真实 `studio_media.wasm` 像素 0-LSB、Web 导出、付费接口、模型权重、商店发行、六端全量测试通过，不宣称 PEC 整体达成、I-023 关闭、默认导出启用 limiter（`defaultExportUsesLimiter == false`）、直接 RTC 可用或任意 ASS 无损往返。

**Goal**：用户给复合片段、内部片段或调节层添加蒙版后，预览与导出在相同帧得到相同的局部显示或局部调色。

**Architecture**：沿用 ②-c1 递归离屏树和 ②-c3-a 逐层变换，把已有 `ClipMotionMaskSpec` 与 `ClipAdjustmentLayerSpec` 接入树节点。调节层变换只改变调节作用范围，不移动下方画面。

**Tech Stack**：纯 Dart、CPU RGBA8；不新增持久化字段，不改 schema v10。

## 1. 现状与缺口

行号以基线 `6142df55` 为准。`S1` = `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`。上位规划为 `docs/plans/2027-01-01-group-b-pec-nested-container-effects-r1.md`。

### 1.1 已实现或已定，不重复规划

- 递归深度 2..8（`NestResolver.maxDepth = 8`）、容器与叶子调色、内部纯调色调节层、内部透明/半透明/不透明背景、每层单次组透明度已实现。
- ②-c3-a 已实现根容器和中间容器的静态及 `hold`/`linear` 关键帧 `transform2d`；隔离采样副本会剥离容器变换，保留叶子自身变换。
- 根序列普通片段的运动蒙版已由 `_applyClipMotionMaskRgba`（3709 行）渲染；普通片段上方的根调节层已支持 `ClipAdjustmentLayerSpec.masks`（1948 行起）。两种能力直接复用。
- `packages/studio_motion_fx/lib/src/clip_motion_mask.dart`：白名单键 `curve`、`mask`、`feather`、`maskInvert`，6 种形状 `linear`、`rectangle`、`circle`、`ellipse`、`star`、`polygon`，以及 12 条视觉曲线。蒙版固定居中，宽高各为画布的 0.5；羽化限制在 [0,1]。
- 产品预览（`program_compositor_monitor.dart`）和导出（`professional_workbench_controller.dart`）均通过递归采集的片段 ID 透传 `clipMotionMasksByClipId` 与 `clipAdjustmentLayersByClipId`；`export_timeline_clone.dart` 已克隆这两张表。
- 深度、循环、半开区间、停用跳过、调节层只作用于本序列下方轨道、采样前统一校验，均沿用上位规划 1.2 与 2.1。

### 1.2 真实缺口

| 缺口 | 当前位置 |
|---|---|
| 嵌套叶子、根容器、中间容器的非恒等 `motionMask` 被全局拒绝 | `S1._refuseCompoundPathUnsupportedEffects` 2313–2316；`_refuseNestedSnapshotEffects` 3650–3668 |
| 内部调节层蒙版、调节层上的 `motionMask` 被拒绝 | `S1._validateCompoundInnerAdjustmentClip` 2388–2394 |
| 内部调节层自身非恒等或关键帧 `transform2d` 被拒绝 | 同函数 2409，`_refuseOpaqueInnerOuterTransform` 3141–3158 |
| 复合片段上方的根上轨蒙版调节层被拒绝；非转场根调节层渲染不读取自身 `transform2d` | `S1._compoundRootAdjustmentAbove` 3580–3588；1948–1994 |
| 无调色复合片段或深度 2 透明单叶复合片段不进入离屏合成 | `S1._admitCompoundGradeTrack` 2572–2573、2652–2656、2703–2718 |
| 产品设置的调节层蒙版会同时出现在两张快照表中，接入时必须去重 | `extractClipMotionMasksByClipId` 与 `extractClipAdjustmentLayersByClipId` 提取同一份片段配置 |

## 2. 方案对比与拆分

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| A. 在最终根画面上统一裁蒙版 | 改动少 | 无法区分内外层，蒙版不随内部或外部容器正确运动 | 不采用 |
| B. 每个递归节点复用现有蒙版算子，分三小步开放 | 与现有合成树一致；每步可独立审查；无新 schema | 需要分步同步旧测试 | **采用** |
| C. 一次开放全部路径并修改 Web 导出与 UI | 一次完成 | 涉及 `apps/studio_web`、UI 产品测试和多条渲染路径，评审与冲突面大 | 不采用 |

| 子切片 | 范围 |
|---|---|
| **②-c3-b1（首个可编码切片）** | 当前离屏复合路径上，根容器、中间容器、叶子的完整非恒等 `motionMask`（形状、羽化、反相及 12 条视觉曲线） |
| **②-c3-b2** | 内部蒙版调节层、复合片段上方的根上轨蒙版调节层、这两类调节层自身的静态和关键帧 `transform2d`，以及产品双表去重。依赖 b1 |
| **②-c3-b3** | 将 b1/b2 扩展到无调色复合片段和深度 2 透明单叶快速路径，并同步 UI 产品快照测试。依赖 b2，且须在 ②-c2-a 合入后基于最新分支实施 |

本文对三个子切片一并提审；各子切片代码分别送 4/4 复测，并且因共用 `S1` 而串行编码。未开放前继续明确报错，不静默丢弃。没有冻结功能。

## 3. 交互对齐

| 用户操作 | 剪映 / CapCut | Adobe Premiere Pro / After Effects | Studio 渲染契约 |
|---|---|---|---|
| 给片段添加蒙版 | 「画面 → 蒙版」选择线性、圆形、矩形、星形等，调整羽化或反选 | Premiere 不透明度蒙版；AE 图层蒙版的羽化和 Inverted | 使用现有 6 种形状；蒙版外露出本序列下层轨道 |
| 给复合片段添加蒙版 | 蒙版作用于整个复合片段，移动或缩放复合片段时一起变化 | 预合成/嵌套序列图层上的蒙版随图层变换 | 容器调色后应用蒙版，连同内部背景，再应用容器变换 |
| 进入复合片段编辑内部片段 | 内部片段蒙版只裁该内部片段 | 子合成内图层蒙版处于子合成空间 | 叶子蒙版在所在内部序列中求值，再随父容器变换 |
| 调节层局部调色 | 调节层加蒙版后只影响蒙版内区域和其下方轨道 | AE Adjustment Layer 的蒙版限制效果范围 | 蒙版外逐字节保留下方像素；上方轨道不受影响 |
| 移动、缩放、旋转调节层 | 调节层变换改变作用区域 | AE 调节图层的 Transform 改变图层边界和蒙版位置，不搬动下方图层 | 只变换调节覆盖范围；无蒙版时缩小调节层，只调节缩小后的矩形 |
| 关键帧 | 在当前位置打关键帧，拖动播放头查看 | 蒙版和运动属性按图层局部时间插值 | 每个节点保存自己的局部时间；修剪及源入点偏移沿用既有映射 |
| 停用、隐藏轨道 | 关闭片段或隐藏轨道后效果消失 | 关闭图层可见性或效果开关 | 沿用既有跳过规则；停用 `transform2d` 等于无该变换 |
| 撤销重做、导出 | 一次编辑一步撤销；导出与预览一致 | 同一合成数据用于预览和渲染队列 | 不新增历史栈；逐帧读取对应文档。界面会话归 ②-c2 |

本切片不新增 UI。产品入口为现有蒙版与调节属性面板，数据经上述快照进入 `S1`；②-c2 的进入/返回界面不修改。后续 UI 文案使用 `zh-CN`、`en`、`ja`、`es`、`ar` 五语和 RTL；皮肤使用 `darkPro`、`lightStudio`、`highContrastDark`、`highContrastLight` 及 `iceBlue`、`emerald`、`amber`、`coral`。RTL 不镜像视频坐标。

**平台**：
- Linux：云端运行本规划的 Dart 定向与串行回归。
- Windows、macOS：鼠标编辑写入同一份数据，共用纯 Dart 算法；本切片不验收桌面原生库。
- iOS、Android：触控编辑写入同一份数据，共用算法，不增加移动端渲染分支；不验收真机。
- Web：新增代码不引入 `dart:io`。`apps/studio_web/lib/wasm_program_compositor.dart` 630 行和 645 行目前仍独立拒绝 `CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED` 与 `CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED`。本切片保留这些明确拒绝，不放行未经验证的 Web 输出；将 Web 导出接入共享渲染保留为待处理项 **②-c3-b4**（见第 8 节）。Web 优先级较低，但不删除。

## 4. 渲染设计

### 4.1 坐标与时间

- 画布宽 `W`、高 `H`，原点左上，x 向右，y 向下，正角度顺时针。像素中心为 `(x+0.5, y+0.5)`，归一化坐标 `((x+0.5)/W, (y+0.5)/H)`。预览与导出使用同尺寸输出画布；运行监视器的显示缩放不参与计算。
- `motionMask.curve` 的 `position.x/y` 是画布比例，分别乘 `W`、`H`；文档 `transform2d.translateX/Y` 是画布像素。两种变换直接复用各自现有公式。
- 片段局部时间 `local = seqTime - clip.timelineRange.start`，有效区间 `[0, duration)`。进入子序列：`childSeqTime = clip.sourceRange.start + local`。叶子沿用 `layer.leafLocalTime` 相等校验。`motionMask` 关键帧也使用片段局部时间，不再叠加该片段自己的 `sourceRange.start`。
- 根上轨调节层：`local = rootTime - rootAdjustment.timelineRange.start`。
- `transform2d` 支持 `hold`、`linear`；专业蒙版曲线支持现有 `hold`、`linear`、`bezier`。首个关键帧之前保持首值，末个之后保持末值；区间左闭右开。不新增插值。
- 同一子序列被多个容器以 DAG 方式引用时，每个完整路径节点保存自己的局部时间。禁止用 `_clipLocalTimeSec` 按 ID 全局查找内部片段。

### 4.2 ②-c3-b1：叶子与容器蒙版

在 `S1` 新增私有类型：

```dart
typedef _CompoundMask = ({ClipMotionMaskSpec spec, Q localTime});
```

1. `_CompoundInnerLeafStep` 与 `_CompoundInnerNestedStep` 增加可选 `this.mask`（`_CompoundMask?`）。`_CompoundGradePlan` 增加 `_CompoundMask? rootMask`；快速路径返回 `null`。
2. `_buildCompoundInnerSteps` 在叶子和中间容器分支保存该节点非恒等蒙版；根容器在 2739 行附近保存 `rootMask`。恒等或缺失时存 `null`，保证既有工程逐字节不变。
3. 新增递归函数 `_admittedCompoundMotionMaskIds(_CompoundGradePlan? plan)`：仅当 `plan?.innerBackgroundRgba8 != null` 时收集根、叶子和中间容器中已存储蒙版的片段 ID，否则返回空集。叶子 ID 用 `leafId`，容器用 `clipId`。
4. `_refuseCompoundPathUnsupportedEffects` 增加命名参数 `Set<String> allowedMotionMaskIds = const <String>{}`；`_refuseNestedSnapshotEffects` 同样增加该参数并默认空集。仅当 ID 在允许集合中时跳过蒙版拒绝，其余重定时、误挂调节层、文档效果检查不变。单轨（402 行）、多轨预检（3635 行）和多轨渲染循环（3908 行）三处都传入允许集合。
5. `_admitCompoundGradeTrack` 在 2700 行前判断：仅当 `!hasSnapshotDoc && useInnerCompositor && (pathGrade || hasInnerAdjustment)` 时构建允许集合。历史快照和旧快速路径保持拒绝。

新增私有渲染函数 `_applyCompoundMaskRgba(Uint8List rgba, int width, int height, _CompoundMask? mask)`，返回 `({Uint8List rgba, double opacityFactor})`：
- `mask == null` 原样返回，`opacityFactor = 1`；
- 否则调用 `applyClipMotionMaskToRgba8`，时间为 `_secondsFromQ(mask.localTime)`；该函数内部顺序为裁剪与形状覆盖 → 蒙版运动曲线变换 → 返回不透明度曲线值；
- 输出中 `alpha == 0` 的像素写为 `(0,0,0,0)`。

叶子顺序：采样（已含叶子自身 `transform2d`）→ 叶子调色 → `fitProgramRgbaIntoOutput` 适配输出画布 → 叶子 `motionMask` → 叶子透明度 → 叠入所在序列。叶子蒙版作用于适配后的画布，与根序列普通片段先采样调色、再应用专业蒙版的顺序一致。叶子透明度使用 `_effectiveOpacityQ16(leaf.opacityQ16, opacityFactor)`，只乘一次；结果为 65536 时不改 alpha。

每个容器的完整顺序：
1. 初始化本层内部背景；
2. 自底向上合成叶子、子容器和本层调节层；
3. 本层容器调色一次；
4. 本层容器 `motionMask` 一次，覆盖内部背景；
5. 本层容器 `transform2d` 一次，超出容器画布的部分裁掉；
6. 中间容器把组透明度与蒙版不透明度合并为 `_effectiveOpacityQ16` 后单次应用，叠入父层；根容器同样合并后由根栈单次应用。

容器蒙版在 `_renderCompoundNodeRgba` 末尾、`_gradeCompoundPathClipRgba` 之后应用，为此给该函数增加可选参数 `_CompoundMask? mask`。根容器由 `_renderInnerCompositedCompound` 传入 `plan.rootMask`。根容器的蒙版不透明度在准入阶段（2748 行）与根 outerOpacityQ16 合并后写回计划记录；单轨 478 行和多轨 4172 行直接使用该值。曲线求值复用 KeyframeEvaluator，并在现有 studio_motion_fx 的 show 导入中增加 KeyframeEvaluator。

父层调节层作用于子容器蒙版和变换之后的画面。停用片段或隐藏轨道仍不渲染，也不收集其蒙版。

### 4.3 ②-c3-b2：蒙版调节层与调节层自身变换

**产品双表去重**：调节层以 `clipAdjustmentLayersByClipId` 解析出的 `adjSpec` 为准。若同一 ID 在 `clipMotionMasksByClipId` 也有记录 `M`：
- `M.mask` 与 `adjSpec.masks` 中唯一蒙版的 `toJson()` 去掉各自 `id` 后逐字段相同，则只使用一次 `adjSpec.masks`；不同且 `M.mask` 非空时，将 `M.mask` 作为额外覆盖相乘。
- `M.visualTracks['opacity']` 与 `adjSpec.intensityTrack` 序列化相同，则不再相乘；不同则作为额外覆盖相乘。
- `M` 的裁剪和运动曲线只作用于调节覆盖范围。

私有函数 `_adjustmentCoverageInputs(...)` 在准入时完成上述比较并保存结果，比较使用新增的 `dart:convert` 的 `jsonEncode`。

**覆盖计算**：`_CompoundInnerAdjustmentStep` 增加可选字段 `this.transform2d`（`Map<String,double>?`）和 `this.extraMotion`（保存去重后的额外覆盖配置）。`_validateCompoundInnerAdjustmentClip` 不再因蒙版拒绝，改为用 `_compoundContainerTransform(docJson, clip, localTime)` 求值并返回该变换；非法变换仍抛既有错误。调节层变换不加入容器集合，不改变 `_isolateRecursiveLeafDoc`。

仅有调节蒙版、没有调节层变换、没有额外 `M` 内容时，调节层直接把原 `adjSpec` 交给现有 `blendClipAdjustmentLayerRgba8` 和 `applyClipAdjustmentLayerToRgba8`。

存在调节层变换或额外 `M` 内容时，生成 `Float64List coverage`，每个输出像素一个值：
1. 设目标像素中心 `P = (x+0.5, y+0.5)`。先对调节层文档 `transform2d` 做逆变换，公式同 ②-c3-a 3.5 节（该节减去 0.5 后是像素索引；这里保留像素中心坐标）。
2. 若逆变换后不在 `[0,W) × [0,H)`，覆盖为 0。因此即使蒙版反相，调节层自身矩形之外也不调节。
3. 再对 `M` 的运动曲线做逆变换，公式同 `applyClipMotionMaskToRgba8`；运动缩放绝对值小于 `1e-6` 或逆变换越界时覆盖为 0。
4. 在所得局部坐标计算：裁剪覆盖 × 调节蒙版覆盖 × 额外蒙版覆盖 × 额外不透明度。无任何形状蒙版时形状覆盖为 1。裁剪、羽化、反相沿用现有边界判断。
5. 正向顺序即「局部蒙版 → 蒙版运动曲线 → 调节层 `transform2d`」，与容器一致。下方画面的像素位置始终不变。

为精确复用现有混合与曝光公式，在 `packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart` 的 `blendClipAdjustmentLayerRgba8` 和 `applyClipAdjustmentLayerToRgba8` 增加可选命名参数 `Float64List? coverageOverride`。非空时校验长度为 `width * height`，不符抛 `ArgumentError`；否则进入逐像素分支，以 `coverageOverride[py * width + px]` 替代原蒙版覆盖。为空时行为不变。更早的零透明度、零强度返回仍保留。

调节顺序不变：先完整调色并按覆盖混合，再按同一覆盖应用曝光。覆盖为 0 的像素、以及内部调节层输入 `alpha == 0` 的像素，逐字节保留输入；调节不改变 alpha。额外覆盖全部计算完成后只应用一次调节层透明度。

**根上轨调节层**：
- 给 `_compoundRootAdjustmentAbove` 增加参数 `required List<TimelineVideoPoint> lowerLayers`。若 `lowerLayers` 不含历史数据，允许非转场根调节层的 `adjSpec.masks` 和 `motionMask`；历史复合片段仍拒绝。位于该复合片段下方的根调节层，不影响该复合片段。
- 在同一预检中求值根调节层自身 `transform2d`，非法值在采样前抛错。根局部时间使用上述根时间。
- 给 `_precheckCompoundGradesMultiTrack` 增加可选输出集合 `Set<String>? rootCoverageAdjustmentIds`，记录下方存在非历史复合片段、且需要覆盖变换或蒙版的根调节层。多轨入口创建局部集合传入。
- 多轨渲染循环 4128 行：若当前根调节层在该集合中，调用同一覆盖计算，并传给 `_applyUpperAdjustmentLayerStackRgba` 的新可选参数 `coverageOverride`。下方没有复合片段的根调节层保持现有行为。
- 一个根调节层下方同时有历史与非历史复合片段时，历史检查仍使整帧失败。
- 转场中的根调节层继续走原分支；复合片段上方的根调节层转场仍由 ②-c3-d 处理。

### 4.4 ②-c3-b3：无调色与单叶路径

在 `_admitCompoundGradeTrack` 开头，从当前投影路径检测非历史复合片段是否存在非恒等 `motionMask`，记为 `pathMask`。若为真：
- 不在 2572 行返回 `null`；
- `useInnerCompositor = true`；
- 2703 行条件改为 `!pathGrade && !hasInnerAdjustment && !pathMask`。

其余校验和同一离屏渲染器不变。没有蒙版的旧路径逐字节保持原行为。恒等蒙版不触发路径切换。

### 4.5 预览与导出一致性

预览读取 `liveDocument()`，导出读取启动时冻结的 `fixedProjectJson` 以及同一导出快照中的蒙版和调节层表。单轨 `call` 与多轨 `_composeStackedVideoTracks` 共用 `_admitCompoundGradeTrack` 和 `_renderInnerCompositedCompound`。渲染无跨帧缓存；撤销、重做、Agent 写入同一效果、跨端打开归档后，下一帧按对应数据渲染。后台导出任务只读取固定快照，导出期间继续编辑不改变该任务。不修改原始文档或导出快照。

### 4.6 失败关闭

- 所有新解析和校验在第一次采样前完成。任一多轨预检失败，所有轨道采样次数为 0。透明度为 0、蒙版覆盖为 0 或调节层移出画布时，非法 LUT 仍抛 `CLIP_COLOR_GRADE_LUT_INVALID`。
- 未知形状、非字符串蒙版、非法羽化：`CLIP_MOTION_MASK_INVALID`；损坏的运动曲线：`CLIP_MOTION_CURVE_INVALID`；损坏的调节层：`CLIP_ADJUSTMENT_LAYER_INVALID`。保留现有转换后的 `StudioException`。
- 非法变换保留 `TRANSFORM_PARAMETERS_UNSUPPORTED`、`TRANSFORM_SCALE_RANGE`、`TRANSFORM_ANCHOR_RANGE`、`TRANSFORM_CPU_PROFILE_RANGE`、`KEYFRAME_NOT_ON_FRAME` 等既有错误。组合错切和组合缩放越界保留投影阶段错误，由 ②-c3-f 统一处理，包括调节层仅变换覆盖范围时不应被当作画面错切的情况。
- `NEST_CYCLE`、`NEST_DEPTH` 不变。根序列透明背景仍为 `TIMELINE_BACKGROUND_UNSUPPORTED`。缓冲区尺寸不符抛 `S5_TRACK_STACK_SIZE_MISMATCH`。缺少 `previewLayerDocumentAt` 抛 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`。
- 对应后续切片完成前继续拒绝：嵌套转场和根复合片段转场（②-c3-c/d）、历史 snapshot pin（②-c3-e）、嵌套 0 号底轨调节层和嵌套变速/倒放/定格（②-c3-g）。直接挂在叶子或容器上的启用调节层、未支持的文档级 `mask` 效果继续拒绝为 `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`。
- 不把字幕或标记烧进 MP4 或基础预览帧；不改音频、`SetAudioTrackState`、`syncLock`、默认 limiter 或跨端/RTC 协议。

## 5. 严格文件清单与避让

以下测试文件未写目录时，位于 `packages/studio_sdk/test/preview_export_consistency/`。旧测试中用于验证「第二轨失败阻止第一轨采样」的蒙版，改为仍不支持的重定时 `{'pecReverse': true}`，保留原错误类型和 0 采样断言。改为正向渲染的旧用例必须断言预览成功且输出不同于关闭该蒙版时的输出；精确像素由新测试覆盖。

### 5.1 ②-c3-b1：严格 9 个文件

1. 修改 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：4.2 节。
2. 新增 `packages/studio_sdk/test/preview_export_consistency/group_b_pec_nested_mask_20270101_test.dart`：T1–T4、T8。
3. 修改 `group_b_pec_compound_container_transform_20270101_test.dart`：2033–2043 行中间容器蒙版改为正向渲染。
4. 修改 `group_b_pec_recursive_compound_clip_grade_20270101_test.dart`：1850–1860 行深层叶子蒙版改为正向渲染；保留调节层蒙版拒绝。
5. 修改 `group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`：1520–1531 行和 1579–1595 行拆出蒙版正向测试，保留重定时拒绝；1665–1669 行第二轨用例改为重定时。
6. 修改 `group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`：1295–1305 行改为正向渲染；1442–1450 行第二轨用例改为重定时。
7. 修改 `group_b_pec_compound_clip_color_grade_20261231_test.dart`：仅 1258–1265 行递归容器蒙版改为正向渲染；1371–1385 行单叶旧路径保留拒绝，留给 b3。
8. 修改 `packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`：401–426 行递归蒙版拒绝改为成功渲染断言；保留深度 9 拒绝。
9. 本文档：追加 RED/GREEN 实测记录。

### 5.2 ②-c3-b2：严格 9 个文件

1. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：4.3 节。
2. `packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart`：仅增加可选 `coverageOverride`。此项是 `studio_sdk` 外唯一的生产改动，用于直接复用现有调色混合与曝光公式，不改共享导出文件。
3. 新增 `packages/studio_sdk/test/preview_export_consistency/group_b_pec_nested_adjustment_mask_20270101_test.dart`：T5–T7。
4. `group_b_pec_compound_clip_inner_adjustment_20270101_test.dart`：1330 行起蒙版调节层、1361 行起的调节层 `motionMask` 与 `transform2d` 改为正向；保留重定时、非 1 倍速和直接挂载调节层的拒绝。
5. `group_b_pec_recursive_compound_clip_grade_20270101_test.dart`：1821–1830、1841–1849 行改为正向。
6. `group_b_pec_compound_clip_multileaf_grade_20270101_test.dart`：1535–1577 行改为正向；1597 行根调节层转场拒绝保留。
7. `group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart`：1263 行起改为正向。
8. `group_b_pec_compound_clip_color_grade_20261231_test.dart`：1335–1358 行内部蒙版调节层改为正向；直接挂载调节层的拒绝保留。
9. 本文档：追加实测记录。

### 5.3 ②-c3-b3：严格 4 个文件

1. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：4.4 节。
2. `group_b_pec_compound_clip_color_grade_20261231_test.dart`：1371–1385 行单叶蒙版改为正向，并新增无调色单叶和多叶蒙版用例。
3. `packages/studio_editor_ui/test/group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart`：仅测试；1021 行起 T3 的 `mask` 与 `motion` 在 single/bottom/upper 三种布局改为预览与导出成功且逐字节一致，并将非法蒙版加入拒绝表，继续断言 0 采样。不改 UI 生产代码。
4. 本文档：追加实测记录。

若实现中出现清单外回归，先停下记录原因并补充规划、重新送审，不擅自扩大文件范围。

### 5.4 避让

不改共享 barrel、`packages/studio_document`、`packages/studio_store`、原生 C++ 或 `apps/studio_web`。已核对以下在途工作区，首片文件交集为空：
- PEC ②-c2-a 与 A48：`desktop_workbench_shell.dart`、`pro_timeline_editor.dart`、`nested_compound_editor*`、`workbench_session.dart`、音频混音及音量关键帧面板；
- M63：`background_task_pipeline_panel.dart`、`inspector_basic_color_mix_controls.dart`、`play_presentation_host.dart`；
- A49：音频响度、Pulse underrun、音频一致性诊断面板；
- C49：NeRF/3DGS、模型运行时、转场、虹膜划像面板；
- X52：算力调度卡、协作面板、Web 响应式横幅、触控修剪层；
- 另一账号的商业化 UI、快捷键和预览画布变换引导。

编码、合入前再次 `git fetch` 并核对 `docs/plans/HANDOFF.md`；若其他执行者已认领同一 `S1`，停止重复开发并重新协调。

## 6. 纯 RED → GREEN 测试与串行回归

### 6.1 夹具

b1 新测试复制 `group_b_pec_compound_container_transform_20270101_test.dart` 第 1–1106 行所需夹具，包括 `_renderPair`、`_base3LevelDoc`、`_transform`、`_TransformTestSampler`、`_rootStack`。曲线 JSON 复制 `clip_motion_mask_compositor_pec_20261228_test.dart` 第 50–64 行的 `_trackJson`。b2 新测试同样在自己的文件内复制所需夹具，不新增共享测试文件。

基准：8×8、10 fps、4 秒，`nest-outer → seq-mid → nest-inner → seq-grand`；通过 `addGrandAdj`、`addMidAdj`、`addRootAdj` 添加 `adj-grand`、`adj-mid`、`adj-root`。b1/b2 给 `nest-outer` 加基础调色，确保进入现有离屏路径。测试只调用现有公开 API，避免因引用新私有函数产生编译错误。每个正向用例覆盖单轨和多轨（根上轨调节层只适用于多轨），预览与固定导出逐字节一致，原文档不变。

### 6.2 矩阵

| 编号 | 操作 | 预期 |
|---|---|---|
| **T1 叶子形状蒙版** | 深层纯色叶子分别使用 6 种形状；`feather: 0` 与 `0.2`；`maskInvert: false/true`；叶子透明度 0.5；另测源尺寸不同的叶子 | 与独立逐像素参考 0-LSB 一致；蒙版外露出内部背景；半透明边缘先算蒙版再乘透明度；不同尺寸先适配再蒙版 |
| **T2 容器蒙版与变换** | `nest-inner` 圆形蒙版且内部为半透明背景，`translateX: 2`；根容器矩形蒙版、`rotationDeg: 90`；8×4 非方形画布 | 内部蒙版随容器移动；蒙版裁掉内部背景；先内后外；父层调节层作用于变换后的画面 |
| **T3 曲线与时间** | 根容器 `outerSourceStart` 非零；内部叶子和容器设置位置、缩放、裁剪、不透明度曲线，分别用 `hold`、`linear`、`bezier`；DAG 两个容器以不同源入点引用同一子序列 | 每个节点按自身局部时间求值；内部片段起点之前/结束时刻不渲染该片段；两个 DAG 实例结果各自正确 |
| **T4 兼容与失败** | 无蒙版、`mask: 'none'`、仅 `audio.gainDb`；未知形状、非法羽化、损坏曲线；透明度 0 加非法 LUT；第二轨非法蒙版；停用片段带非法蒙版；历史 pin、重定时 | 恒等情况与无蒙版结果逐字节一致；错误码符合 4.6 且全部轨道 0 采样；停用片段不影响渲染 |
| **T5 蒙版调节层** | `adj-grand`、`adj-mid` 分别使用曝光、完整调色、两者叠加；矩形和羽化圆形、反相；在其上方再放一层画面 | 仅本序列下方且蒙版内的像素改变；蒙版外逐字节不变；alpha 不变；上方画面不变 |
| **T6 调节层变换与根调节层** | 内部调节层有/无蒙版，分别 `translateX: 2`、`scaleX = scaleY = 0.5`、`rotationDeg: 90` 及 `hold`/`linear` 关键帧；同样配置放到 `adj-root`，根调节层起点为 1 秒；根调节层位于复合片段下方 | 下方画面不移动，只改变调节范围；反相蒙版也不影响调节层矩形外；根调节层使用根时间；下方根调节层不改变上方复合片段；无蒙版缩小调节层只影响缩小矩形 |
| **T7 双表去重与失败** | 用 `extractClipMotionMasksByClipId` 和 `extractClipAdjustmentLayersByClipId` 从同一调节层配置生成两张表；另传不同的附加蒙版；透明度为 0 或移出画布且 LUT 非法；非法关键帧；0 号底轨调节层；根调节层转场 | 双表结果与只传调节层表逐字节一致；不同附加蒙版取覆盖乘积；失败均 0 采样；无蒙版恒等变换输出不变 |
| **T8 撤销重做与导出冻结** | 同一帧源依次渲染 A（无蒙版）、B（蒙版）、A、B；导出固定 B 后把活动文档和活动快照改为 A | A、B 各自重复一致；导出仍为 B |


b3：在其修改的调色测试中新增单叶、多叶、无调色复合片段蒙版用例，验证单轨/多轨预览导出一致；同步产品快照测试。

### 6.3 执行步骤（每个子切片重复）

- [ ] 开工前 `git fetch`，核对远端与 `HANDOFF.md`；确认本规划已 4/4。
- [ ] 只新增和同步该子切片的测试，不改 `lib/`。
- [ ] 在 `packages/studio_sdk` 执行 `timeout 120 dart test --concurrency=1 --timeout=30s test/preview_export_consistency/group_b_pec_nested_mask_20270101_test.dart`（b2 换成 `group_b_pec_nested_adjustment_mask_20270101_test.dart`；b3 用 `group_b_pec_compound_clip_color_grade_20261231_test.dart`）。预期退出码 1，新增正向用例因现有拒绝而运行期失败。记录实际退出码；编译错误不算有效 RED。
- [ ] 按第 4 节实现最少生产代码，重跑同一命令，预期退出码 0。
- [ ] 运行 6.4 的静态分析和串行回归。
- [ ] 将实测结果追加到修改记录，只提交该子切片清单内文件，作者 `Grok Bot <grok-bot@example.invalid>`，送 4/4 代码复测。不提交 `apps/studio_demo/analysis_options.yaml`。

### 6.4 静态分析与串行回归

在 `packages/studio_sdk` 运行，所有 Dart 测试严格串行：

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
export LD_LIBRARY_PATH="/workspace/toolchains/sqlite-3.54.1:/workspace/agent-foundation-20261125/native/studio_media/build:${LD_LIBRARY_PATH:-}"
cd /workspace/studio-jiujiu-pec-nested-mask-20270101
changed=$(git diff --name-only HEAD -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart')
timeout 120 dart analyze $changed

cd packages/studio_sdk
files="
test/preview_export_consistency/group_b_pec_nested_mask_20270101_test.dart
test/preview_export_consistency/group_b_pec_compound_container_transform_20270101_test.dart
test/preview_export_consistency/group_b_pec_recursive_compound_clip_grade_20270101_test.dart
test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart
test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart
test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart
test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart
test/group_b_i007_step2_nest_render_sdk_20261230_test.dart
test/preview_export_consistency/clip_motion_mask_compositor_pec_20261228_test.dart
test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart
test/preview_export_consistency/group_b_pec_adjustment_layer_full_grade_20261231_test.dart
test/preview_export_consistency/group_b_pec_upper_adjustment_geometric_transitions_20270101_test.dart
test/transform_keyframe_render_test.dart
"
if [ -f test/preview_export_consistency/group_b_pec_nested_adjustment_mask_20270101_test.dart ]; then
  files="$files
test/preview_export_consistency/group_b_pec_nested_adjustment_mask_20270101_test.dart"
fi
for f in $files; do
  timeout 120 dart test --concurrency=1 --timeout=30s "$f" || break
done
```

预期 `dart analyze` 为 `No issues found!`，上述测试全部退出码 0；任一失败即停止并修复，修复后重跑失败文件及受影响文件。随后只读运行：

```bash
cd /workspace/studio-jiujiu-pec-nested-mask-20270101/packages/studio_editor_ui
timeout 120 flutter test --no-pub --concurrency=1 --timeout=30s test/group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart
```

②-c3-a 记录该产品测试存在基线失败 `T4: recursive compound nest collects inner clips but refuses rendering`。若当前基线仍失败，须对照同基线结果如实记录，不掩盖；其他新增失败视为本切片回归失败。

## 7. Studio 全局总清单（完整保留，互不替代）

- **组 A（2026-12-18 五项）**：
  1. Undo/Redo（含面板会话与剪映交互对齐）；
  2. Agent 时间线路由；
  3. 跨端工程互通与归档；
  4. 后台任务中心（明确记录接入了哪些业务功能；前置叠加效果变化后按依赖顺序重跑下游任务）；
  5. 全量测试（待全部功能与 UI 收口后执行）。
- **组 B（四项主线）**：
  1. 时间线预览与导出一致（PEC），包括 ②-c2、②-c3 全部子切片，以及桌面/WASM 像素一致性和平台端口 I-016–I-020；
  2. 美术设计与商业化 UI 工作台；
  3. 音频 / 字幕 / 跨端三条专项线收口；
  4. 六端全量可视化交互测试：iOS、Android、Windows、Linux、macOS、Web 各 ≥10000 条互不相同、覆盖全量功能的真实可视化交互用例；先完成跨平台用例设计目录，再按平台分别落地和执行。等待其他功能与 UI 工作完成后再继续，避免返工。Web 降低优先级，但不删除、不标为通过。
- **2026-12-31 两项商业化总清单**：
  1. 全站多语言接入：将 `studio_i18n_a11y` 5 语种 `zh-CN`/`en`/`ja`/`es`/`ar` 与 RTL 逐步接入主工作台及各面板，替代硬编码文案；
  2. 多皮肤动态令牌：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 `EditingBayTokens` 静态色值升级为可动态切换的 ThemeExtension / 令牌层。

## 8. 保留的后续 PEC 切片

- **②-c3-b4**：Web 导出接入本切片的嵌套蒙版与调节层渲染，目标 `apps/studio_web/lib/wasm_program_compositor.dart` 及其测试；单独规划审核，完成前保留明确拒绝。
- **②-c3-c**：嵌套内部线性叠化 `dissolve`。
- **②-c3-d**：其余嵌套转场（luma wipe、push、slide、wipe、dip to color、iris、clock wipe、zoom）、根序列上参与转场的复合片段、复合片段上方根调节层转场。
- **②-c3-e**：历史 snapshot pin 的调色与调节层，并接入此前已实现的变换、蒙版和转场。
- **②-c3-f**：组合错切（`NEST_TRANSFORM_SHEAR`）的离屏支持，以及无调色复合片段、旧单叶路径中与离屏路径不一致的变换统一核对。
- **②-c3-g**：嵌套 0 号底轨调节层、I-007 嵌套变速。

## 9. 修改记录

| 版本 | 日期（Asia/Shanghai，UTC+8） | 内容 |
|---|---|---|
| R1 | 2027-01-01 | 基于 `6142df55` 新建纯规划；对照当前 `S1` 区分已实现与缺失行为；拆分 ②-c3-b1/b2/b3，补充产品双表去重、调节层覆盖变换、失败关闭及串行测试；保留全部总清单和 ②-c3-c..g。未改代码，未运行测试，待 4/4 审查。 |
| R2（②-c3-b1 代码实现） | 2027-01-01 | 规划 R1（`c36e0510`）4/4 审核通过后，按严格 9 文件边界与纯 RED → GREEN 实现切片 ②-c3-b1（根容器、中间容器与叶子完整 `motionMask`：6 种形状、羽化、反相、12 条视觉曲线与 DAG 局部时间隔离）。<br>**纯 RED 实证**（仅新增测试、未改 `lib/`）：`dart test --concurrency=1 --timeout=30s test/preview_export_consistency/group_b_pec_nested_mask_20270101_test.dart` 零编译错误，退出码 `1`，`+2 -14`（14 项正向与校验用例均于 `_refuseCompoundPathUnsupportedEffects` 触发 `UNSUPPORTED_EDIT_TECHNIQUE` 运行期失败）。<br>**GREEN 实证**（限云端 Linux 编码前 RGBA 静态分析与串行 Dart 测试口径，不宣称物理真机、桌面 `libstudio_media.so` 或真实 `studio_media.wasm` 像素 0-LSB、Web 导出、付费接口、模型权重、商店发行、六端全量完成或 PEC 整体达成）：`dart analyze` 全部 8 份修改/新增 Dart 文件 `No issues found!`（退出码 `0`）；`packages/studio_sdk` 13 份套件严格串行（`--concurrency=1 --timeout=30s`）全部退出码 `0`，合计 `+216 -0`（`~1` 为既有跳过项 `transform_keyframe_render_test.dart`），其中新测试 `group_b_pec_nested_mask_20270101_test.dart` `16/16` 全绿；只读对照 `packages/studio_editor_ui/test/group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart` 为 `+35 -1`，仅复现第 6.4 节已记录的既有基线失败 `T4: recursive compound nest collects inner clips but refuses rendering`，零新增回归。待 4/4 代码独立只读复测。 |
