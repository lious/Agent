# PEC G45 纯文档规划 R1：叠化转场窗口内外透明静帧 + 非恒等可逆静态 mask.transform（± 同片段非恒等静态效果）的预览 == 导出一致（2026-12-19 Asia/Shanghai）

> **状态**：R1 纯文档规划，提交 Studio开发 四方 4/4 审阅。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**4116170e**（feat/studio-foundation-20261125，已合入 PEC G43 与 UI Batch 43）。规划工作区 /workspace/studio-pec-g45-plan-20261219，分支 jiujiu/pec-g45-plan-20261219，remote.origin.pushurl = DISABLED。下文行号均以 **4116170e** 实码为准，编码时按符号名重新定位。
> **与 G44 的关系**：PEC G44 编码 860b83df（无 mask 叠化窗内透明静帧 alpha 保留）尚未合入 4116170e。G44 规划 §4 明确「转场中的 g38TransformEffects（非恒等 mask.transform + 效果）不在本刀，留给后续 G45」，G43 规划 §3.5 也把「转场窗口内透明静帧 + 非恒等 mask.transform（含叠加效果、含左腿窗外帧两侧拒绝）」列为后续缺口。本刀与 G44 修改点不同（见 §3.5），编码时若 G44 已合入，按符号名重定位行号即可。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理下述子集。仅云端 Linux CPU 本机验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 0. 缺口确认

任务指定方向为「转场窗口内非恒等 mask.transform 静态 clip mask」。4116170e 实码与探针表明：

- 视频 / 不透明静帧腿 + 非恒等 mask.transform 在转场窗口内**已支持**：G39（效果恒等 / 缺省，腿状态 g36Transform）、G41（叠加非恒等静态效果，腿状态 g38TransformEffects）。
- **真实剩余缺口**是同一组合落在**可解码透明静帧**腿上：窗内与被编辑腿自身的窗外帧两侧 UNSUPPORTED_EDIT_TECHNIQUE，对侧窗外帧出现预览 NO_ERROR / 导出 UNSUPPORTED_EDIT_TECHNIQUE 的真实分歧。

因此 G45 = 叠化转场工程中透明静帧 + 非恒等 mask.transform（± 效果）腿，覆盖窗内帧与窗外帧。

---

## 1. 4116170e 实码锚点

| 位置（4116170e） | 现状 |
| --- | --- |
| packages/studio_sdk/lib/studio_sdk.dart:1705 | _applyClipMaskIfAny 中 point.secondary != null 进入转场分支。 |
| :1709–1711 | _transitionLegMaskState 分别判定左右腿。 |
| :1885–1932 _transitionLegMaskState | 非恒等 mask.transform 且效果恒等 → :1908–1909 返回 g36Transform；非恒等 mask.transform + 非恒等静态同片段效果 → :1920–1922 返回 g38TransformEffects。**分类对透明静帧同样成立，文档层准入已放行。** |
| :1716–1765 | 仅 g34Effects / g38TransformEffects 腿进入透明静帧守卫；g36Transform 腿不经过此处。 |
| :1741–1746、:1759–1764 | g38TransformEffects 腿调用 _refuseNonOpaqueStillTransitionLeg（:1937–1960），透明或无法判定透明度的静帧抛 UNSUPPORTED_EDIT_TECHNIQUE。G43 只对 g34Effects 叠化腿改用 _refuseUndeterminableStillTransitionLeg（:1729–1734、:1747–1752）。 |
| :1769–1778 / :1780–1788 | 进入 _composeMaskedDissolveLegs（:2553）/ _composeMaskedNonDissolveLegs（:2655），两者均经 _sampleIsolatedTransitionLeg（:2627）。 |
| **:2645** | _sampleIsolatedTransitionLeg 固定传 allowTransparentStillMaskTransform: false。 |
| **:1259、:5300** | S1NativeCpuFrameSource 与导出侧的 previewIsolatedTransitionLegAt 回调固定传 allowTransparentStillMaskTransform: false（多轨上层轨转场腿经此采样）。 |
| :3087 | 该开关作为 allowTransparentStill 传入 _applyClipMaskIfAny。 |
| :1819–1828 / :1805–1816 | 非转场分支：g36Transform → _applyTransformedClipMaskIfAny（:2256）；g38TransformEffects → _applyTransformedClipMaskWithEffectsIfAny（:2023）。 |
| :2284–2304（G40 分支） | 透明 / 非不透明静帧：仅当 allowTransparentStill && decodeStillAlphaPng 非 null && hasTransparency && 静帧尺寸 == 帧尺寸 && !_clipIsTransitionLeg(json, clipId) 时走 G40 _applyStillAlphaTransformedMask（:2203）；否则 UNSUPPORTED_EDIT_TECHNIQUE。 |
| :2052–2073（G42 分支） | 同上，走 G42 _applyStillAlphaTransformedMaskWithEffectsIfAny（:2139）。 |
| :2188–2198 _clipIsTransitionLeg | 片段是工程 transitions 中任一转场的 leftClipId / rightClipId 即为 true。 |
| packages/studio_document/lib/s5_upper_dissolve_layer.dart:211–219 | 隔离腿文档会移除本轨转场，所以隔离腿内 _clipIsTransitionLeg 为 false；隔离腿被拒的直接原因是上述开关为 false。窗外帧使用原工程文档，_clipIsTransitionLeg 为 true，因此被拒。 |

**拒绝链路结论**：
1. 窗内帧：隔离腿以 allowTransparentStillMaskTransform: false 采样 → :2289 / :2058 条件不成立 → UNSUPPORTED_EDIT_TECHNIQUE（g38TransformEffects 另在 :1741–1746 / :1759–1764 被外层守卫提前拒绝）。
2. 被编辑腿自身窗外帧：原工程文档，_clipIsTransitionLeg 为 true → 两侧拒绝。
3. 对侧腿窗外帧：预览只渲染该帧（显示对侧视频腿）成功；导出逐帧经过窗内 / 被编辑腿帧而失败 → 预览成功 / 导出拒绝。

---

## 2. 探针实证（云端 Linux CPU 本机，4116170e）

探针：临时文件 packages/studio_sdk/test/preview_export_consistency/zz_g45_probe_test.dart（复用 G43 SDK 测试夹具，未跟踪），日志 /workspace/pec-g45-probe/run1.log（All tests passed）。运行后已删除，git status 中无残留。三路 = 合成器预览 / 真实 exportVideo preEncoderRgbaDiagnostic / w.previewTimelineAt（产品预览路径）。透明静帧为 G27 子集 RGBA PNG（左半 alpha 0）；mt = [1, 0, 0, 1, 4, 0]；效果为 crop left 0.25。f2 / f28 为窗外帧，f12 / f15 / f18 为窗内帧。

| 组合 | f2 | f12 / f15 / f18 | f28 | 结论 |
| --- | --- | --- | --- | --- |
| 单轨叠化，左腿透明静帧 + mt，无效果 | 三路 UNSUPPORTED | 三路 UNSUPPORTED | 预览 / previewTimelineAt NO_ERROR，导出 UNSUPPORTED | 缺口 |
| 单轨叠化，左腿透明静帧 + mt + crop | 三路 UNSUPPORTED | 三路 UNSUPPORTED | 预览 / previewTimelineAt NO_ERROR，导出 UNSUPPORTED | 缺口 |
| 单轨叠化，右腿透明静帧 + mt，无效果 | 预览 / previewTimelineAt NO_ERROR，导出 UNSUPPORTED | 三路 UNSUPPORTED | 三路 UNSUPPORTED | 缺口 |
| 单轨叠化，右腿透明静帧 + mt + crop | 预览 / previewTimelineAt NO_ERROR，导出 UNSUPPORTED | 三路 UNSUPPORTED | 三路 UNSUPPORTED | 缺口 |
| 单轨叠化，两腿均为透明静帧 + mt | 三路 UNSUPPORTED | f15 三路 UNSUPPORTED | 三路 UNSUPPORTED | 缺口 |
| 单轨叠化，左 / 右腿**不透明**静帧 + mt（± crop） | 三路 NO_ERROR | f15 三路 NO_ERROR | 三路 NO_ERROR | 已支持（G39 / G41），回归逐字节 |
| 单轨 wipe，左 / 右腿透明静帧 + mt | — | f15 三路 HANDLE_UNAVAILABLE | — | 维持原错误码 |
| 单轨 wipe，左 / 右腿不透明静帧 + mt + crop | — | f15 三路 HANDLE_UNAVAILABLE | — | 维持原错误码 |
| 多轨上层轨叠化，上层左腿透明静帧 + mt（± crop） | 三路 UNSUPPORTED | f15 合成器 NO_ERROR，导出 / previewTimelineAt UNSUPPORTED | 预览 / previewTimelineAt NO_ERROR，导出 UNSUPPORTED | 缺口；合成器 f15 成功是测试夹具未接隔离腿回调所致（G43 规划 §0 同口径） |
| 多轨上层轨叠化，上层右腿透明静帧 + mt（± crop） | 预览 / previewTimelineAt NO_ERROR，导出 UNSUPPORTED | f15 合成器 NO_ERROR，导出 / previewTimelineAt UNSUPPORTED | 三路 UNSUPPORTED | 缺口，同上 |
| 单轨叠化，左腿透明静帧 + mt，mask 64×36 | — | f15 三路 UNSUPPORTED | — | 维持拒绝 |
| 单轨叠化，左腿隔行 RGBA（无法判定透明度）+ mt | 三路 UNSUPPORTED | f15 三路 UNSUPPORTED | — | 维持拒绝 |

多轨底轨叠化未单独探针；编码阶段 RED 时补测并记录，不预设结论。

---

## 3. 设计方案

### 3.1 方案 A（推荐）：纯 Dart SDK 收窄三处开关 + 一处外层守卫

1. **隔离腿开关**：:2645 改为按条件传 true：该隔离腿属于叠化（由调用方传入，或在 _composeMaskedDissolveLegs 调用处区分），且腿资产为 decodeStillAlphaPng 非 null 的可解码静帧。非叠化转场隔离腿保持 false。
2. **上层轨隔离腿回调**：:1259 与 :5300 对叠化的上层轨隔离腿同样按条件放开。回调只拿到隔离腿文档（转场已移除），无法从文档判断转场类型；实现上可由隔离腿文档构造方附带标记，或在回调内根据 assetDocument（原工程）判断该片段是否为叠化腿。若编码时无法在不改 studio_document 的前提下区分叠化与非叠化，则退化为「只放开单轨路径」，并把上层轨列为后续，**不得**顺带放开非叠化转场。
3. **窗外帧**：:2289–2294 与 :2058–2063 的 !_clipIsTransitionLeg 条件，改为「不是任何转场腿，或仅是叠化（kind 为 dissolve，见 edit_algebra.dart:1636；非叠化转场以效果形式挂在片段上，编码时须确认其窗外帧现状不被放开）的腿」。需要新增私有判定 _clipIsDissolveOnlyTransitionLeg（读取 transitions 中该片段所属转场的类型），零改 studio_document。
4. **外层 g38TransformEffects 守卫**：:1741–1746 与 :1759–1764 对叠化的 g38TransformEffects 腿，改为与 G43 g34Effects 相同的 _refuseUndeterminableStillTransitionLeg（:1967–1988）：放行可解码透明静帧，仍拒绝 originalBlobHash 缺失或无法判定透明度的静帧。非叠化 g38TransformEffects 静帧腿保持原守卫（实际由 HANDLE_UNAVAILABLE 兜底）。
5. 像素路径完全复用 G40 / G42 既有函数，不新增像素算法；mask 尺寸、静帧尺寸、奇异矩阵、关键帧、损坏 mask 的既有拒绝保持不变。

### 3.2 备选方案与不选理由

| 方案 | 内容 | 不选理由 |
| --- | --- | --- |
| B | 只放开窗内帧（隔离腿开关），窗外帧 _clipIsTransitionLeg 不动 | 被编辑腿自身窗外帧仍两侧拒绝，对侧窗外帧预览 / 导出分歧仍在，缺口未闭合 |
| C | 删除 !_clipIsTransitionLeg 并把所有隔离腿开关置 true | 会放开非叠化转场腿的窗外帧与隔离腿，改变 wipe 等既有 HANDLE_UNAVAILABLE / 拒绝边界，回归面不可控 |
| D | 在转场分支内单独实现透明静帧 + mt 像素合成 | 重复 G40 / G42 逻辑，且绕开隔离腿 |
| E | 修改 C++ 保留静帧 alpha | 需改原生与 FFI、重建各端库，超出本线纯 Dart 范围 |

### 3.3 范围与 fail-closed 边界

纳入：单轨叠化（及可在不放开非叠化前提下接入的多轨上层轨叠化）中，腿为 G27 / G29 / G31 解码子集的可解码透明静帧 + 非恒等可逆静态 mask.transform，同片段效果恒等 / 缺省或非恒等静态 crop / transform2d / colorBasic，含静态 opacity。

保持拒绝 / 原错误码：
- 非叠化转场（wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom）静帧腿：HANDLE_UNAVAILABLE；
- mask / 效果关键帧、奇异矩阵：UNSUPPORTED_EDIT_TECHNIQUE；
- mask 尺寸 ≠ 帧尺寸、静帧尺寸 ≠ 帧尺寸：UNSUPPORTED_EDIT_TECHNIQUE；
- 无法判定透明度的静帧、originalBlobHash 缺失：UNSUPPORTED_EDIT_TECHNIQUE；
- 损坏 mask PNG：两侧同一非 NO_ERROR 错误码；
- 视频 / 不透明静帧腿（G39 / G41）、恒等 transform mask（G37 / G43）：逐字节不变。

### 3.4 退化与一致性保证

- 静帧不透明 → 与 G39 / G41 输出逐字节相同；
- mt 退化为恒等且有效果 → 与 G43 相同组合逐字节相同；mt 恒等且无效果 → 与透明静帧 + 恒等 mask 相同；
- 全 255 不 invert mask + mt → 与同一透明静帧无 mask 的叠化比较时，须注意 4116170e 无 mask 叠化窗内丢 alpha（G44 处理中）；G44 合入前该对照只在窗外帧断言 maxChannelDiff == 0，G44 合入后再扩展到窗内帧；
- 节目音频 PCM 不受影响（S8）。

### 3.5 与并行改动的冲突核对

- G44 860b83df 修改 _applyClipMaskIfAny 无 mask 早返回处（4116170e :1712–1715）并迁移 G43 S6；与本刀 :1741–1746 / :1759–1764、:2058–2063、:2289–2294、:2645、:1259、:5300 不重叠，但同在 studio_sdk.dart，合入时需按符号重定位。

---

## 4. 既有测试迁移审计（4116170e）

| 测试 | 位置 | 现状断言 | 迁移 |
| --- | --- | --- | --- |
| g39_transition_mask_transform_preview_export_20261219_test.dart S7 第 1 项 | :861–874 | 透明静帧 + mt 叠化 f15、f2 两侧 UNSUPPORTED_EDIT_TECHNIQUE | 改为 f2 / f15 / f28 三路 NO_ERROR 且预览 == 导出 |
| g40_transparent_still_mask_transform_preview_export_20261219_test.dart S7 第 1 项 | :980–996 | 单轨叠化左腿 f15、f2 两侧拒绝；f28 预览 NO_ERROR / 导出 UNSUPPORTED | 同上 |
| 同上 S7 第 2 项 | :998–1026 | 上层轨叠化 f2 / f15 previewTimelineAt 与导出拒绝；f28 预览 NO_ERROR / 导出拒绝；wipe 维持 HANDLE_UNAVAILABLE | 若上层轨纳入：叠化改为成功且一致；wipe 不变。若上层轨不纳入：不改并如实记录 |
| g41_transition_mask_transform_effects_preview_export_20261219_test.dart S7 第 1 项 | :896–910 | 透明静帧 + mt + 效果叠化 f15、f2 两侧拒绝 | 改为成功且一致 |
| g42_transparent_still_mask_transform_effects_preview_export_20261219_test.dart S7 第 1 项 | :956–969 | 单轨叠化 f2、f15 两侧拒绝 | 改为成功且一致 |
| 同上 S7 第 1b 项 | :970–986 | 上层轨叠化 f2、f15 previewTimelineAt 与导出拒绝 | 同 g40 上层轨处理 |
| g43_transition_transparent_still_mask_effects_preview_export_20261219_test.dart S7 第 1 项 | :1047–1069 | 左右腿 × ±效果：f15 与自身窗外帧两侧拒绝；对侧窗外帧预览 NO_ERROR / 导出拒绝（记录为已知分歧） | 改为 f2 / f15 / f28 全部成功且一致 |

合计：单轨相关 **5 处**必须迁移（g39、g40 第 1 项、g41、g42 第 1 项、g43）；上层轨 **2 处**（g40 第 2 项、g42 第 1b 项）视上层轨是否纳入决定。g36 / g38 S7 的叠化 mt 用例为视频腿，已在 G39 迁移为成功；g37 S7 mt 用例亦为视频腿。studio_document 层 g40 / g42 测试未锁定转场拒绝。以上均为本线非冻结测试。编码回归若发现其他锁定用例，先停下并在 R2 列出再送审。

---

## 5. 先红后绿 TDD 矩阵

RED：先落盘下列测试并运行，确认因现状拒绝（UNSUPPORTED_EDIT_TECHNIQUE）或窗外帧分歧而失败，再实现。

### 5.1 文档层 D1–D5（packages/studio_document/test/preview_export_consistency/g45_transition_transparent_still_mask_transform_20261219_test.dart，零 studio_document 改动，锁定既有语义）

| 编号 | 断言 |
| --- | --- |
| D1 | 单轨叠化，左腿透明静帧 + 非恒等 mt、无效果：clipMaskTransformSpec 准入成功并返回该 transform |
| D2 | 同上叠加 crop left 0.25：clipMaskTransformWithSameClipEffectsSpec 准入成功 |
| D3 | 奇异 mt、mask 关键帧：文档层准入拒绝 UNSUPPORTED_EDIT_TECHNIQUE |
| D4 | projectJsonWithIsolatedTransitionLeg 生成的隔离腿文档移除本轨转场，腿 clip 的 mask 与效果保持不变 |
| D5 | isCrossDissolvePoint 对叠化为 true，对 wipe 为 false |

### 5.2 SDK 端到端 S1–S8（packages/studio_sdk/test/preview_export_consistency/g45_transition_transparent_still_mask_transform_preview_export_20261219_test.dart；预览取合成器帧与 w.previewTimelineAt，导出取真实 exportVideo preEncoderRgbaDiagnostic；--concurrency=1 --timeout 2x）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨叠化左腿透明静帧 + mt 无效果：f12 / f15 / f18 三路 NO_ERROR 且预览 == 导出（RED：三路拒绝） |
| S2 | 同工程窗外帧 f2 / f28 三路成功且一致（RED：f2 两侧拒绝，f28 预览成功 / 导出拒绝）；右腿同组合 f2 / f15 / f28 同样成功 |
| S3 | 左 / 右腿透明静帧 + mt + crop / exposure / transform2d，invert=true：窗内外成功且一致 |
| S4 | 静态 opacity 0.5 只施加一次；G29 调色板 + tRNS / 16 位、G31 tRNS 透明静帧 + mt（± 效果）；两腿均为透明静帧 + mt |
| S5 | 像素：静帧透明区与 mask 映射外区域在黑底上为黑，可见区保留静帧颜色；mt 平移使 mask 边界按 transform 移动；alpha 通道为 255 |
| S6 | 不变量：不透明静帧 + mt（± 效果）与 4116170e 基线逐字节一致；mt 恒等退化与 G43 / G28 一致；多轨上层轨（纳入时）与底轨叠化记录并断言；全 255 mask 对照按 §3.4 处理 |
| S7 | fail-closed：wipe 透明 / 不透明静帧腿维持 HANDLE_UNAVAILABLE；关键帧、奇异矩阵、mask 尺寸不符、无法判定透明度静帧维持 UNSUPPORTED_EDIT_TECHNIQUE；损坏 mask 两侧同码非成功；§4 迁移后的既有用例 |
| S8 | 节目音频 PCM：有 / 无叠化透明静帧 + mt 逐字节一致 |

回归：G36、G38、G39、G40、G41、G42、G43（及已合入时的 G44）、§4 迁移文件全部通过。

---

## 6. 变更记录（R1）与诚实边界

- R1：基于 4116170e 实码与云端 Linux CPU 探针确认缺口，给出方案 A 与迁移清单。
- 仅云端 Linux CPU 本机口径；previewExportConsistent 整体仍为 false。
- 零触碰 native/、packages/studio_document/lib/、studio_editor_ui、studio_peer_ui / studio_peer_io、schemas/、LICENSE.core、docs/implementation/ 与冻结测试。

---

## 7. R2 TDD 编码实证与迁移记录（2026-12-19 Asia/Shanghai）

> **编码基线**：`bae526a9`（`feat/studio-foundation-20261125`，已含 UI Batch 44 `9c3a1147` 与 PEC G44 `bae526a9`）。
> **独立工作区与分支**：`/workspace/studio-pec-g45-code-20261219`，分支 `jiujiu/pec-g45-transition-transparent-still-mask-transform-code-20261219`，`remote.origin.pushurl = DISABLED`，未推送、未合入。
> **诚实口径**：仅限云端 Linux CPU 本机验证，`previewExportConsistent` 整体仍为 `false`；零触碰 `native/`、`packages/studio_document/lib/`、`studio_editor_ui/`、`studio_peer_ui/`、`studio_peer_io/`、`schemas/`、`LICENSE.core`、`docs/implementation/` 与冻结测试。

### 7.1 方案 A 实现与上层轨叠化判定依据

- **纯 Dart SDK 改动**：仅修改 `packages/studio_sdk/lib/studio_sdk.dart`：
  1. `_composeMaskedDissolveLegs` 向 `_sampleIsolatedTransitionLeg` 传入 `allowTransparentStillMaskTransform: true`；`_composeMaskedNonDissolveLegs` 维持默认 `false`。
  2. `_applyClipMaskIfAny` 中 `g38TransformEffects` 外层守卫在 `isCrossDissolvePoint(point)` 为真时切换为 `_refuseUndeterminableStillTransitionLeg`，非叠化维持 `_refuseNonOpaqueStillTransitionLeg`。
  3. 新增私有判定 `_clipIsNonDissolveTransitionLeg`（检查 `transitions` 中 `kind != 'dissolve'` 及全部 8 类非叠化转场效果 `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `irisWipe` / `clockWipe` / `zoom` 的 `leftClipId`/`rightClipId`）、`_clipIsDissolveOnlyTransitionLeg` 与 `_clipAllowsTransparentStillMaskTransform`，用于 G40/G42 窗外帧分支放行非转场或纯叠化转场腿，并严格拒绝非叠化转场腿。
  4. **上层轨叠化纳入依据**：`_composeS1StackedProgramFrame`（`studio_sdk.dart`）与 `exportVideo` 的 `previewIsolatedTransitionLegAt` 回调均可直接访问外层完整工程文档（`document` / `sampled`），通过私有函数 `_isolatedLegIsDissolveOnly(outerJson, isolatedLegDoc, time)` 从隔离腿文档定位当前帧 `clipId` 并在外层文档核验其为纯叠化转场腿后才放行 `allowTransparentStillMaskTransform: true`；非叠化（`wipe` 等）严格返回 `false` 且继续维持 `HANDLE_UNAVAILABLE`，零改 `studio_document/lib/` 与 `s1_native_cpu_frame_source.dart`。

### 7.2 严格先红后绿（RED → GREEN）与全量回归实证

| 阶段 | 命令与范围 | 结果 |
| --- | --- | --- |
| **文档层基线** | `studio_document`: `g45_transition_transparent_still_mask_transform_20261219_test.dart` (D1–D5) | **`5/5 All tests passed!`** |
| **RED（改 SDK 前）** | `studio_sdk` (`--concurrency=1 --timeout 2x`): `g45_transition_transparent_still_mask_transform_preview_export_20261219_test.dart` (S1–S8) | **`+1 -7`**（`RED_SDK_EXIT=1`；S7 fail-closed 通过，S1–S6 & S8 均稳定失败于 `UNSUPPORTED_EDIT_TECHNIQUE`） |
| **GREEN（改 SDK 后）** | `studio_sdk` (`--concurrency=1 --timeout 2x`): G45 S1–S8 | **`8/8 All tests passed!`**（S1–S6 全部三路 `maxChannelDiff == 0`，含多轨上层轨与底轨叠化、全 255 对照 G44 无 mask 窗内外 `maxChannelDiff == 0`；S8 音频 PCM `plain=768000 == g45=768000` 逐字节一致） |
| **静态分析** | `dart analyze` 全部新增与迁移的 7 份测试文件 | **`No issues found!`**（`studio_sdk.dart` 零新增 warning） |
| **全量回归** | `studio_sdk` (`--concurrency=1 --timeout 2x`): G39 (8/8, S4 独立复跑 `+1`), G40 (8/8), G41 (8/8), G42 (8/8), G43 (8/8, S7+S8 独立复跑 `+2`), G44 (8/8, S6–S8 独立复跑 `+3`) | **全部通过**（G39–G44 S8 音频 PCM 均为 `768000 == 768000`） |

### 7.3 既有测试迁移清单（8 处，均为本线非冻结测试）

1. `packages/studio_sdk/test/preview_export_consistency/g39_transition_mask_transform_preview_export_20261219_test.dart` S7 #1（原 `:861–874`）：单轨叠化透明静帧 + mt 迁移为 `f2 / f15 / f28` 三路 `NO_ERROR` 且 `preview == export`。
2. `packages/studio_sdk/test/preview_export_consistency/g40_transparent_still_mask_transform_preview_export_20261219_test.dart` S7 #1（原 `:980–996`）：单轨叠化透明静帧 + mt 迁移为 `f2 / f15 / f28` 三路 `NO_ERROR` 且 `preview == export`。
3. 同文件 S7 #2（原 `:998–1026`）：上层轨叠化迁移为 `f2 / f15 / f28` `previewTimelineAt == export`；上层轨 `wipe` 维持 `HANDLE_UNAVAILABLE` 不变。
4. `packages/studio_sdk/test/preview_export_consistency/g41_transition_mask_transform_effects_preview_export_20261219_test.dart` S7 #1（原 `:896–910`）：单轨叠化透明静帧 + mt + crop 迁移为 `f2 / f15 / f28` 三路 `NO_ERROR` 且 `preview == export`。
5. `packages/studio_sdk/test/preview_export_consistency/g42_transparent_still_mask_transform_effects_preview_export_20261219_test.dart` S7 #1（原 `:956–969`）：单轨叠化透明静帧 + mt + crop 迁移为 `f2 / f15 / f28` 三路 `NO_ERROR` 且 `preview == export`。
6. 同文件 S7 #1b（原 `:970–986`）：上层轨叠化透明静帧 + mt + crop 迁移为 `f2 / f15 / f28` `previewTimelineAt == export`。
7. `packages/studio_sdk/test/preview_export_consistency/g43_transition_transparent_still_mask_effects_preview_export_20261219_test.dart` S7 #1（原 `:1047–1069`）：左右腿 × ±效果叠化迁移为 `f2 / f15 / f28` 三路 `NO_ERROR` 且 `preview == export`。
8. `packages/studio_sdk/test/preview_export_consistency/g44_no_mask_dissolve_transparent_still_alpha_preview_export_20261219_test.dart` S7 #2（原 `:1098–1104`，G44 于 G45 R1 基线 `4116170e` 之后合入 `bae526a9`）：单轨叠化透明静帧 + 非恒等 `mask.transform` 迁移为 `f2 / f15 / f28` 三路 `NO_ERROR` 且 `preview == export`。
