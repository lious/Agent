# PEC G40 纯文档规划：G27 / G29 / G31 子集内透明 PNG 静帧 + 非恒等、可逆、静态 mask.transform（同片段效果恒等 / 缺省，非转场窗口）的预览==导出一致（2026-12-19 Asia/Shanghai）

> **状态**：R1 规划已 4/4 通过（80180f46）；R2 编码完成（见 §8），待四方 4/4 独立复测。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**dca54524**（feat/studio-foundation-20261125；已合入 UI Batch 38 → 03abe00b、XD10 Batch 36 → dca54524）。规划工作区 /workspace/studio-pec-g40-plan-20261219，分支 jiujiu/pec-g40-plan-20261219，remote.origin.pushurl = DISABLED。下文行号均以 **dca54524** 为准；git diff 03abe00b..dca54524 只含 XD10 Batch 36 的 studio_peer_ui 与文档，不涉及 studio_sdk.dart 与 studio_document 的 mask / 静帧路径，所以 03abe00b 上的探针结论同样适用于 dca54524。编码时按符号名定位。
> **在审前置**：PEC G39 编码 **1d876370**（基线 ef7191bd，在审）修改 studio_sdk.dart 的 _transitionLegMaskState 与 _TransitionLegMaskState，尚未合入。本规划按 §3.3 的开关设计与 G39 解耦，合入顺序任意。
> **范围来源**：本刀范围由任务说明锁定为「透明静帧 + 非恒等可逆静态 mask.transform」。G39 规划 §0 曾把「转场窗口内非恒等 mask.transform + 同片段非恒等静态效果」记作 G40，本规划不采用该编号归属，该项仍列为后续缺口（§3.5）。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理上述子集。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 0. 缺口选择依据

| 候选 | dca54524（= 03abe00b 的 studio_sdk）实码与探针 | 结论 |
| --- | --- | --- |
| 1. 透明静帧 + 非恒等可逆静态 mask.transform（非转场，同片段效果恒等 / 缺省） | _applyTransformedClipMaskIfAny（studio_sdk.dart:2022 起）对图片资产判定不透明失败即抛 UNSUPPORTED_EDIT_TECHNIQUE；探针：单轨、invert、缩放、灰度+alpha、PiP 上层轨均两侧拒绝；对照「透明静帧 + 恒等 transform mask」（G28）两侧成功且逐字节一致 | **未实现，锁定为本刀** |
| 2. 关键帧效果 + 静态 clip mask | 探针：opacity 关键帧 + 静态 mask（transform 恒等与非恒等）在帧 1 / 15 / 28 **已两侧成功且逐字节一致**，不是缺口；crop / 曝光 / transform2d 关键帧 + 静态 mask 两侧拒绝，但要在文档层放开关键帧准入并逐帧求值，牵涉 G34 / G38 准入链 | 不做，留后续 |
| 3. mask 关键帧 | 探针：两侧拒绝；mask 关键帧的参数语义（transform 数组如何插值）规格未定义 | 不做，留后续 |

---

## 1. 现状与精确缺口

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 状态 |
| --- | --- | --- |
| G26 | 片段 mask：静态、transform 恒等、同片段效果缺失 / 禁用 / 恒等且静态、非转场 | 已合入 |
| G27 / G29 / G31 | 静帧自身 alpha（RGBA / 灰度+alpha；调色板 + tRNS、16 位；颜色类型 0 / 2 + tRNS 色键），无效果、无 mask | 已合入 |
| G28 | 透明静帧 + G26 准入 mask（transform 恒等，无效果） | 已合入 |
| G30 / G32 | 叠化 / 非叠化转场窗口内的 G26 mask | 已合入 |
| G33 | 透明静帧 + 非恒等 crop / colorBasic / transform2d，无 mask | 已合入 |
| G34 / G35 | mask + 非恒等静态效果（视频 / 不透明静帧；透明静帧），非转场 | 已合入 |
| G36 | 非恒等可逆静态 mask.transform，视频 / 不透明静帧，同片段效果恒等 / 缺省，非转场 | 已合入 |
| G37 | 转场窗口内 mask（transform 恒等）+ 非恒等静态效果 | 已合入 |
| G38 | 非恒等 mask.transform + 同片段非恒等静态效果，视频 / 不透明静帧，非转场 | 已合入 |
| G39 | 转场窗口内非恒等可逆静态 mask.transform，同片段效果恒等 / 缺省 | 编码 1d876370 在审 |

### 1.2 精确缺口

| 组合 | dca54524 | G40 |
| --- | --- | --- |
| 视频 / 不透明静帧 + 非恒等 mask.transform，非转场 | 成功（G36） | 不改（回归，逐字节） |
| 透明静帧 + 恒等 transform mask，非转场 | 成功（G28） | 不改（回归，逐字节） |
| **透明静帧（G27 / G29 / G31 子集）+ 非恒等可逆静态 mask.transform，同片段效果恒等 / 缺省，非转场，单轨** | **两侧 UNSUPPORTED_EDIT_TECHNIQUE** | **本刀** |
| **同上，多轨 PiP 上层轨透明静帧** | **两侧 UNSUPPORTED_EDIT_TECHNIQUE** | **本刀** |
| 透明静帧 + 非恒等 mask.transform + 同片段非恒等静态效果 | 两侧拒绝 | 不做 |
| 转场窗口内（含同一转场工程的窗外帧，见 §1.5）透明静帧腿 + 非恒等 mask.transform | 两侧拒绝（窗外对侧腿帧：预览成功、导出失败） | 不做，维持拒绝（含窗外帧） |

### 1.3 拒绝点（dca54524 实码）

| 位置 | 现状 |
| --- | --- |
| packages/studio_document/lib/s5_clip_mask.dart clipMaskSpec | 非恒等 transform 抛 UNSUPPORTED_EDIT_TECHNIQUE。 |
| s5_clip_mask.dart isSkippableClipMask | G36 回退调用 clipMaskTransformSpec，非恒等 transform + 效果恒等 / 缺省已准入。**文档层不区分静帧是否透明，准入已放行。** |
| packages/studio_document/lib/s5_still_image_alpha.dart:24 stillImageAlphaEligible、:118 stillImageAlphaMaskEligible | 内部调用 clipMaskSpec，非恒等 transform 时抛错。 |
| packages/studio_sdk/lib/studio_sdk.dart:1396 _applyStillAlphaIfAny | G36 分支：非转场且 _clipMaskTransformAdmitted 时吞掉该错误，g27Eligible 保持 false。 |
| studio_sdk.dart:1472 → :1585 _applyStillAlphaMaskIfAny | stillImageAlphaMaskEligible 抛错后，同样条件下返回原帧（native 帧，静帧自身 alpha 已被 native 丢弃），不置 _g28HandledFrame。 |
| studio_sdk.dart:1679 _applyClipMaskIfAny 非转场分支 → :1751 clipMaskTransformSpec → :1776 | 转入 _applyTransformedClipMaskIfAny。 |
| studio_sdk.dart:2022 起 _applyTransformedClipMaskIfAny | 图片资产：decodeStillAlphaPng 非 null 时 opaque = !img.hasTransparency，否则 opaque = _isOpaqueNoTrnsPng(bytes)；**不透明判定失败（透明或无法判定）即抛 UNSUPPORTED_EDIT_TECHNIQUE**。这是本缺口两侧共同的拒绝点。 |
| studio_sdk.dart:2374 _sampleIsolatedTransitionLeg；s1_native_cpu_frame_source.dart:406 起多轨上层轨转场隔离 | 隔离腿工程由 projectJsonWithIsolatedTransitionLeg 生成，去掉转场，隔离腿 secondary == null，因此**与普通非转场帧走同一条 G36 路径**。只看 point.secondary 无法区分二者。 |

### 1.4 探针（云端 Linux CPU 本机；临时探针文件运行后已删除）

预览 = S1ProgramCompositor 时间线合成帧；导出 = 真实 exportVideo 的 preEncoderRgbaDiagnostic。单轨 128×72，mask 为左半 0 / 右半 255 的 halfMask；mt 指非恒等 mask.transform。

**03abe00b（studio_sdk 与 dca54524 相同）**

| 工程 | 帧 | 预览 | 导出 |
| --- | --- | --- | --- |
| RGBA 透明静帧（左半 alpha 0）+ halfMask + [1, 0, 0, 1, 4, 0] | 1 | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE |
| 同上，[2, 0, 0, 2, 0, 0] | 1 | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE |
| 灰度+alpha 透明静帧 + mt | 1 | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE |
| RGBA 透明静帧 + 渐变 mask + mt + invert | 1 | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE |
| RGBA 透明静帧 + mt + crop left 0.25 | 1 | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE |
| PiP 上层轨 RGBA 透明静帧 + mt | 1 | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE |
| 对照：RGBA 透明静帧 + 恒等 transform mask（G28） | 1 | NO_ERROR | NO_ERROR，逐字节一致 |
| opacity 关键帧 + 静态 mask（transform 恒等 / 非恒等） | 1 / 15 / 28 | NO_ERROR | NO_ERROR，逐字节一致 |
| crop / 曝光 / transform2d 关键帧 + 静态 mask | 1 / 15 / 28 | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE |
| mask 关键帧 | 15 | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE |

**G39 编码 1d876370（只读探针，用于核对转场工程）**：单轨 / 多轨 dissolve，red [0..0.5s) → green [0.5s..1s)，窗内帧 15，窗外帧 2（左腿）/ 28（右腿）；左腿换成透明静帧 + mt。

| 工程 | 帧 15 | 帧 2 | 帧 28 |
| --- | --- | --- | --- |
| 单轨 dissolve，左腿透明静帧 + mt | 两侧 UNSUPPORTED_EDIT_TECHNIQUE | 两侧 UNSUPPORTED_EDIT_TECHNIQUE | **预览 NO_ERROR、导出 UNSUPPORTED_EDIT_TECHNIQUE** |
| 多轨上层轨 dissolve，上层左腿透明静帧 + mt | 两侧 UNSUPPORTED_EDIT_TECHNIQUE | 两侧 UNSUPPORTED_EDIT_TECHNIQUE | **预览 NO_ERROR、导出 UNSUPPORTED_EDIT_TECHNIQUE** |
| 多轨上层轨 wipe，上层左腿透明静帧 + mt | 两侧 HANDLE_UNAVAILABLE | 两侧 HANDLE_UNAVAILABLE | 两侧 HANDLE_UNAVAILABLE |

### 1.5 由探针得出的两条设计约束

1. **隔离腿不可由 secondary 区分**：隔离腿会到达 _applyTransformedClipMaskIfAny，若在该函数内无条件放开透明静帧，转场窗口内的透明静帧腿也会被放开，G39 S7 第 1 项（帧 15 两侧拒绝）失效。因此需要显式开关，默认关闭，只在非隔离采样入口打开（§3.3）。
2. **转场工程的窗外帧**：导出逐帧渲染整条时间线，只要窗内帧仍拒绝，导出整体失败；而窗外帧 2 是左腿透明静帧本身的非转场采样。若 G40 放开窗外帧 2，会出现「预览成功、导出失败」的新分歧，G39 S7 第 1 项帧 2 也会失效。因此 G40 只在**该片段不是任何转场的左腿或右腿**时放开；属于转场的片段即使在窗外也维持现状拒绝（§3.1）。

### 1.6 像素与 alpha 合成语义

- mask.transform 沿用 G36 约定：Canvas / SVG [a, b, c, d, e, f]，把 mask 像素坐标映射到源像素坐标。clipMaskCoverageAt（s5_clip_mask_transform.dart:172 起）对输出像素中心 (x+0.5, y+0.5) 做逆映射，减 0.5 后双线性取样，mask 之外按 0，invert 时取 1 − m。
- 本刀限定同片段 crop / transform2d / colorBasic 恒等 / 缺省 / 禁用且静态，源坐标等于帧坐标，与 G28 相同。
- 设静帧自身 alpha 为 A（0–255），该像素的变换后 mask 覆盖率为 m ∈ [0, 1]：
  - **coverage 口径（多轨图层）**：C' = round(A · m)，截断到 [0, 255]；直通 RGB 保持不变，C' == 0 时 RGB 清零。片段 opacity 不在此施加，叠轨时施加一次。这是 G28 composeStillAlphaMaskCoverageLayer 的推广：G28 的 m = g/255，本刀的 m 为逆映射双线性值。
  - **黑底口径（单轨）**：a_eff = (A / 255) · m · (opacityQ16 / 65536)；每通道 out = a_eff == 0 ? 0 : encodeBt709(decodeBt709(v) · a_eff)；alpha 输出 255。opacity 只施加一次，沿用 G28 composeStillAlphaMaskBlackComposite 的口径。
  - 非黑背景（G15）与下层轨由后续合成按 coverage 叠加，本刀不改合成。
- 退化关系：m 恒为 1（mask 全 255 且不 invert，映射范围内）时等于 G27 透明静帧；transform 恒等时逐字节等于 G28；A 恒为 255 时 coverage 口径逐字节等于 G36 视频 / 不透明静帧的 coverage 输出。
- 静帧像素取自 decodeStillAlphaPng 解码的直通 RGBA，而不是 native 帧（native 已丢弃静帧 alpha）。尺寸不等于帧尺寸时维持现状拒绝。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| **A** | _applyTransformedClipMaskIfAny 增加命名参数 bool allowTransparentStill = false。在不透明判定失败分支中：仅当 allowTransparentStill 为 true、img != null 且 img.hasTransparency、静帧尺寸等于帧尺寸、且该片段不属于任何转场时，用解码直通 RGBA 按 §1.6 施加变换 mask；其余维持拒绝。allowTransparentStill 由 _previewTimelineDocument 经 _applyClipMaskIfAny 传入；公开预览 / 导出 / 图层入口默认 true；_sampleIsolatedTransitionLeg 传 false；s1_native_cpu_frame_source.dart 的多轨上层轨转场隔离采样改用新增的可选隔离腿采样回调（默认 false 语义），回调为空时退回 previewLayerDocumentAt（已知限制，见 §3.3） | 复用 G36 逆映射双线性与 G28 alpha 合成口径；默认 false 使所有隔离腿维持拒绝，G39 无需改动；新增回调只在隔离腿调用点替换，普通图层采样不变 | 需要给 _previewTimelineDocument、_applyClipMaskIfAny 透传一个内部参数；需要改 s1_native_cpu_frame_source.dart 的隔离腿调用点（G39 未改该文件） | **推荐** |
| B | 在 _applyTransformedClipMaskIfAny 内无条件放开透明静帧 | 改动最少 | 隔离腿一并放开，破坏 G39 S7 转场内拒绝；与锁定范围「非转场窗口」不符 | 否决 |
| C | 用 Zone 或实例字段在隔离采样期间传递标记 | 不改函数签名 | 并发采样时状态互相干扰；隐式状态难审查 | 否决 |
| D | 先按 G28 在源坐标合成「静帧 alpha × 未变换 mask」，再对结果做 mask 逆变换 | — | 变换作用于已乘 mask 的颜色，语义错误 | 否决 |
| E | 修改 native 保留静帧 alpha 并支持 mask transform | — | 触及 C++ / FFI，违反零 C++ 红线 | 否决 |

---

## 3. 技术规格（方案 A）

### 3.1 准入子集（G40 v1）

同时满足以下条件时按本刀渲染：
1. 采样点不在转场窗口内，且不是隔离转场腿（由 §3.3 开关保证）；
2. 该片段不是工程中任何转场的 leftClipId 或 rightClipId（§1.5 第 2 条）；
3. clipMaskTransformSpec 返回非 null（G36：mask 合法、静态、transform 为 6 个有限数值、可逆、非恒等、同片段 crop / transform2d / colorBasic 缺失 / 禁用 / 恒等且静态）；
4. 资产 kind 为 image，decodeStillAlphaPng 返回非 null 且 hasTransparency == true（G27 / G29 / G31 解码子集）；
5. 静帧尺寸 == 帧尺寸，mask 尺寸 == 帧尺寸。

维持现状 UNSUPPORTED_EDIT_TECHNIQUE：无法判定透明度的静帧、静帧或 mask 尺寸不符、属于转场的片段、隔离转场腿、透明静帧 + 非恒等 mask.transform + 同片段非恒等静态效果、mask 关键帧、crop / transform2d / colorBasic 关键帧、不可逆矩阵。非叠化转场静帧腿维持 HANDLE_UNAVAILABLE。blob 缺失 REF_NOT_FOUND、role 不符 RESOURCE_ROLE_MISMATCH、损坏 mask 的现状错误码不变。

### 3.2 文档层与像素函数

- 不修改 studio_document 产品代码：准入已放行；转场归属可在 SDK 内读取 json['transitions'] 的 leftClipId / rightClipId 判定（track_state.dart:270 表明转场存放于文档 transitions 列表）。
- 新增 studio_document 纯 Dart 像素函数（新文件 s5_still_alpha_mask_transform.dart，Web 安全）：
  - composeStillAlphaTransformedMaskCoverageLayer(...)：按 §1.6 coverage 公式，逐像素调用 clipMaskCoverageAt；
  - composeStillAlphaTransformedMaskBlackComposite(..., opacityQ16)：按 §1.6 黑底公式；
  - 输入检查沿用 G28 _checkMask 规则，mask 尺寸不符抛 UNSUPPORTED_EDIT_TECHNIQUE。
  - 若放在既有文件会改动 G28 / G36 文件，优先新文件，避免触碰既有函数。

### 3.3 SDK 接入点

- packages/studio_sdk/lib/studio_sdk.dart
  - _applyTransformedClipMaskIfAny（:2022）增加 {bool allowTransparentStill = false}。不透明判定失败时：若 allowTransparentStill && img != null && img.hasTransparency && img 尺寸 == 帧尺寸 && 片段不属于任何转场，解码并缓存 mask，检查 mask 尺寸，按 layerCoverage 调用 §3.2 两个函数之一，保留 pts / startPts / timeBase / packetsRead 后返回；否则维持抛 UNSUPPORTED_EDIT_TECHNIQUE。
  - _applyClipMaskIfAny（:1679）增加 {bool allowTransparentStill = false}，在 :1776 调用处透传。
  - _previewTimelineDocument（:2714）增加 {bool allowTransparentStillMaskTransform = true}，在 :2822 调用 _applyClipMaskIfAny 时透传。公开入口 previewTimelineAt、previewTimelineDocumentAt、previewTimelineLayerDocumentAt 与导出合成入口使用默认 true。
  - _sampleIsolatedTransitionLeg（:2374）调用 _previewTimelineDocument 时传 allowTransparentStillMaskTransform: false。
- packages/studio_sdk/lib/s1_native_cpu_frame_source.dart
  - 新增可选回调 previewIsolatedTransitionLegAt，签名同 previewLayerDocumentAt。
  - 9 处上层轨转场分支（:406–:1107，dissolve / wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom）中，对隔离腿文档的采样由 coverageSampler 改为 previewIsolatedTransitionLegAt ?? previewLayerDocumentAt。
  - StudioWorkspace 构造 S1NativeCpuFrameSource 的两处（:1235 预览侧、:5024 导出侧）都提供 previewIsolatedTransitionLegAt，内部调用 _previewTimelineDocument(..., layerCoverage: true, allowTransparentStillMaskTransform: false)。产品预览与导出都经这两处构造，因此隔离腿始终以 false 采样。
  - 回调为空时（包外自行构造 S1NativeCpuFrameSource、只提供 previewLayerDocumentAt 的调用方）退回 previewLayerDocumentAt，此时上层轨转场窗口内的透明静帧腿会按非隔离语义放开。这是已知限制：本刀的一致性口径只覆盖 StudioWorkspace 的产品预览与导出路径；S7 须实测并记录该情形，不得据此宣称所有调用方都维持转场内拒绝。
- 与 G39 的关系：G39 只改 _transitionLegMaskState 与 _TransitionLegMaskState，本刀不改这两个符号；新增参数均有默认值，G39 新增的 g36Transform 隔离腿调用链不需要改动即保持 false。两者文本合并预期无冲突，合入顺序任意；后合入一方须重跑 G39 S7 与 G40 S7。

### 3.4 退化与一致性保证

- 视频 / 不透明静帧：不进入新分支，G36 / G38 逐字节不变；
- 透明静帧 + 恒等 transform mask：走 G28，逐字节不变；
- 透明静帧 + 非恒等 transform，开关为 false（隔离腿）：与现状相同拒绝；
- 属于转场的片段：与现状相同拒绝，转场工程的窗外帧不会出现新的预览 / 导出分歧；
- 整数平移、不 invert、mask 为 0/255：结果等于同一透明静帧配平移后 mask（越界补 0）的 G28 输出，逐字节相同；
- 节目音频不受影响。

### 3.5 仍未解决的缺口（后续）

- 转场窗口内透明静帧腿 + 非恒等 mask.transform（含该转场工程的窗外帧）；
- 透明静帧 + 非恒等 mask.transform + 同片段非恒等静态 crop / colorBasic / transform2d；
- 转场窗口内非恒等 mask.transform + 同片段非恒等静态效果；
- crop / transform2d / colorBasic 关键帧 + 静态 mask（opacity 关键帧 + mask 已一致，不是缺口）；
- mask 关键帧（含 transform 关键帧）；
- mask 尺寸 ≠ 源帧尺寸；无法判定透明度的静帧；
- 非叠化转场静帧腿（HANDLE_UNAVAILABLE）；
- 单轨实时播放（不经过共享采样路径）。

### 3.6 错误码

不新增错误码。

### 3.7 全局红线与静态门禁

- 纯 Dart；新增 studio_document 文件静态扫描 dart:io / dart:ffi / package:flutter 的 import/export 0 命中（WEB_SAFE_IMPORT_0_HITS）。
- docs/implementation/ 下本刀相关检索 0 命中（DOCS_IMPL_0_HITS）；零冻结测试改动。
- dart analyze 0 新增 issue。
- 零 C++ / FFI / UI；不改 schemas/project.schema.json、SQLite user_version = 9、LICENSE.core、docs/implementation/、冻结测试、remainingAcceptance。
- 字幕零烧录：不改字幕路径。
- 仅云端 Linux CPU 本地口径；不宣称预览与导出整体一致，不宣称真机或商店发行验收。

### 3.8 既有测试迁移审计（需四方明确确认）

在 dca54524 上检索 packages/studio_sdk/test/ 与 packages/studio_document/test/ 中同时涉及透明静帧（halfAlpha / transparent）与非恒等 mask transform 的用例，并逐条核对是否带同片段非恒等效果、是否位于转场。

**需要迁移（2 处）**：

| # | 文件 | 测试 | 行号 | 现状 | G40 迁移方式 |
| --- | --- | --- | --- | --- | --- |
| 1 | packages/studio_sdk/test/preview_export_consistency/g36_clip_mask_transform_preview_export_20261219_test.dart | S5 'opaque still + non-identity transform: preview == export; transparent still + non-identity transform refused both sides' | 夹具 :776–779（RGBA 透明静帧 + halfMask + [1, 0, 0, 1, 4, 0]）；断言 :781–783 | 两侧 UNSUPPORTED_EDIT_TECHNIQUE | 改为两侧成功且预览 == 导出逐字节；补像素断言：静帧透明半区与 mask 0 区域为黑，可见区保留静帧颜色；测试名同步改写 |
| 2 | packages/studio_sdk/test/preview_export_consistency/g38_mask_transform_effects_preview_export_20261219_test.dart | S7 边界 | stillCase :911–920；:923 's7-trans'（crop: false，透明静帧 + mt，无效果） | 两侧 UNSUPPORTED_EDIT_TECHNIQUE | 仅 :923 改为两侧成功且一致；:922 's7-trans-crop'（带 crop）保持拒绝 |

**不受影响（继续断言拒绝或与本刀无关）**：

| 文件 | 位置 | 原因 |
| --- | --- | --- |
| g38 SDK S7 | :922 's7-trans-crop' | 叠加非恒等 crop，不做 |
| packages/studio_sdk/test/preview_export_consistency/g35_still_alpha_mask_effects_preview_export_20261219_test.dart S7 | :895–902，透明静帧 + mask + crop + maskTransform [1, 0, 0, 1, 4, 0]，断言两侧非 NO_ERROR 且同码 | 叠加非恒等 crop，不做 |
| g37 SDK S7 | :917 起透明静帧用例 | 转场窗口内、transform 恒等，与本刀无关 |
| 文档层 g26 / g28 / g35 / g36 / g38 测试 | — | 文档层准入不区分透明度，且本刀不改文档层准入 |
| **G39 编码 1d876370（在审，未在 dca54524）** packages/studio_sdk/test/preview_export_consistency/g39_transition_mask_transform_preview_export_20261219_test.dart S7 第 1 项 | :861–873，dissolve 左腿透明静帧 + mt，帧 15（:872）与帧 2（:873）两侧拒绝 | 帧 15 为隔离腿，开关 false，保持拒绝；帧 2 为属于转场的片段，按 §3.1 第 2 条保持拒绝。**无需迁移**，但须在 G39 合入后回归确认 |

**冻结判定**：dca54524 上 docs/implementation/ 下检索 g36_clip_mask_transform_preview_export_20261219_test、g38_mask_transform_effects_preview_export_20261219_test、g35_still_alpha_mask_effects_preview_export_20261219_test、g39_transition_mask_transform、'mask.transform'、'mask transform'、'maskTransform'、'clipMask'、'clip mask'、'clip_mask'、'transparent still' 均 0 命中（DOCS_IMPL_0_HITS）。上述需迁移测试均为本线自有非冻结测试。

**审计结论**：需迁移 **2 处**。若编码回归发现其他锁定用例，先停下并在 R2 列出后再送审。

### 3.9 文件冲突核对

- 本刀预计修改 studio_sdk.dart（新增带默认值的参数与透明静帧分支）与 s1_native_cpu_frame_source.dart（隔离腿回调），新增一个 studio_document 像素文件与两份测试，迁移 2 处测试。
- G39 修改 studio_sdk.dart 的 _transitionLegMaskState（约 :1840–1865）与文件末尾枚举，和本刀修改点不重叠；G39 不改 s1_native_cpu_frame_source.dart。
- 其他并行线（XD10、美术 UI）不涉及这些采样路径。合并时以届时最新主线按符号重新定位行号。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. 新增 packages/studio_document/lib/s5_still_alpha_mask_transform.dart（§3.2），并在 studio_document 导出入口导出。
2. 修改 packages/studio_sdk/lib/studio_sdk.dart（§3.3）。
3. 修改 packages/studio_sdk/lib/s1_native_cpu_frame_source.dart（§3.3 隔离腿回调）。
4. 新增文档层测试 packages/studio_document/test/preview_export_consistency/g40_transparent_still_mask_transform_20261219_test.dart（D1–D5）。
5. 新增 SDK 端到端测试 packages/studio_sdk/test/preview_export_consistency/g40_transparent_still_mask_transform_preview_export_20261219_test.dart（S1–S8）。
6. 迁移（§3.8）2 处。
7. 本文档追加 R2 编码与验证记录。

**零改动**：clipMaskSpec、clipMaskTransformSpec、clipMaskWithSameClipEffectsSpec、clipMaskTransformWithSameClipEffectsSpec、G28 / G36 既有像素函数、projectJsonWithIsolatedTransitionLeg、_transitionLegMaskState、解码器、packages/studio_editor_ui/、packages/studio_peer_ui/、packages/studio_peer_io/、apps/、native/、音频域、字幕导出域、schemas/project.schema.json 与 SQLite user_version = 9、LICENSE.core、remainingAcceptance、docs/implementation/、冻结测试。

---

## 5. TDD 测试矩阵

### 5.1 文档层 D1–D5

| 编号 | 断言 |
| --- | --- |
| D1 | 透明静帧工程 + 非恒等可逆静态 mask.transform、效果恒等 / 缺省：clipMaskTransformSpec 返回 spec；isSkippableClipMask 为 true；clipMaskSpec 仍抛 UNSUPPORTED_EDIT_TECHNIQUE |
| D2 | coverage 公式：C' = round(A · m)；C' == 0 清零 RGB；整数平移等于 G28 配平移后 mask，逐字节相同 |
| D3 | 黑底公式：a_eff = (A/255) · m · opacity；opacity 只施加一次；alpha 输出 255 |
| D4 | 退化：transform 恒等时两函数逐字节等于 G28 对应函数；A 恒为 255 时 coverage 函数逐字节等于 applyTransformedClipMaskToCoverageLayer；invert 正确 |
| D5 | 输入检查：mask 尺寸不符、缓冲长度不符抛现状错误码 |

### 5.2 SDK 端到端 S1–S8（预览 = S1ProgramCompositor 时间线合成帧，导出 = 真实 exportVideo preEncoderRgbaDiagnostic，--concurrency=1）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨黑底，RGBA 透明静帧 + halfMask + [1, 0, 0, 1, 4, 0]：两侧成功，预览 == 导出逐字节；等于同一静帧配平移后 mask 的 G28 输出 |
| S2 | 缩放 [2, 0, 0, 2, 0, 0] 与缩小 [0.5, 0, 0, 0.5, 0, 0]；invert = true：两侧成功且一致；映射范围外按 0（invert 时按 1） |
| S3 | 旋转 30° + 平移、错切，渐变 mask：两侧成功且一致；斜边出现双线性过渡 |
| S4 | G29 调色板 + tRNS、16 位 RGBA / 灰度+alpha，G31 颜色类型 0 / 2 + tRNS，灰度+alpha 透明静帧 + mt：两侧成功且一致 |
| S5 | 多轨：PiP 上层轨透明静帧 + mt：两侧成功且一致；opacity 0.5 只施加一次；静帧透明区与 mask 0 区露出下层 |
| S6 | 非黑背景（G15）单轨透明静帧 + mt：两侧成功且一致；背景在透明区可见 |
| S7 | 边界 fail-closed 与回归：转场工程中属于转场的透明静帧腿 + mt，窗内帧与窗外帧维持现状（两侧拒绝；对侧腿窗外帧预览成功、导出失败的现状不变）；多轨上层轨 dissolve 同样维持；非叠化静帧腿维持 HANDLE_UNAVAILABLE；透明静帧 + mt + crop 维持拒绝；无法判定透明度静帧、mask 尺寸不符、不可逆矩阵、mask 关键帧、效果关键帧维持拒绝；损坏 mask 两侧同码；G26 / G27 / G28 / G33 / G35 / G36 / G38 回归逐字节等于基线；§3.8 两处迁移后通过；G39 合入后 G39 S1–S8 全绿 |
| S8 | 节目音频 PCM：同一工程带 / 不带透明静帧非恒等 mask.transform 时 captureExportProgramPcm 逐字节不变 |

回归：packages/studio_document/test/preview_export_consistency/ 全量，以及 studio_sdk 的 G27 / G28 / G33 / G35 / G36 / G38 相关文件（G39 合入后加 G39）（--concurrency=1 --timeout 2x）；dart analyze 对修改与新增文件 0 新增 issue。

---

## 6. 自审清单

- [x] 已在 dca54524 / 03abe00b 实码确认拒绝点（_applyTransformedClipMaskIfAny 的不透明判定）。
- [x] 已确认文档层准入已放行 G36 mask，透明与否只在 SDK 判定。
- [x] 已确认隔离腿 secondary == null，须用显式开关区分；已确认上层轨隔离腿经 s1_native_cpu_frame_source.dart 的共享图层回调采样。
- [x] 已在 G39 编码上实测转场工程窗外帧 28 的「预览成功、导出失败」，并据此加入「片段不属于任何转场」条件。
- [x] §3.8 审计完成：需迁移 2 处；G39 S7 第 1 项无需迁移；docs/implementation/ 0 命中。
- [x] 本提交只有本文件，未推送。
- [ ] 回调为空的包外调用方情形，待编码阶段实测并在 R2 记录。

## 7. 修改记录

- R1（2026-12-19 Asia/Shanghai）：初稿。基于 dca54524，范围锁定为「透明静帧 + 非恒等可逆静态 mask.transform，非转场窗口，同片段效果恒等 / 缺省，单轨与多轨上层轨」。推荐方案 A：_applyTransformedClipMaskIfAny 增加 allowTransparentStill = false，默认关闭以保护隔离转场腿；并增加「片段不属于任何转场」条件，避免转场工程窗外帧出现新的预览 / 导出分歧。§3.8 列出 2 处迁移。


---

## 8. R2 编码与云端 Linux CPU 验证记录（2026-12-19 Asia/Shanghai）

> **状态**：TDD 编码完成，待 @字幕导出 @音频 @跨端 @美术设计 四方 4/4 独立复测。
> **编码基线**：**4dad67eb**（feat/studio-foundation-20261125，已合入 PEC G39 1d876370）。工作区 /workspace/studio-pec-g40-code-20261219，分支 jiujiu/pec-g40-transparent-still-mask-transform-code-20261219，remote.origin.pushurl = DISABLED，未推送。

### 8.1 RED（产品代码修改前）

- 文档层 g40 D1–D5：编译失败（composeStillAlphaTransformedMaskCoverageLayer / composeStillAlphaTransformedMaskBlackComposite 未定义），即新 API 缺失导致的 RED。
- SDK g40 S1–S8：**+1 −7**。S1–S6 均在 StudioWorkspace._applyTransformedClipMaskIfAny 抛 UNSUPPORTED_EDIT_TECHNIQUE（§1.3 拒绝点）；S8 同样因带 mask 的导出在该处被拒而失败（夹具已改为 G36 S8 布局：底层带音频视频 + 上层 PiP 透明静帧）。S7 通过：锁定基线现状——单轨 dissolve 左腿透明静帧 + mt 的 f15 / f2 两侧拒绝，f28 预览 NO_ERROR / 导出 UNSUPPORTED_EDIT_TECHNIQUE；多轨上层轨 dissolve（经 w.previewTimelineAt 检查产品预览路径）f2 / f15 两侧 UNSUPPORTED_EDIT_TECHNIQUE，f28 previewTimelineAt NO_ERROR / 导出 UNSUPPORTED_EDIT_TECHNIQUE；上层轨 wipe f2 / f15 / f28 两侧 HANDLE_UNAVAILABLE；crop、mask 尺寸不符、不可逆矩阵、mask 关键帧、效果关键帧、损坏 mask 两侧拒绝 / 同码。
- 第一轮 RED 中 S7 上层轨 dissolve f28 曾误写为「预览拒绝」、S8 曾因单轨静帧无音频报 EMBEDDED_AUDIO_REQUIRED，均在产品代码修改前修正后重跑。

### 8.2 GREEN 实现（方案 A）

- 新增 packages/studio_document/lib/s5_still_alpha_mask_transform.dart（纯 Dart、Web 安全）：composeStillAlphaTransformedMaskCoverageLayer、composeStillAlphaTransformedMaskBlackComposite；恒等 transform 委托 G28 对应函数；studio_document.dart 新增 1 行 export。既有 G28 / G36 文件零改动。
- studio_sdk.dart：_applyTransformedClipMaskIfAny 增加 {bool allowTransparentStill = false}；不透明判定失败时，仅当 allowTransparentStill && img != null && img.hasTransparency && 静帧尺寸 == 帧尺寸 && 片段不是工程中任何转场的 leftClipId / rightClipId（_clipIsTransitionLeg）时，走新增 _applyStillAlphaTransformedMask；否则维持 UNSUPPORTED_EDIT_TECHNIQUE。_applyClipMaskIfAny 增加并透传 allowTransparentStill；_previewTimelineDocument 增加 {bool allowTransparentStillMaskTransform = true}；_sampleIsolatedTransitionLeg 传 false。
- s1_native_cpu_frame_source.dart：新增可选 previewIsolatedTransitionLegAt（签名同 previewLayerDocumentAt），9 处上层轨转场分支的隔离腿采样改为 previewIsolatedTransitionLegAt ?? previewLayerDocumentAt。
- StudioWorkspace 两处构造 S1NativeCpuFrameSource（预览侧、导出侧）均提供 previewIsolatedTransitionLegAt，内部以 allowTransparentStillMaskTransform: false 调用 _previewTimelineDocument。未新增 StudioWorkspace 公开方法。
- §3.8 迁移 2 处：g36 SDK S5 透明静帧用例改为两侧成功且预览 == 导出并补像素断言；g38 SDK S7 s7-trans 改为两侧成功且一致。g38 s7-trans-crop、g35 S7、g39 S7 第 1 项保持拒绝。

### 8.3 GREEN 验证（云端 Linux CPU 本机口径）

- 文档层 g40 D1–D5：**5/5**；packages/studio_document/test/preview_export_consistency/ 全量：**504/504 All tests passed!**
- studio_sdk（--concurrency=1 --timeout 2x）：G40 **8/8**（S8 节目音频 PCM noMask=768000 == withMask=768000 逐字节不变）、G39 **8/8**、G38 **8/8**、G36 **8/8**、G35 **8/8**、G28 **9/9**、G27 **9/9**、G33 **9/9**，全部 All tests passed!
- dart analyze：新 lib 文件、studio_document.dart、s1_native_cpu_frame_source.dart、两份 G40 测试与两份迁移测试 **No issues found!**；studio_sdk.dart 仅 6 条基线既有 warning/info，0 新增。
- DOCS_IMPL_0_HITS：docs/implementation/ 检索相关测试名与 mask / transparent still 关键词 0 命中。
- Web 安全门禁：s5_still_alpha_mask_transform.dart 的 import/export 中 dart:io / dart:ffi / dart:html / package:flutter/ 为 0 命中（仅注释提及）。
- 边界：零触碰 UI（studio_editor_ui）、studio_peer_ui、字幕、音频、C++/FFI、schemas/project.schema.json、SQLite user_version=9、LICENSE.core、docs/implementation/、冻结测试、remainingAcceptance。

### 8.4 已知限制（如实记录）

- 包外自行构造 S1NativeCpuFrameSource、只提供 previewLayerDocumentAt 而不提供 previewIsolatedTransitionLegAt 的调用方，上层轨转场隔离腿会退回 previewLayerDocumentAt。GREEN 后实测：G40 S7 多轨上层轨 dissolve f15，测试自建 compositor 预览为 **NO_ERROR**，而产品路径 w.previewTimelineAt 为 **UNSUPPORTED_EDIT_TECHNIQUE**、导出为 **UNSUPPORTED_EDIT_TECHNIQUE**。原因是隔离腿文档已去掉转场，「片段不属于任何转场」条件无法识别隔离腿。该情形属于 §3.3 已披露的已知限制；本刀一致性口径只覆盖 StudioWorkspace 产品预览与导出路径，不据此宣称所有调用方都维持转场内拒绝。
- 预览与导出整体仍然不一致；仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。
