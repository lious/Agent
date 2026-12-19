# PEC G43 纯文档规划 R1：单轨叠化转场窗口内透明静帧 + 恒等 transform 静态 mask + 同片段非恒等静态 crop / transform2d / colorBasic 的预览==导出一致（2026-12-19 Asia/Shanghai）

> **状态**：R1 规划，待 Studio开发 四方 4/4 审阅。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**5dd5a767**（feat/studio-foundation-20261125，已合入 PEC G42 编码 f3a6a464 → 5dd5a767）。规划工作区 /workspace/studio-pec-g43-plan-20261219，分支 jiujiu/pec-g43-plan-20261219，remote.origin.pushurl = DISABLED。下文行号均以 **5dd5a767** 实码为准，编码时按符号名重新定位。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理上述子集。仅云端 Linux CPU 本机验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 0. 缺口选择依据（5dd5a767 实码 + 云端 Linux CPU 探针）

探针：在规划工作区临时复制 G42 SDK 测试夹具，逐组合调用合成器预览 _preview、w.previewTimelineAt（产品预览路径）与真实 exportVideo preEncoderRgbaDiagnostic；探针文件未提交，提交前已删除。日志：/workspace/pec-g43-probe/run1.log。帧位：单轨叠化左腿 [0, 0.5s)、右腿 [0.5s, 1s)，叠化窗约 [10, 20] 帧；f2 为左腿窗外帧，f12 / f15 / f18 为窗内帧，f28 为右腿窗外帧。透明静帧为 G27 子集 RGBA PNG（左半 alpha 0）。

| 候选组合（5dd5a767） | 探针结果（preview / previewTimelineAt / export） | 结论 |
| --- | --- | --- |
| 单轨叠化，透明静帧腿，无 mask，无效果 / 非恒等 crop | 全部帧三路 NO_ERROR | 已支持，不是缺口 |
| 单轨叠化，透明静帧 + 恒等 transform mask，无效果（左腿或右腿） | 全部帧三路 NO_ERROR | 已支持（G28 经隔离腿），不是缺口；G42 §3.5 把它列为缺口不准确 |
| **单轨叠化，透明静帧 + 恒等 transform mask + 非恒等 crop（左腿）** | **窗内 f12 / f15 / f18 三路 UNSUPPORTED_EDIT_TECHNIQUE；窗外 f2、f28 预览与 previewTimelineAt 为 NO_ERROR，导出为 UNSUPPORTED_EDIT_TECHNIQUE** | **未实现，且窗外帧存在真实预览 / 导出分歧，选为本刀** |
| 多轨上层轨叠化，上层左腿透明静帧 + 恒等 transform mask + 非恒等 crop | f2 / f15 / f28 三路 NO_ERROR | 已支持（上层轨经隔离腿回调直接走 G35），回归 |
| 单轨 / 多轨叠化，透明静帧 + 非恒等 mask.transform（± 效果） | 左腿 f2 两侧拒绝；窗内两侧拒绝（多轨窗内合成器预览因测试夹具未接隔离腿回调而 NO_ERROR，previewTimelineAt 拒绝）；右腿窗外帧预览 NO_ERROR / 导出拒绝 | 未实现，留后续（§3.5） |
| 非叠化转场（wipe 等）静帧腿 | HANDLE_UNAVAILABLE（G32 S8 实测：静帧资产 streams=[]，lumaHandlesAvailable 要求流句柄） | 不做 |

选择理由：在「转场窗口内透明静帧」一族中，恒等 transform mask + 非恒等静态效果是最小、最干净且不与 G40 / G42 的非恒等 mask.transform 守卫链交叉的切片；它直接关闭一处两侧拒绝和一处窗外帧预览 / 导出分歧，并且可以完全复用隔离腿已有的 G35 路径。非恒等 mask.transform 的转场透明静帧需要同时放开隔离腿开关 allowTransparentStillMaskTransform 与 _clipIsTransitionLeg 守卫，并重新论证窗外帧一致性，适合作为后续独立切片。

---

## 1. 范围与现状核验

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 与本刀关系 |
| --- | --- | --- |
| G28 | 透明静帧 + 恒等 transform mask，非转场 | 退化 / 隔离腿基础 |
| G30 / G32 | 转场窗口内 mask（恒等 transform），视频 / 不透明静帧 | 隔离腿合成基础 |
| G33 | 透明静帧 + 非恒等效果，无 mask | 单轨叠化透明静帧 + crop 无 mask 已成功（探针） |
| G35 | 透明静帧 + 恒等 transform mask + 非恒等静态效果，非转场 | 本刀隔离腿复用的像素路径 |
| G37 | 转场窗口内 mask（恒等 transform）+ 非恒等静态效果，视频 / 不透明静帧 | 本刀在其透明静帧守卫上开口 |
| G39 / G41 | 转场窗口内非恒等 mask.transform（G41 叠加效果），视频 / 不透明静帧 | 不改，回归 |
| G40 / G42 | 透明静帧 + 非恒等 mask.transform（G42 叠加效果），非转场，且片段不属于任何转场 | 不改，回归 |

### 1.2 精确缺口

| 组合 | 5dd5a767 | G43 |
| --- | --- | --- |
| 单轨叠化，视频 / 不透明静帧 + 恒等 mask + 非恒等静态效果 | 成功（G37） | 不改（回归，逐字节） |
| 单轨叠化，透明静帧 + 恒等 mask，效果恒等 / 缺省 | 成功 | 不改（回归，逐字节） |
| 多轨上层轨叠化，透明静帧 + 恒等 mask + 非恒等静态效果 | 成功 | 不改（回归，逐字节） |
| 非转场，透明静帧 + 恒等 mask + 非恒等静态效果 | 成功（G35） | 不改（回归，逐字节） |
| **单轨叠化窗口内帧，任一腿为透明静帧（G27 / G29 / G31 解码子集）+ 恒等 transform 静态 mask + 同片段至少一个非恒等静态 crop / transform2d / colorBasic** | **两侧 UNSUPPORTED_EDIT_TECHNIQUE** | **本刀** |
| **同一工程的窗外帧（导出整条时间线经过窗内帧而失败）** | **预览 NO_ERROR / 导出 UNSUPPORTED_EDIT_TECHNIQUE** | **本刀（导出恢复成功，两侧逐字节一致）** |
| 同上 + 静态 opacity ≠ 1 | 同上拒绝 | **本刀**（隔离腿 opacity 固定 1.0，叠化合成时施加一次） |
| 单轨叠化，透明静帧 + 非恒等 mask.transform（± 效果） | 拒绝 | 不做，维持拒绝 |
| 非叠化转场静帧腿 | HANDLE_UNAVAILABLE | 不做，维持原错误码 |
| mask / 效果关键帧、mask 尺寸 ≠ 帧尺寸、静帧尺寸 ≠ 帧尺寸、无法判定透明度的静帧 | 拒绝 | 不做，维持拒绝与原错误码 |

### 1.3 拒绝点（5dd5a767 实码）

| 位置 | 现状 |
| --- | --- |
| studio_document s5_clip_mask.dart:127 起 isSkippableClipMask | G34 回退经 clipMaskWithSameClipEffectsSpec（s5_clip_mask_effects.dart:56）准入「恒等 mask + 非恒等静态效果」，文档层不区分透明度，**准入已放行**。 |
| studio_sdk.dart:1705 _applyClipMaskIfAny 转场分支 | point.secondary != null 时进入。 |
| studio_sdk.dart:1850–1902 _transitionLegMaskState | 恒等 mask + 非恒等静态效果 → :1873 返回 g34Effects。 |
| **studio_sdk.dart:1716–1734** | 任一腿为 g34Effects 或 g38TransformEffects 时，:1722–1727（左腿）与 :1729–1734（右腿）调用 _refuseNonOpaqueStillTransitionLeg。**这是窗内帧两侧共同的拒绝点。** |
| studio_sdk.dart:1905–1931 _refuseNonOpaqueStillTransitionLeg | 图片资产：decodeStillAlphaPng 非 null 时 opaque = !img.hasTransparency，否则 _isOpaqueNoTrnsPng；:1927–1929 不透明判定失败即抛 UNSUPPORTED_EDIT_TECHNIQUE。 |
| studio_sdk.dart:1741–1750 / :1751 起 | 守卫通过后分别进入 _composeMaskedDissolveLegs / _composeMaskedNonDissolveLegs。 |
| studio_sdk.dart:2570–2590 _sampleIsolatedTransitionLeg | 用 projectJsonWithIsolatedTransitionLeg（s5_upper_dissolve_layer.dart:79）去掉转场，:2588 传 allowTransparentStillMaskTransform: false。隔离腿 secondary == null，走非转场分支；恒等 mask + 非恒等效果进入 _applyClipMaskWithEffectsIfAny（:2296），:2325–2333 对透明静帧调用 G35 _applyStillAlphaMaskWithEffectsIfAny（:2403）。 |
| 窗外帧 | 预览只渲染被请求的窗外帧，secondary == null，直接走 G35 成功；导出逐帧渲染整条时间线，经过窗内帧时被 :1716–1734 守卫拒绝。因此窗外帧出现预览成功 / 导出拒绝。 |

多轨上层轨：上层轨叠化由 S1NativeCpuFrameSource 直接以隔离腿回调采样（:1252–1260、:5243 均传 allowTransparentStillMaskTransform: false），不经过单轨转场分支的守卫，所以隔离腿 G35 已渲染透明静帧，探针三路成功。

### 1.4 像素合成顺序（与 G35 / G37 对齐）

1. 隔离腿：Dart 解码透明静帧直通 RGBA，源坐标下覆盖率 = 静帧 alpha A × mask 覆盖率 m（恒等 transform，m = g/255，invert 时取补），再按 crop / transform2d 重采样，colorBasic 最后作用于 straight RGB（resampleStillAlphaMaskWithEffects，s5_still_alpha_mask_effects.dart:22）。
2. 隔离腿以 layerCoverage: true 输出直通 RGB + 覆盖率；叠化在 BT.709 场景线性光合成两腿（G30 / G37 既有 composeDissolveCoverageLayer 与黑底合成）。
3. 腿 opacity：隔离腿按 1.0 渲染，叠化合成时右腿 opacity 施加一次，与 G37 相同。
4. 退化：mask 全 255 且不 invert → 与同一透明静帧 + 同效果、无 mask 的叠化输出逐字节相同；效果全部恒等 → 与同一透明静帧 + 恒等 mask 无效果的叠化输出逐字节相同；静帧不透明 → 与 G37 输出逐字节相同。

---

## 2. 设计方案对比与选型

| 方案 | 内容 | 评价 |
| --- | --- | --- |
| **A（选用）** | 只收窄 :1716–1734 的透明静帧守卫：腿状态为 g34Effects 且该腿是 decodeStillAlphaPng 非 null、hasTransparency == true 的图片时不再拒绝，交由既有隔离腿 G35 路径渲染；g38TransformEffects 腿与无法判定透明度的静帧维持拒绝 | 只改守卫调用条件，不改 G35 像素函数、隔离腿回调、非转场分支与 mask.transform 守卫链；零新增公开 API；窗外帧分歧随窗内帧放行自然消除 |
| B | 在转场分支内为透明静帧单独实现像素合成 | 重复 G35 逻辑，且绕开隔离腿，风险与回归面更大 |
| C | 一次放开转场内透明静帧的全部组合（恒等 mask + 效果、非恒等 mt、mt + 效果） | 需同时改隔离腿开关与 _clipIsTransitionLeg 守卫，切片过大，且 mt 的左腿窗外帧当前两侧拒绝，需单独论证 |

**方案 A**：文档层准入不改；像素唯一真源仍是 G35；SDK 只收窄一处守卫。

---

## 3. 代码变更清单与 §3.8 非冻结测试迁移明细

### 3.1 准入子集（G43 v1）

同时满足：
1. 单轨叠化转场（isCrossDissolvePoint 为 true）；非叠化转场静帧腿维持 HANDLE_UNAVAILABLE；
2. 腿状态为 g34Effects：恒等 transform 静态 mask + 同片段至少一个非恒等静态 crop / transform2d / colorBasic，无关键帧；
3. 该腿资产 kind 为 image，decodeStillAlphaPng 非 null 且 hasTransparency == true；
4. 静帧尺寸 == 帧尺寸，mask 尺寸 == 帧尺寸（由隔离腿 G35 :2416–2425 继续把关）。

### 3.2 文档层

- 不新增文件、不改 s5_clip_mask*.dart / s5_still_*.dart；文档层准入已放行。

### 3.3 SDK 接入点 packages/studio_sdk/lib/studio_sdk.dart

- :1722–1727 与 :1729–1734：腿状态为 g34Effects 时，改为调用新私有方法 _refuseUndeterminableStillTransitionLeg（或给 _refuseNonOpaqueStillTransitionLeg 增加仅内部使用的命名参数），只在图片资产「decodeStillAlphaPng 为 null 且 _isOpaqueNoTrnsPng 为 false」或 originalBlobHash 缺失时抛 UNSUPPORTED_EDIT_TECHNIQUE；decodeStillAlphaPng 非 null 且 hasTransparency 时放行。
- 腿状态为 g38TransformEffects 时继续调用原 _refuseNonOpaqueStillTransitionLeg，行为逐字不变。
- 不改 _transitionLegMaskState、隔离腿回调、_sampleIsolatedTransitionLeg、非转场分支、G40 / G42 透明静帧分支；零新增公开 API。
- 若编码时发现 decodeStillAlphaPng 非 null 的透明静帧在隔离腿中尺寸不符，由 G35 既有检查拒绝，保持两侧同码。

### 3.4 退化与一致性保证

- 视频 / 不透明静帧腿：守卫判定 opaque 为 true，行为不变，G37 逐字节不变；
- 透明静帧 + 非恒等 mask.transform（腿状态 g36Transform / g38TransformEffects）：维持拒绝；
- 多轨上层轨：不经过该守卫，逐字节不变；
- 节目音频不受影响（S8 验证）。

### 3.5 仍未解决的缺口（本刀不做）

- 转场窗口内透明静帧 + 非恒等 mask.transform（含叠加效果、含左腿窗外帧两侧拒绝）；
- mask / crop / transform2d / colorBasic 关键帧 + mask；
- mask 尺寸 ≠ 帧尺寸；无法判定透明度或子集外静帧；
- 非叠化转场静帧腿（HANDLE_UNAVAILABLE）；单轨实时播放；
- G40 规划 §8.4 记录的已知限制：包外自行构造 S1NativeCpuFrameSource 且不提供 previewIsolatedTransitionLegAt 的调用方，上层轨转场隔离腿退回 previewLayerDocumentAt；本刀一致性口径只覆盖 StudioWorkspace 产品预览与导出路径。

### 3.6 错误码与静态门禁

- 不新增错误码；继续拒绝的组合维持 UNSUPPORTED_EDIT_TECHNIQUE 或 HANDLE_UNAVAILABLE。
- 不新增文档层文件；studio_sdk.dart 改动不引入新 import。
- docs/implementation/ 下检索 transparent still、clipMask、clip mask、clip_mask、g35_still_alpha、g37_transition 须 0 命中（DOCS_IMPL_0_HITS）。
- 零触碰 packages/studio_editor_ui/、studio_peer_ui、studio_peer_io、字幕、音频域、C++/FFI、schemas/、LICENSE.core、docs/implementation/、冻结测试。

### 3.8 既有非冻结测试迁移审计（需四方明确确认）

在 5dd5a767 检索 packages/studio_sdk/test/ 与 packages/studio_document/test/ 中涉及「转场窗口 + 透明静帧 + 恒等 transform mask + 非恒等效果」的断言。

**需要迁移（1 处，SDK 端到端层）**：

| # | 文件 | 测试 | 行号 | 现状 | G43 迁移方式 |
| --- | --- | --- | --- | --- | --- |
| 1 | packages/studio_sdk/test/preview_export_consistency/g37_transition_clip_mask_effects_preview_export_20261219_test.dart | S7 'fail-closed boundaries: transparent still, …'（:917） | 注释 :921；夹具 :922–933（dissolve / wipe，左腿透明静帧 + halfPng 恒等 mask + scaleHalf）；断言 **:937–941**，其中 :938 dissolve 期望 UNSUPPORTED_EDIT_TECHNIQUE | dissolve 两侧 UNSUPPORTED_EDIT_TECHNIQUE；wipe 两侧 HANDLE_UNAVAILABLE | 仅 dissolve 改为帧 15 两侧 NO_ERROR 且预览 == 导出逐字节，并补窗外帧 2 / 28 两侧成功且一致；wipe 分支维持 HANDLE_UNAVAILABLE |

**兼容、无需迁移**：

| 文件 | 位置 | 原因 |
| --- | --- | --- |
| g35 SDK S7 | :938–960，dissolve 左腿透明静帧 + mask + scale；:959 expect(tr.$2, tr.$1)，:960 仅当成功时校验一致 | 不断言拒绝，放行后仍通过；建议编码时在 R2 记录其变为 NO_ERROR |
| g33 SDK S8 | :1025–1065，叠化透明静帧 + transform2d，无 mask | 无 mask，探针已成功 |
| g39 SDK S7 第 1 项 | :861–874，dissolve 透明静帧 + mt | 非恒等 mt，继续拒绝 |
| g40 SDK S7 第 1、2 项 | :980–1026，单轨 / 多轨透明静帧 + mt | 非恒等 mt，继续拒绝 |
| g41 SDK S7 第 1 项 | :896–909，dissolve 透明静帧 + mt + crop | 非恒等 mt，继续拒绝 |
| g42 SDK S7 第 1、1b 项 | :956–985，转场工程透明静帧 + mt + crop | 非恒等 mt，继续拒绝 |
| g37 SDK S7 wipe 透明静帧 | :938–940 | HANDLE_UNAVAILABLE，不变 |

**冻结判定**：g37 SDK 测试为本线自有测试；编码前须再跑一次 docs/implementation/ 检索确认 0 命中。

**审计结论**：需迁移 **1 处**。若编码回归发现其他锁定用例，先停下并在 R2 列出后再送审。

### 3.9 文件冲突核对

- 本刀只改 studio_sdk.dart :1716–1734 附近的守卫条件与一个新私有方法。美术 UI Batch 41、XD10 Batch 39 不涉及 studio_sdk.dart 采样路径。

### 3.10 编码阶段文件清单（TDD 先红后绿）

1. 新增 §4.1 文档层测试与 §4.2 SDK 端到端测试，先运行取得 RED。
2. 修改 packages/studio_sdk/lib/studio_sdk.dart：§3.3 守卫收窄。
3. 迁移 §3.8 第 1 处。
4. 本文档追加 R2 编码与验证记录。

### 3.11 方案 A 自审清单

- 只对 g34Effects 腿放开可解码透明静帧；g38TransformEffects 腿继续原守卫；
- 无法判定透明度（decodeStillAlphaPng 为 null 且非不透明无 tRNS）继续拒绝；
- 不改隔离腿的 allowTransparentStillMaskTransform: false，保证 mt 透明静帧仍被 G40 / G42 守卫拒绝；
- 窗外帧一致性由窗内帧放行带来，S7 须实测 f2 / f28；
- 非叠化转场静帧腿维持 HANDLE_UNAVAILABLE；
- 若退化关系无法逐字节成立，先停下并在 R2 说明，不放宽断言。

---

## 4. 先红后绿 TDD 矩阵

RED：先写下列测试并运行，确认因现状拒绝而失败，再实现。

### 4.1 文档层 D1–D5（packages/studio_document/test/preview_export_consistency/g43_transition_transparent_still_mask_effects_20261219_test.dart）

| 编号 | 断言 |
| --- | --- |
| D1 | 单轨叠化工程，左腿透明静帧 + 恒等 mask + 非恒等 crop：clipMaskWithSameClipEffectsSpec 返回 spec、clipMaskSameClipEffectsActive 为 true、isSkippableClipMask 为 true |
| D2 | 退化：全 255 不 invert mask + 效果 == resampleStillAlphaWithEffects 逐字节；效果恒等时 resampleStillAlphaMaskWithEffects == G28 composeStillAlphaMaskCoverageLayer 逐字节 |
| D3 | projectJsonWithIsolatedTransitionLeg 生成的隔离腿文档去掉转场，且腿 clip 的 mask 与 crop 保持不变 |
| D4 | 右腿透明静帧 + 恒等 mask + 非恒等 colorBasic 同样被文档层准入 |
| D5 | mask 关键帧、效果关键帧、非恒等 mask.transform 仍被 clipMaskWithSameClipEffectsSpec 以 UNSUPPORTED_EDIT_TECHNIQUE 拒绝 |

### 4.2 SDK 端到端 S1–S8（packages/studio_sdk/test/preview_export_consistency/g43_transition_transparent_still_mask_effects_preview_export_20261219_test.dart；预览同时取合成器帧与 w.previewTimelineAt，导出取真实 exportVideo preEncoderRgbaDiagnostic，--concurrency=1 --timeout 2x）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨叠化，左腿透明 RGBA 静帧 + 左右半 mask + crop left 0.25：窗内 f12 / f15 / f18 两侧成功，预览 == 导出 |
| S2 | 同一工程窗外 f2 / f28：两侧成功且一致（修复窗外导出拒绝） |
| S3 | 右腿透明静帧 + 恒等 mask + exposure +1；invert=true：窗内与窗外两侧成功且一致 |
| S4 | transform2d scale 0.5 / 旋转 + 静态 opacity 0.5：opacity 只施加一次；G29 调色板 + tRNS / 16 位、G31 颜色类型 0 / 2 + tRNS 透明静帧同样成功且一致 |
| S5 | 像素断言：静帧透明区与 mask 0 区在黑底为黑；crop 裁掉区为黑；可见区保留静帧颜色 |
| S6 | 不变量：全 255 不 invert mask == 同静帧 + 同效果无 mask 的叠化（记录最大通道差）；效果恒等 == 同静帧 + 恒等 mask 无效果；多轨上层轨同组合与 5dd5a767 基线逐字节一致 |
| S7 | fail-closed：透明静帧 + 非恒等 mt（± 效果）转场腿维持拒绝且两侧同码；非叠化 wipe 透明静帧腿维持 HANDLE_UNAVAILABLE；mask / 效果关键帧、mask 尺寸不符、无法判定透明度静帧维持拒绝；损坏 mask 两侧同码非成功；G35 / G37 / G40 / G42 回归逐字节不变；§3.8 第 1 处迁移后成功 |
| S8 | 节目音频 PCM 有 / 无叠化透明静帧 + 恒等 mask + 效果逐字节不变 |

---

## 5. 变更记录（R1）与诚实边界声明

- **R1（2026-12-19）**：基于 5dd5a767 实码与云端 Linux CPU 探针编写。确认任务候选「转场窗口内透明静帧 + 静态 mask」在无效果时已支持；确认真实缺口为「单轨叠化窗口内透明静帧 + 恒等 transform mask + 非恒等静态效果」，拒绝点为 studio_sdk.dart:1716–1734 经 _refuseNonOpaqueStillTransitionLeg（:1927–1929），并伴随窗外帧预览成功 / 导出拒绝；多轨上层轨同组合已成功。确认 §3.8 需迁移 1 处（g37 SDK S7 dissolve 分支 :938–941）。临时探针文件已在提交前删除。
- 编码完成后在本文档追加 R2 实证记录（RED / GREEN 输出、回归结果、迁移前后差异）。
- **诚实边界**：仅云端 Linux CPU 本机单测与静态门禁口径；**预览与导出整体仍然不一致**；不宣称六端真机、付费接口或商店发行验收。


---

## 6. R2 编码与验证记录（2026-12-19 Asia/Shanghai，编码工作区 /workspace/studio-pec-g43-code-20261219，分支 jiujiu/pec-g43-transparent-still-identity-mask-effects-transition-code-20261219，基线 a75605d1，push=DISABLED）

> **状态**：R2 编码完成，待 4/4 独立复测审阅。未推送。
> **诚实口径**：仅云端 Linux CPU 本机单测与静态门禁口径；**预览与导出整体仍然不一致（previewExportConsistent 维持 false）**；不宣称六端真机、付费接口或商店发行验收。

### 6.1 相对 R1 的全部编码改动

1. **方案 A 实现（packages/studio_sdk/lib/studio_sdk.dart，+61/-4）**：在单轨转场腿守卫处，仅当腿为 g34Effects（恒等 transform 静态 mask + 非恒等静态同片段效果）且转场为叠化（isCrossDissolvePoint）时，改用新增私有方法 _refuseUndeterminableStillTransitionLeg：视频、不透明静帧、可解码透明静帧（decodeStillAlphaPng 非 null）放行；originalBlobHash 缺失、或 decodeStillAlphaPng 为 null 且非不透明无 tRNS PNG 的无法判定透明度静帧仍以 UNSUPPORTED_EDIT_TECHNIQUE 拒绝。g38TransformEffects 腿（非恒等 mask.transform）与非叠化转场静帧腿继续走原 _refuseNonOpaqueStillTransitionLeg，维持 fail-closed。零改 studio_document，零改公开 API，零新增 import。
2. **§3.8 迁移（仅 1 处）**：packages/studio_sdk/test/preview_export_consistency/g37_transition_clip_mask_effects_preview_export_20261219_test.dart S7 透明静帧分支原 :938–941，仅 dissolve 分支改为帧 15 两侧 NO_ERROR、预览 == 导出，并补窗外帧 2 / 28 两侧成功且一致；wipe 分支维持 HANDLE_UNAVAILABLE。未发现其他需迁移的锁定用例。
3. **新增测试**：文档层 g43_transition_transparent_still_mask_effects_20261219_test.dart（D1–D5）与 SDK 端到端 g43_transition_transparent_still_mask_effects_preview_export_20261219_test.dart（S1–S8）。
4. **S6 调整（透明披露，见 §6.2）**：S6 的「全 255 不 invert mask == 无 mask」在窗外帧 f2 / f28 保持 maxChannelDiff == 0；窗内帧 f15 改为：断言 mask 路径 preview == export（bothSides 内含 previewTimelineAt NO_ERROR 与合成器预览 == 真实导出 preEncoderRgbaDiagnostic）且确实保留透明静帧 alpha（静帧透明左半 x=0.35 与不透明右半 x=0.75 像素不同），并断言既有无 mask 叠化路径在窗内丢弃静帧 alpha（与保留 alpha 的 mask 路径 maxChannelDiff > 0，且无 mask 路径两半像素差小于 mask 路径）。「效果恒等 + mask == 无效果 + mask」在 f2 / f15 / f28 全部保持 maxChannelDiff == 0；多轨上层轨断言原样未改。另：S6 完整跑完（含多轨上层轨）约需 84 秒，超过 --timeout 2x 的 60 秒默认上限，因此给 S6 加上与 S4 相同的 timeout: const Timeout(Duration(minutes: 8))；这只是测试时限，不改任何断言。

### 6.2 §3.11 透明披露：S6 发现的既有无 mask 叠化窗内静帧 alpha 丢失

- 窗外帧：全 255 不 invert mask 与无 mask 逐字节一致，leg=0 / leg=1 在 f2、f28 均 maxChannelDiff=0。
- 窗内帧 f15：leg=0 maxChannelDiff=160，leg=1 maxChannelDiff=60。mask 路径保留静帧 alpha：leg=0 透明半 [0, 72, 0, 255]（显示另一腿绿色）vs 不透明半 [162, 80, 37, 255]，两半差 162；leg=1 透明半 [180, 12, 0, 255] vs 不透明半 [243, 32, 37, 255]，两半差 63。无 mask 路径丢弃静帧 alpha：leg=0 两半均为 [160, 79, 34, 255]，leg=1 两半均为 [240, 30, 33, 255]，两半差均为 0。
- 该现象在无效果时同样可复现（临时探针，已删除）：无效果的全 255 mask vs 无 mask，leg=0 f15 maxChannelDiff=160，leg=1 f15 maxChannelDiff=60，f2 / f28 为 0。因此这是既有无 mask 叠化路径的缺口，不是 G43 引入的。
- 处理：G43 保持 mask 路径正确的 alpha 保留，不为了与有损的无 mask 路径对齐而破坏 alpha 保留。「无 mask 叠化窗内透明静帧 alpha 保留」拆分为单独的后续 PEC 切片跟踪。

### 6.3 RED 实证

- 先落盘 D1–D5 与 S1–S8，再实现：SDK 端到端 S1–S7 因现状拒绝失败，结果 +1 -7，退出码 1（S8 音频不变量在 RED 阶段即通过）。

### 6.4 GREEN 验证（云端 Linux CPU 本机）

| 套件 | 结果 |
| --- | --- |
| studio_document preview_export_consistency 全量 | 519/519 All tests passed! |
| SDK G43 S1–S8（--concurrency=1 --timeout 2x） | 8/8 All tests passed! |
| SDK g35 | 8/8 All tests passed! |
| SDK g37（含 §3.8 迁移） | 8/8 All tests passed! |
| SDK g39 | 8/8 All tests passed! |
| SDK g40 | 8/8 All tests passed! |
| SDK g41 | 8/8 All tests passed! |
| SDK g42 | 8/8 All tests passed! |

- S3：右腿 invert=true（s3）与 invert=false（s3b）在 f2 / f12 / f15 / f18 / f28 三路均 NO_ERROR 且预览 == 导出。
- S6：见 §6.2；identity-effects vs no-effects 两腿 f2 / f15 / f28 均 maxChannelDiff=0；多轨上层轨两腿 f2 / f15 / f28 均 NO_ERROR 且一致。
- S8：节目音频 PCM plain=768000 字节，g43=768000 字节，逐字节一致。
- dart analyze：3 份测试文件（g43 文档层、g43 SDK、g37 SDK）No issues found!；studio_sdk.dart 仅有基线 a75605d1 已存在的 6 条 warning/info，0 新增。
- docs/implementation/ 检索 transparent still / clipMask / clip mask / clip_mask / g35_still_alpha / g37_transition：0 命中（DOCS_IMPL_0_HITS）。
- 边界：零触碰 studio_editor_ui、studio_peer_ui、studio_peer_io、字幕/音频域、C++/FFI、schema v9、LICENSE.core、docs/implementation/ 与冻结测试；临时探针文件已在提交前删除。
