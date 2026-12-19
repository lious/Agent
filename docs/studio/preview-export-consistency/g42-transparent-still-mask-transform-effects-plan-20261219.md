# PEC G42 纯文档规划 R1：透明静帧 + 非恒等可逆静态 mask.transform + 同片段非恒等静态效果（crop / transform2d / colorBasic / 静态 opacity），非转场窗口（2026-12-19 Asia/Shanghai）

> **状态**：R1 规划，待 Studio开发 四方 4/4 审阅。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**f0840401**（feat/studio-foundation-20261125，已合入 PEC G40 编码 2d7338b1）。规划工作区 /workspace/studio-pec-g42-plan-20261219，分支 jiujiu/pec-g42-plan-20261219，remote.origin.pushurl = DISABLED。下文行号均以 **f0840401** 实码为准，编码时按符号名重新定位。
> **在审前置**：PEC G41 编码 **a2fcc5b3**（基线 f0840401，在审）只改 studio_sdk.dart 的转场分支 :1716–1731、_transitionLegMaskState :1881 之后与末尾枚举，并迁移 g37 / g39 SDK S7 的转场用例；不改本刀接入点（G38 非转场分支与 _applyTransformedClipMaskWithEffectsIfAny）。本刀与 G41 正交，合入顺序任意，后合入一方须重跑 G41 / G42 S7。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理上述子集。仅云端 Linux CPU 本机验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 1. 范围与现状核验

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 与本刀关系 |
| --- | --- | --- |
| G28 | 透明静帧 + 恒等 transform mask | 退化对照 |
| G33 | 透明静帧 + 非恒等 crop / colorBasic / transform2d，无 mask | 退化对照（全 255 mask） |
| G35 | 透明静帧 + 恒等 transform mask + 非恒等静态效果 | 退化对照（恒等 mask.transform） |
| G36 / G38 | 非恒等 mask.transform（G38 叠加非恒等静态效果），视频 / 不透明静帧，非转场 | 不改，回归 |
| G40 | 透明静帧 + 非恒等 mask.transform，同片段效果恒等 / 缺省，非转场 | 退化对照（效果恒等） |
| G39 / G41（G41 在审） | 转场窗口内非恒等 mask.transform（G41 叠加效果），视频 / 不透明静帧 | 正交，不改 |

### 1.2 精确缺口（G38 与 G40 的交集）

| 组合 | f0840401 | G42 |
| --- | --- | --- |
| 视频 / 不透明静帧 + 非恒等 mask.transform + 非恒等静态效果，非转场 | 成功（G38） | 不改（回归，逐字节） |
| 透明静帧 + 非恒等 mask.transform，效果恒等 / 缺省，非转场 | 成功（G40） | 不改（回归，逐字节） |
| 透明静帧 + 恒等 transform mask + 非恒等静态效果，非转场 | 成功（G35） | 不改（回归，逐字节） |
| **透明静帧（G27 / G29 / G31 解码子集）+ 非恒等可逆静态 mask.transform + 同片段至少一个非恒等静态 crop / transform2d / colorBasic，非转场，单轨** | **两侧 UNSUPPORTED_EDIT_TECHNIQUE** | **本刀** |
| **同上，多轨 PiP 上层轨透明静帧（coverage 口径）** | **两侧拒绝** | **本刀** |
| 同上 + 静态 opacity ≠ 1 | 两侧拒绝 | **本刀**（opacity 只施加一次） |
| 透明静帧 + 非恒等 mask.transform + 非恒等静态效果，且该片段属于工程中任一转场（含窗外帧），或处于隔离转场腿 | 拒绝 | **不做**，维持拒绝（转场内透明静帧） |
| mask / 效果关键帧、不可逆或非有限矩阵、mask 尺寸 ≠ 帧尺寸、无法判定透明度的静帧 | 拒绝 | 不做，维持拒绝与原错误码 |

「静态 opacity」说明：opacity 不是 clipMaskSameClipEffectsActive 判定的同片段效果（s5_clip_mask_effects.dart:125–142 只看 crop / transform2d / colorBasic）。效果全部恒等或缺省而仅 opacity ≠ 1 时走 G40，已支持；本刀覆盖的是 opacity ≠ 1 与至少一个非恒等 crop / transform2d / colorBasic 同时存在的情形。

### 1.3 拒绝点（f0840401 实码）

| 位置 | 现状 |
| --- | --- |
| studio_document s5_clip_mask.dart:167–178 isSkippableClipMask | G38 回退：clipMaskTransformWithSameClipEffectsSpec 非 null 且 clipMaskSameClipEffectsActive 为 true 时准入。文档层不区分透明度，**准入已放行**。 |
| studio_sdk.dart:1442–1449 _applyStillAlphaIfAny | stillImageAlphaEffectsEligible 内部 clipMaskSpec 抛错后，G38 分支 _clipMaskTransformEffectsAdmitted（:1929–1939）为 true 时放行，g33Eligible 保持 false。 |
| studio_sdk.dart:1473–1478 | stillImageAlphaEligible 抛错后，非转场且 G36 或 G38 准入时放行。 |
| studio_sdk.dart:1615–1621 _applyStillAlphaMaskIfAny | 同样条件下返回原帧（native 已丢静帧 alpha），不置 _g28HandledFrame。带非恒等效果时 transform2d / rasterEffects 非空，s5_still_image_alpha.dart:128 直接返回 false，同样返回原帧。 |
| studio_sdk.dart:1759–1784 _applyClipMaskIfAny 非转场分支 | clipMaskTransformSpec 抛错后取 G38 查询，:1772–1782 转入 _applyTransformedClipMaskWithEffectsIfAny。 |
| **studio_sdk.dart:1966–1979 _applyTransformedClipMaskWithEffectsIfAny** | 图片资产：decodeStillAlphaPng 非 null 时 opaque = !img.hasTransparency，否则 _isOpaqueNoTrnsPng；**:1976–1978 不透明判定失败即抛 UNSUPPORTED_EDIT_TECHNIQUE**。这是本缺口两侧共同的拒绝点（:1968–1970 原 blob 哈希缺失同样拒绝）。 |
| studio_sdk.dart:1948–1955 函数签名 | 没有 allowTransparentStill 参数；:1774–1781 调用处也未透传 _applyClipMaskIfAny 已有的 allowTransparentStill（:1696）。 |
| 隔离腿与转场 | 隔离腿由 projectJsonWithIsolatedTransitionLeg 生成，去掉转场，secondary == null，与普通非转场帧走同一条 G38 路径；只看 secondary 无法区分。G40 已有开关 allowTransparentStillMaskTransform（:2834，隔离腿 :1259 / :2499 / :5154 传 false）与 _clipIsTransitionLeg（:2042–2052）。 |

### 1.4 像素合成顺序（与 G35 / G38 / G40 对齐）

1. 源坐标：静帧自身 alpha A 与变换后 mask 覆盖率 m 相乘。m(px, py) = clipMaskCoverageAt(maskGray, …, transform, invert, px, py)（s5_clip_mask_transform.dart:172，G36 逆映射双线性，mask 外为 0），与 G38 :277–284 / G40 :74 同一函数。
2. crop 覆盖率与 transform2d 逆变换后的双线性重采样：源样本权重 w = cropCov · 双线性权重 · (A/255) · m，按 G33 / G35 预乘 BT.709（Float64 查找表，s5_still_alpha_effects.dart:219–232）。
3. colorBasic 最后作用于 straight RGB（曝光、对比度、饱和度）。
4. 输出：coverage 口径返回直通 RGB + C = clamp(round(alphaAcc·255))，C == 0 清 RGB，opacity 在叠轨时施加一次；黑底口径调用 composeStillAlphaBlackComposite(coverage, opacityQ16)（s5_still_image_alpha.dart:85，G35 :2350–2357 同法），opacity 施加一次。透明静帧参照是 G33 / G35 / G40，**不做** G34 / G38 的 RGBA → YUV420P → RGBA 往返。
5. 退化：mask.transform 恒等 → 与 G35 resampleStillAlphaMaskWithEffects 逐字节相同；crop / transform2d / colorBasic 全部恒等 → 与 G40 覆盖率 / 黑底输出逐字节相同；全 255 且不 invert 的 mask → 与 G33 逐字节相同；整数平移 + 0/255 mask + 不 invert → 等于同一透明静帧配平移后 mask 的 G35 输出。

### 1.5 坐标语义与转场排除依据

- mask.transform 是 G36 约定的 Canvas/SVG [a, b, c, d, e, f] 像素仿射矩阵，把 mask 像素坐标映射到源帧像素坐标；crop 与 mask 都在源坐标求值，transform2d 把源映射到输出，colorBasic 最后。G42 不改变这一顺序，只把 G35 中逐像素的 m = g/255 换成逆映射双线性的 clipMaskCoverageAt。
- 转场排除：G40 规划 §1.5 已实测，属于转场的片段在窗外帧存在「预览成功、导出拒绝」的现状（g40 SDK S7 :993–995 记录 f28 预览 NO_ERROR / 导出 UNSUPPORTED_EDIT_TECHNIQUE）。若本刀只按 secondary == null 放开，窗外帧会让预览与导出出现新的分歧。因此沿用 G40 的双重守卫：隔离腿开关为 false，且片段不得属于工程中任一转场。
- 多轨上层轨转场的隔离腿经 S1NativeCpuFrameSource 的 previewIsolatedTransitionLegAt 采样（:1252–1260 与 :5140–5156 均传 allowTransparentStillMaskTransform: false）；单轨隔离腿经 _sampleIsolatedTransitionLeg（:2492–2500）同样传 false。G42 只把该开关从 _applyClipMaskIfAny 多透传给 _applyTransformedClipMaskWithEffectsIfAny，不改这些回调。
- G40 规划 §8.4 记录的已知限制同样适用于本刀：包外自行构造 S1NativeCpuFrameSource 且不提供 previewIsolatedTransitionLegAt 的调用方，上层轨转场隔离腿会退回 previewLayerDocumentAt。本刀一致性口径只覆盖 StudioWorkspace 产品预览与导出路径，S7 须实测并如实记录该情形。

---

## 2. 设计方案对比与选型

| 方案 | 内容 | 评价 |
| --- | --- | --- |
| **A（选用）** | studio_document 新增纯 Dart Web 安全像素文件 s5_still_alpha_mask_transform_effects.dart；studio_sdk.dart 在 _applyTransformedClipMaskWithEffectsIfAny 内增加透明静帧分支，复用 G40 的 allowTransparentStill 透传链与「片段不属于任何转场」守卫 | 不改 G28 / G33 / G35 / G36 / G38 / G40 既有文件；开关链已由 G40 建好，只需把 allowTransparentStill 多透传一层；零新增公开 StudioWorkspace API |
| B | 给 G33 resampleStillAlphaWithEffects 增加可选 maskTransform 与变换后 mask 采样 | 改动 G33 / G35 共用文件，回归面更大 |
| C | 用 G38 resampleMaskedSourceWithEffects 处理 native 源帧 | native 已丢静帧 alpha，且 G38 黑底口径含 YUV 往返，与透明静帧参照不一致 |

**方案 A**：文档层准入不改（已放行）；像素唯一真源在新文件；SDK 只做最小接线。

---

## 3. 代码变更清单与 §3.8 非冻结测试迁移明细

### 3.1 准入子集（G42 v1）

同时满足：
1. 非转场窗口（secondary == null），且不是隔离转场腿（allowTransparentStill == true，由 G40 开关保证）；
2. 该片段不是工程中任何转场的 leftClipId / rightClipId（_clipIsTransitionLeg，:2042）；
3. clipMaskTransformWithSameClipEffectsSpec 非 null 且 clipMaskSameClipEffectsActive 为 true（非恒等可逆静态 mask.transform + 至少一个非恒等静态 crop / transform2d / colorBasic，无关键帧）；
4. 资产 kind 为 image，decodeStillAlphaPng 非 null 且 hasTransparency == true；
5. 静帧尺寸 == 帧尺寸，mask 尺寸 == 帧尺寸。

### 3.2 文档层

- 新增 packages/studio_document/lib/s5_still_alpha_mask_transform_effects.dart（只 import dart:typed_data、studio_contracts、s5_still_alpha_effects.dart、s5_clip_mask_transform.dart、s5_still_alpha_mask_transform.dart）：
  - Uint8List resampleStillAlphaTransformedMaskWithEffects({rgba, width, height, maskGray, maskWidth, maskHeight, required List<num> maskTransform, invert, transform2d, rasterEffects})：按 §1.4 输出 coverage；maskTransform 恒等时委托 resampleStillAlphaMaskWithEffects（G35）；输入检查沿用 G35：尺寸、缓冲长度、mask 尺寸不符、maskTransform 长度非 6 / 非有限 / |det| ≤ 1e-12 抛 UNSUPPORTED_EDIT_TECHNIQUE。
  - 若实现上需要复制 G33 循环，编码时须以 D 层退化断言保证与 G35 / G33 逐字节一致；不得修改 s5_still_alpha_effects.dart。
- packages/studio_document/lib/studio_document.dart 在 :115 之后新增一行导出。
- 不改 s5_clip_mask*.dart、s5_still_*.dart 既有文件。

### 3.3 SDK 接入点 packages/studio_sdk/lib/studio_sdk.dart

- _applyTransformedClipMaskWithEffectsIfAny（:1948）增加 {bool allowTransparentStill = false}。
- :1966–1979 图片判定改为：不透明 → 原 G38 逻辑逐字不变；否则若 allowTransparentStill && img != null && img.hasTransparency && img 尺寸 == 帧尺寸 && !_clipIsTransitionLeg(json, point.clipId) → 进入新私有方法 _applyStillAlphaTransformedMaskWithEffectsIfAny；其余维持抛 UNSUPPORTED_EDIT_TECHNIQUE。
- _applyStillAlphaTransformedMaskWithEffectsIfAny：解码并缓存 mask（_clipMaskCache），mask 尺寸 ≠ 帧尺寸 → UNSUPPORTED_EDIT_TECHNIQUE；调用 §3.2 函数；黑底口径再 composeStillAlphaBlackComposite(opacityQ16: point.opacityQ16)；不调用 previewAssetSource；保留 pts / startPts / timeBase / packetsRead。
- _applyClipMaskIfAny 在 :1774–1781 调用处透传 allowTransparentStill: allowTransparentStill。
- 不改 _previewTimelineDocument、隔离腿回调、s1_native_cpu_frame_source.dart、转场分支与 _transitionLegMaskState；零新增公开 API。

### 3.4 退化与一致性保证

- 视频 / 不透明静帧：不进新分支，G38 逐字节不变；
- 透明静帧 + 效果恒等：走 G40，逐字节不变；
- 隔离腿（开关 false）与属于转场的片段：与现状相同拒绝，转场工程窗外帧不出现新的预览 / 导出分歧；
- 节目音频不受影响（S8 验证）。

### 3.5 仍未解决的缺口（本刀不做）

- 转场窗口内透明静帧 + 非恒等 mask.transform（含叠加效果、含该转场工程窗外帧）；
- 转场窗口内透明静帧 + mask（恒等 transform）；
- mask / crop / transform2d / colorBasic 关键帧 + mask；
- mask 尺寸 ≠ 帧尺寸；无法判定透明度或子集外静帧；
- 非叠化转场静帧腿（HANDLE_UNAVAILABLE）；单轨实时播放。

### 3.6 错误码与静态门禁

- 不新增错误码；继续拒绝的组合维持 UNSUPPORTED_EDIT_TECHNIQUE，blob 缺失 REF_NOT_FOUND，role 不符 RESOURCE_ROLE_MISMATCH。
- 新文件 import/export 中 dart:io / dart:ffi / dart:html / package:flutter/ 0 命中（WEB_SAFE_IMPORT_0_HITS）。
- docs/implementation/ 下检索 g35_still_alpha、g38_mask_transform、g40_transparent、mask.transform、mask transform、maskTransform、clipMask、clip mask、clip_mask、transparent still 共 **0 个文件命中（DOCS_IMPL_0_HITS）**。
- 零触碰 packages/studio_editor_ui/、studio_peer_ui、studio_peer_io、字幕、音频域、C++/FFI、schemas/project.schema.json 与 SQLite user_version = 9、LICENSE.core、docs/implementation/、冻结测试。

### 3.8 既有非冻结测试迁移审计（需四方明确确认）

在 f0840401 检索 packages/studio_sdk/test/ 与 packages/studio_document/test/ 中同时涉及透明静帧与非恒等 mask transform、并叠加同片段非恒等效果的断言。

**需要迁移（3 处，均为 SDK 端到端层）**：

| # | 文件 | 测试 | 行号 | 现状 | G42 迁移方式 |
| --- | --- | --- | --- | --- | --- |
| 1 | packages/studio_sdk/test/preview_export_consistency/g38_mask_transform_effects_preview_export_20261219_test.dart | S7 'fail-closed boundaries and regressions'（:901） | 注释 :910；夹具 stillCase :911–920（透明静帧 halfAlpha + halfMask + [1, 0, 0, 1, 4, 0] + crop）；断言 **:922** refused('s7-trans-crop', …) | 两侧 UNSUPPORTED_EDIT_TECHNIQUE | 改为两侧成功且预览 == 导出逐字节；补像素断言：crop 裁掉区、静帧透明区与变换后 mask 0 区为黑，可见区保留静帧颜色；:927 s7-trans（G40 已迁移）不变 |
| 2 | packages/studio_sdk/test/preview_export_consistency/g40_transparent_still_mask_transform_preview_export_20261219_test.dart | S7 'fail-closed boundaries and regressions'（:971） | 注释 :1028；断言 **:1029–1031** refused('s7-trans-crop', …)（transPng + halfPng + 默认 [1, 0, 0, 1, 4, 0] + cropLeft 0.25） | 两侧 UNSUPPORTED_EDIT_TECHNIQUE | 同上改为两侧成功且一致 + 像素断言；S7 第 1、2 项（转场）、第 4–8 项（尺寸、奇异、关键帧、损坏）不变 |
| 3 | packages/studio_sdk/test/preview_export_consistency/g35_still_alpha_mask_effects_preview_export_20261219_test.dart | S7 'boundaries fail closed; …'（:851） | 注释 :895；夹具 :896–899（halfAlphaPng + leftHalfMaskPng + maskTransform [1, 0, 0, 1, 4, 0] + cropLeft）；断言 **:900–902** expect(mt.$1, isNot('NO_ERROR'))、expect(mt.$2, mt.$1) | 两侧非 NO_ERROR 且同码 | 改为两侧 NO_ERROR 且预览 == 导出逐字节 + 像素断言 |

**不受影响（继续断言拒绝或与本刀无关）**：

| 文件 | 位置 | 原因 |
| --- | --- | --- |
| g40 SDK S7 第 1 项 | :980–996，dissolve 左腿透明静帧 + mt，f15 / f2 拒绝，f28 预览 NO_ERROR / 导出拒绝 | 转场工程，无同片段效果，G42 不放开转场内透明静帧 |
| g40 SDK S7 第 2 项 | :998–1026，多轨上层轨转场透明静帧 + mt | 同上 |
| g39 SDK S7 第 1 项 | :861–874，dissolve 透明静帧腿 + mt | 转场窗口 |
| g37 SDK S7 | :921–943，转场内透明静帧 + mask + 效果（transform 恒等） | 转场窗口 |
| g40 / g38 SDK S7 关键帧、奇异矩阵、尺寸不符 | g40 :1034–1076；g38 :941–986 | 继续拒绝 |
| 文档层 g35 / g36 / g38 / g40 测试 | — | 文档层准入不区分透明度，本刀不改文档层准入 |

**冻结判定**：上述 3 份测试均为本线 G35 / G38 / G40 自有测试，docs/implementation/ 0 命中，非冻结。

**审计结论**：需迁移 **3 处**。若编码回归发现其他锁定用例，先停下并在 R2 列出后再送审。

### 3.9 文件冲突核对

- G41（a2fcc5b3，在审）改 studio_sdk.dart :1716–1731、:1881 之后与枚举，并迁移 g37 :945–957、g39 :876–886；与本刀修改点（:1774–1781、:1948–1979）不重叠，迁移文件也不重叠。
- 其他并行线（XD10 studio_peer_ui、美术 UI）不涉及 studio_document mask / 静帧文件与 studio_sdk 采样路径。

### 3.10 编码阶段文件清单（TDD 先红后绿）

1. 新增 packages/studio_document/lib/s5_still_alpha_mask_transform_effects.dart（§3.2）。
2. 修改 packages/studio_document/lib/studio_document.dart：新增一行导出。
3. 修改 packages/studio_sdk/lib/studio_sdk.dart：§3.3 三处（函数参数、透明静帧分支、调用处透传）与新私有方法。
4. 新增 §4.1 文档层测试与 §4.2 SDK 端到端测试。
5. 迁移 §3.8 三处非冻结测试。
6. 本文档追加 R2 编码与验证记录。

### 3.11 方案 A 自审清单

- 透明静帧分支只在 allowTransparentStill 为 true 时进入，隔离腿沿用 G40 已接好的 false，不新增开关；
- 「片段不属于任何转场」守卫与 G40 :2148 同一函数，保证转场工程窗外帧的现状不变；
- 不透明判定失败但 decodeStillAlphaPng 为 null（无法判定）时不进入新分支，维持拒绝；
- 新分支不调用 previewAssetSource，避免使用 native 已丢 alpha 的帧；
- 黑底口径沿用 G35 的 composeStillAlphaBlackComposite，不做 YUV 往返；
- 视频 / 不透明静帧路径在 :1966 判定为不透明后逐字不变；
- 若编码时发现 §1.4 退化关系无法逐字节成立，先停下并在 R2 说明，不放宽断言。

---

## 4. 先红后绿 TDD 矩阵

RED：先写下列测试并运行，确认因新函数缺失或现状拒绝而失败，再实现。

### 4.1 文档层 D1–D5（packages/studio_document/test/preview_export_consistency/g42_transparent_still_mask_transform_effects_20261219_test.dart）

| 编号 | 断言 |
| --- | --- |
| D1 | 透明静帧工程 + 非恒等 mask.transform + 非恒等 crop：G38 查询返回 spec、clipMaskSameClipEffectsActive 为 true、isSkippableClipMask 为 true；clipMaskSpec / clipMaskTransformSpec 仍拒绝 |
| D2 | 退化：恒等 maskTransform == G35 逐字节；全 255 不 invert mask == G33 逐字节；整数平移 [1,0,0,1,4,0] + crop == 平移后 mask 的 G35 输出 |
| D3 | 缩放 / 旋转 30° / 剪切 mask.transform + transform2d 旋转 / 平移 + colorBasic，与逆映射手算一致；invert 正确；A == 0 或 m == 0 处覆盖率为 0 |
| D4 | 几何与颜色恒等 + 非恒等 maskTransform == G40 composeStillAlphaTransformedMaskCoverageLayer 逐字节；黑底口径 == G40 黑底函数 |
| D5 | mask 尺寸 / 缓冲长度不符、maskTransform 长度非 6 / 非有限 / 奇异 → UNSUPPORTED_EDIT_TECHNIQUE |

### 4.2 SDK 端到端 S1–S8（packages/studio_sdk/test/preview_export_consistency/g42_transparent_still_mask_transform_effects_preview_export_20261219_test.dart；预览 = 时间线合成帧，导出 = 真实 exportVideo preEncoderRgbaDiagnostic，--concurrency=1 --timeout 2x）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨黑底，RGBA 透明静帧 + halfMask + [1,0,0,1,4,0] + crop left 0.25：两侧成功，预览 == 导出，等于同静帧 + 平移后 mask 的 G35 |
| S2 | 单轨 G15 非黑背景 + [2,0,0,2,0,0] / [0.5,0,0,0.5,0,0] + exposure +1；invert=true：两侧成功且一致，透明区显示背景 |
| S3 | transform2d scale 0.5 / 旋转 + 旋转 30° mask.transform + 渐变 mask：两侧成功且一致，斜边双线性过渡 |
| S4 | crop + colorBasic + transform2d 三者非恒等 + 非恒等 mask.transform + 静态 opacity 0.5：opacity 只施加一次；G29 调色板 + tRNS / 16 位、G31 颜色类型 0 / 2 + tRNS 透明静帧同样成功且一致 |
| S5 | 多轨 PiP 上层轨透明静帧 + mt + 效果：两侧成功且一致；静帧透明区与 mask 0 区显示下层 |
| S6 | 不变量：全 255 不 invert mask + mt + 效果 == G33 无 mask 同效果（记录最大通道差）；opacity 0.5 与 invert 组合 |
| S7 | fail-closed：转场工程内透明静帧腿 + mt + 效果（窗内与窗外帧）、隔离腿、mask 关键帧、效果关键帧、奇异矩阵、mask 尺寸不符、无法判定透明度的静帧维持拒绝且两侧同码；损坏 mask 两侧同码非成功；G35 / G38 / G40 / G36 回归逐字节不变；§3.8 三处迁移后成功 |
| S8 | 节目音频 PCM 有 / 无透明静帧 + mt + 效果逐字节不变 |

---

## 5. 变更记录（R1）与诚实边界声明

- **R1（2026-12-19）**：基于 f0840401 实码编写。确认拒绝点为 studio_sdk.dart:1976–1978；确认文档层准入已由 G38 回退放行；确认 §3.8 需迁移 3 处（g38 SDK S7 :922、g40 SDK S7 :1029–1031、g35 SDK S7 :900–902），均非冻结；DOCS_IMPL_0_HITS。未运行探针测试，结论全部来自实码与既有测试断言的直接阅读。
- 编码完成后在本文档追加 R2 实证记录（RED / GREEN 输出、回归结果、迁移前后差异）。
- **诚实边界**：仅云端 Linux CPU 本机单测与静态门禁口径；**预览与导出整体仍然不一致**；不宣称六端真机、付费接口或商店发行验收。

---

## 6. R2 编码与 TDD 实证记录（2026-12-19 Asia/Shanghai）

- **编码工作区与基线**：`/workspace/studio-pec-g42-code-20261219`，分支 `jiujiu/pec-g42-transparent-still-mask-transform-effects-code-20261219`，基线 `d832e1ba`（`feat/studio-foundation-20261125`），`remote.origin.pushurl = DISABLED`，未推送、未合入。
- **实现摘要（方案 A）**：
  - 新增 `packages/studio_document/lib/s5_still_alpha_mask_transform_effects.dart`（纯 Dart Web 安全，`WEB_SAFE_IMPORT_HITS=0`），实现 `resampleStillAlphaTransformedMaskWithEffects`；并在 `packages/studio_document/lib/studio_document.dart` 增补 1 行导出；不修改任何既有 `s5_clip_mask*.dart` / `s5_still_*.dart`。
  - 修改 `packages/studio_sdk/lib/studio_sdk.dart`：`_applyClipMaskIfAny` 透传 `allowTransparentStill`；`_applyTransformedClipMaskWithEffectsIfAny` 增加 `{bool allowTransparentStill = false}`，在透明静帧满足 `allowTransparentStill && img != null && img.hasTransparency && img 尺寸 == 帧尺寸 && !_clipIsTransitionLeg(json, point.clipId)` 时进入新私有方法 `_applyStillAlphaTransformedMaskWithEffectsIfAny`；零新增公开 API。
  - 按已 4/4 批准的 §3.8 迁移 3 处非冻结测试（`g38` S7 `s7-trans-crop`、`g40` S7 `s7-trans-crop`、`g35` S7 `s7-masktf`），转场工程内透明静帧与隔离腿继续维持 `UNSUPPORTED_EDIT_TECHNIQUE`。
- **RED 实证（改动任何产品代码前运行）**：
  - 文档层 `g42_transparent_still_mask_transform_effects_20261219_test.dart`：加载失败（`Error: Method not found: 'resampleStillAlphaTransformedMaskWithEffects'`），exit 1。
  - SDK 层 `g42_transparent_still_mask_transform_effects_preview_export_20261219_test.dart`（`--concurrency=1 --timeout 2x`）：**`+1 -7`**（仅 S7 边界与回归通过；S1–S6 与 S8 全部因既有 `studio_sdk.dart:1976–1978` 抛 `UNSUPPORTED_EDIT_TECHNIQUE` 失败），exit 1。
- **GREEN 实证（云端 Linux CPU 本机）**：
  - `dart analyze`：`s5_still_alpha_mask_transform_effects.dart`、`studio_document.dart`、G42 文档/SDK 新测试及 G38/G40/G35 迁移测试全部 **`No issues found!`**；`studio_sdk.dart` 改动行 0 新增告警/错误（仅 6 条既有无关 warning/info）。
  - 文档层：G42 D1–D5 **`5/5 All tests passed!`**；仓库根目录全量 `packages/studio_document/test/preview_export_consistency/` **`509/509 All tests passed!`**。
    - 注（D2 / S6 与 D4 精度说明）：全 255 不 invert mask 退化至 G33 须采用将所有源像素中心严格映入 mask 内域的变换（如 `[2, 0, 0, 2, -2, -2]`，避免 `[2,0,0,2,0,0]` 在 `x=0,y=0` 采到 mask 外 0 值），此时与 G33 逐字节一致（`G42 S6 maxChannelDiff=0`）。D4 覆盖率层与 G40 逐字节一致；黑底口径在 0/255 mask + 整数平移下与 G40 逐字节一致，渐变 mask 下因 G42/G35 先将覆盖率量化至 8 位 `C = round(A·m)` 再经 BT.709 暗部 4.5× 斜率编码，相对 G40 未量化 `(A/255)·m` 黑底函数最大通道差 ≤ 2（二者从同一覆盖率层进入 `composeStillAlphaBlackComposite` 时逐字节一致）。
  - SDK 层（`--concurrency=1 --timeout 2x`，6 套件合计 **`48/48 All tests passed!`**）：
    - G42（S1–S8）：**`8/8 All tests passed!`**（`G42 S6 maxChannelDiff=0`；`G42 S8 PCM bytes noMask=768000 withMask=768000`）
    - G40（S1–S8，含 §3.8 #2 迁移）：**`8/8 All tests passed!`**（`G40 S8 PCM bytes noMask=768000 withMask=768000`）
    - G38（S1–S8，含 §3.8 #1 迁移）：**`8/8 All tests passed!`**（`G38 S8 PCM bytes noMask=768000 withMask=768000`）
    - G35（S1–S8，含 §3.8 #3 迁移）：**`8/8 All tests passed!`**
    - G39（S1–S8）：**`8/8 All tests passed!`**（`G39 S8 PCM bytes noMask=768000 withMask=768000`）
    - G37（S1–S8）：**`8/8 All tests passed!`**（`G37 S8 PCM bytes noMask=768000 withMask=768000`）
- **边界与诚实口径**：`WEB_SAFE_IMPORT_HITS=0`、`DOCS_IMPL_HITS=0`；零触碰 UI / `studio_peer_ui` / `studio_peer_io` / 字幕 / 音频域 / C++ / FFI / `schemas/` / `LICENSE.core` / `docs/implementation/` / 冻结测试。仅限云端 Linux CPU 本机单测与静态门禁口径；**预览与导出整体仍然不一致**；不宣称六端真机、付费接口或商店发行验收。
