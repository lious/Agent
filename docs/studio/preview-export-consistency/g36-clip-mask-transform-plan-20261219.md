# PEC G36 纯文档规划：非恒等 mask 自身 transform（遮罩的平移 / 缩放 / 旋转 / 错切）在片段遮罩 clipMask 中的预览==导出一致（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待 @字幕导出 @音频 @跨端 @美术设计 四方审阅齐 4/4 后，再基于届时最新主线进入 TDD 编码）。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**234899c8**（feat/studio-foundation-20261125 当前 HEAD；已合入 PEC G34 557e8db2 → 合并 fd778fb8、XD10 Batch 31 115563b2 → 合并 234899c8）。规划工作区 /workspace/studio-pec-g36-plan-20261219，分支 jiujiu/pec-g36-plan-20261219，remote.origin.pushurl = DISABLED。下文行号均以 **234899c8** 为准；后续合入可能使行号平移，编码时按符号名定位。
> **与 G35 的关系**：G35 规划 9cf1d990（在审，未合入）处理「透明 PNG 静帧 + clipMask + 非恒等 crop / colorBasic / transform2d」。G36 处理的是**另一个参数维度**：mask 效果自身的 transform 参数。两者不重复；G36 v1 明确排除透明静帧、同片段非恒等效果与转场窗口（见 §3.1、§3.6）。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理「视频或不透明静帧 + 一个合法的片段 mask，其 transform 非恒等但可逆、静态、无关键帧；同片段 crop / transform2d / colorBasic 缺失、禁用或恒等且静态；不在任何转场窗口」这一子集。该子集在 234899c8 上预览与导出**两侧都以 UNSUPPORTED_EDIT_TECHNIQUE 拒绝**（§1.3），所以是「两侧一致地不可用」的功能缺口，不是两侧像素分歧。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 0. 缺口选择依据

| 候选 | 234899c8 实码核对 | 结论 |
| --- | --- | --- |
| 候选 1：非恒等 mask 自身 transform | packages/studio_document/lib/s5_clip_mask.dart:82–87 与 s5_clip_mask_effects.dart:91–96 都要求 transform 逐项等于 [1, 0, 0, 1, 0, 0]，否则 _refuse()；G26 SDK S6 'transform'（g26_clip_mask_preview_export_20261219_test.dart:630–636）锁定两侧拒绝 | **未实现，选为本刀** |
| 候选 2：转场窗口内 mask + 非恒等 crop / colorBasic / transform2d | 转场分支 studio_sdk.dart:1659–1686 对两腿调用 clipMaskSpec，clipMaskSpec 在 s5_clip_mask.dart:109、:115 拒绝非恒等效果 | 未实现，但依赖两腿分别做 G34 重采样再合成，改动面更大，留作后续 |

**需要四方明确裁决的前置问题**：G26 规划 §1.4（g26-mask-effect-preview-export-plan-20261219.md:48）写明「规格**没有**写明 transform[6] 的排列顺序与坐标单位」，因此当时只准入恒等且「不臆造约定」。schema（packages/studio_document/lib/src/project_schema.dart:1653–1669）只规定 transform 为 6 个数值、范围 ±1e12。本规划在 §3.3 提出一个**显式约定**供四方审阅确认；若四方不认可该约定，G36 不进入编码，改做候选 2。注意：任务描述中把 mask.transform 写成 translationX / translationY / scaleX / scaleY / rotationDeg，这是 transform2d 的参数名；mask 的 transform 实际是 6 元数组，本规划按数组处理。

---

## 1. 现状与精确缺口

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 状态 |
| --- | --- | --- |
| G26 | 片段 mask：静态、mask transform 恒等、同片段 crop / transform2d / colorBasic 缺失、禁用或恒等且静态、非转场 | 已合入 |
| G27 / G29 / G31 / G28 | 透明静帧自身 alpha；透明静帧 + G26 mask | 已合入 |
| G30 / G32 | 叠化 / 非叠化转场窗口内的 G26 mask（transform 恒等） | 已合入 |
| G33 | 透明静帧 + 非恒等效果，无 mask | 已合入 |
| G34 | 视频 / 不透明静帧 + G26 mask（transform 恒等）+ 非恒等静态 crop / colorBasic / transform2d | **已合入 234899c8**（557e8db2 → fd778fb8） |
| G35 | 透明静帧 + mask + 非恒等效果 | 规划 9cf1d990 在审 |

### 1.2 精确缺口

| 组合 | 234899c8 | G36 |
| --- | --- | --- |
| 视频 / 不透明静帧 + mask，transform 恒等，无非恒等效果 | 成功（G26） | 不改（回归） |
| **视频 / 不透明静帧 + mask，transform 非恒等、可逆、静态，同片段效果恒等或缺省，非转场** | **两侧拒绝** | **本刀** |
| mask transform 非恒等 + 同片段非恒等效果 | 两侧拒绝 | 不做（§3.6） |
| mask transform 非恒等 + 透明静帧 | 两侧拒绝 | 不做（§3.6） |
| mask transform 非恒等，转场窗口内 | 两侧拒绝 | 不做（§3.6） |

### 1.3 拒绝点（234899c8 实码）

| 位置 | 现状 |
| --- | --- |
| packages/studio_document/lib/s5_clip_mask.dart:82–87 clipMaskSpec | :83 transform 非 6 元列表即 _refuse()；:84–87 逐项不等于 [1, 0, 0, 1, 0, 0] 即 _refuse()（UNSUPPORTED_EDIT_TECHNIQUE）。 |
| packages/studio_document/lib/s5_clip_mask_effects.dart:91–96 clipMaskWithSameClipEffectsSpec | 同样要求 transform 恒等。 |
| packages/studio_document/lib/s5_clip_mask.dart:145–161 isSkippableClipMask | clipMaskSpec 抛 UNSUPPORTED_EDIT_TECHNIQUE 后，:153–157 试 clipMaskWithSameClipEffectsSpec，两者都因 transform 拒绝，返回 false；effect_registry.dart:209 因此不跳过 mask，:210–216 因 'mask' 不在 visualEffectOrder 抛 UNSUPPORTED_EDIT_TECHNIQUE。这是准入层的共同拒绝点。 |
| packages/studio_document/lib/s5_still_image_alpha.dart:37 stillImageAlphaEligible、:131 stillImageAlphaMaskEligible | 图片资产路径调用 clipMaskSpec，非恒等 transform 在此抛错（透明与不透明静帧都经过）。 |
| packages/studio_document/lib/s5_still_alpha_effects.dart:40 stillImageAlphaEffectsEligible | 同上；SDK studio_sdk.dart:1406–1432 的 G34 放行分支只在 clipMaskSameClipEffectsActive 为 true 时吞错，否则 rethrow。 |
| packages/studio_sdk/lib/studio_sdk.dart:1660–1661 转场分支 | 两腿 clipMaskSpec 对非恒等 transform 抛错。 |
| packages/studio_sdk/lib/studio_sdk.dart:1698 | 非转场、同片段效果不活跃时调用 clipMaskSpec，非恒等 transform 抛错。 |
| packages/studio_sdk/lib/studio_sdk.dart:2390–2405 共享采样路径 | previewAssetSource → _applyStillAlphaIfAny → _applyClipMaskIfAny；预览与导出共用，所以两侧同码拒绝。 |

### 1.4 mask 坐标语义

- s4.md:18 / FULL-SPEC.md:311：「mask 为灰度线性 coverage，**尺寸/变换固定绑定原图坐标**……先 crop/mask 再 transform」。
- G26 §3.3：恒等 transform 下 mask 像素 (x, y) 对应源帧像素 (x, y)。
- 因此 mask 自身 transform 应解释为「把 mask 像素映射到源（原图）坐标的变换」，之后 mask 仍随 crop / transform2d 跟随内容。G36 v1 限定同片段效果恒等，源坐标即输出坐标，避免与 G34 重采样耦合。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| **A** | 纯 Dart：新增文档层查询 clipMaskTransformSpec，沿用 G26 全部 mask 校验，但接受**可逆且有限**的非恒等 transform，并记录 6 元矩阵；isSkippableClipMask 在 G26 / G34 都拒绝时，若该查询准入则视为可跳过；对每个源像素中心做**逆映射**到 mask 坐标，双线性采样 mask 灰度（mask 范围外取 0），得到源坐标覆盖率 m，再按 G26 两种口径（覆盖率帧 / 黑底帧）施加。SDK 在 _applyClipMaskIfAny 非转场 G26 分支与图片静帧路径接入 | 预览与导出共用同一路径；transform 恒等时逐字节退化为 G26；复用 G26 口径函数的数学；零 C++；不改 clipMaskSpec / clipMaskWithSameClipEffectsSpec，G26 / G34 文档层断言不变 | 需要四方确认 §3.3 的 transform 约定；需要在静帧路径区分透明 / 不透明 | **推荐** |
| B | 先把 mask 正向栅格化（把 mask 像素画到源画布），再逐像素乘 | 直观 | 正向映射有空洞与重叠，缩放 < 1 时出现缝隙；与逆映射双线性不一致 | 否决 |
| C | 放宽 clipMaskSpec 本身接受非恒等 transform | 少写函数 | clipMaskSpec 的调用方（G27 / G28 / G33 谓词、转场分支）会把非恒等 transform 当成恒等 mask 逐像素施加，产生错误结果；破坏 G26 D2 断言 | 否决 |
| D | 修改 native 读取 mask transform | — | 触及 C++ / FFI，违反零 C++ 红线 | 否决 |
| E | 最近邻采样 mask | 实现短 | 与 s4.md transform2d「P1 双线性」的采样口径不一致，斜边锯齿 | 否决（保留为备选，若四方要求最近邻则在 R2 改） |

---

## 3. 技术规格（方案 A）

### 3.1 准入子集（G36 v1）

同时满足：
1. point.secondary == null（不在任何转场窗口）；
2. 片段恰有一个 mask，且除 transform 外全部满足 G26 校验：pluginVersion '1.0.0'、owner 为该片段、extensions 为空、keyframes 为空、参数键恰为 {blobHash, transform, invert}、invert 为 bool、blob 存在且 role 为 'mask'、mask 启用；
3. transform 为 6 个有限数值，按 §3.3 约定可逆（|det| > 1e-12），且**非恒等**（恒等继续走 G26，逐字节不变）；
4. 同片段启用的 crop / transform2d / colorBasic 缺失、禁用或恒等且无关键帧（与 clipMaskSpec :100–117 同一判定）；
5. 采样资产为视频，或不透明静帧（G34 同一判定：decodeStillAlphaPng 非 null 时 !hasTransparency，否则 _isOpaqueNoTrnsPng）；
6. 解码后 mask 宽高等于帧宽高，源尺寸等于帧尺寸（沿用 G26 尺寸要求）。

不满足时维持现状：mask 关键帧、双 mask、不可逆矩阵、透明静帧、非恒等效果、转场窗口、尺寸不符继续 UNSUPPORTED_EDIT_TECHNIQUE；blob 缺失 REF_NOT_FOUND；role 不符 RESOURCE_ROLE_MISMATCH；非灰度 mask MASK_MEDIA_UNSUPPORTED。

### 3.2 文档层

- 新文件 packages/studio_document/lib/s5_clip_mask_transform.dart（纯 Dart、Web-safe：只依赖 dart:typed_data、dart:math、studio_contracts、s5_clip_mask.dart、s5_video_track_stack.dart）。
- final class ClipMaskTransformSpec { blobHash; invert; List<double> transform; }。
- ClipMaskTransformSpec? clipMaskTransformSpec(project, clipId)：复刻 G26 校验，但第 3 条改为 §3.1 第 3 条；transform 恒等时返回 null（交给 G26）；同片段效果非恒等或有关键帧时 _refuse()。
- 覆盖率重采样：
  - double clipMaskCoverageAt(maskGray, maskWidth, maskHeight, transform, invert, x, y)：源像素中心 (x+0.5, y+0.5) 经逆矩阵映射到 mask 坐标，减 0.5 得连续索引 (u, v)，双线性取灰度（越界邻居按 0），除以 255，invert 时取 1 − m。
  - Uint8List applyTransformedClipMaskToCoverageLayer(...)：C' = round(C · m)，C' == 0 时 RGB 清零（与 s5_clip_mask.dart:212–237 同式）。
  - Uint8List applyTransformedClipMaskToBlackComposite(...)：encodeBt709(decodeBt709(v) · m)（与 s5_clip_mask.dart:241–268 同式）。
- 修改 packages/studio_document/lib/s5_clip_mask.dart isSkippableClipMask（:145–165）：在 :159 返回 false 之前，若 clipMaskTransformSpec 返回非 null 则返回 true；其余不变。clipMaskSpec、clipMaskWithSameClipEffectsSpec 不改。
- packages/studio_document/lib/studio_document.dart 导出新文件。

### 3.3 transform[6] 约定（待四方确认）

采用与 Canvas / SVG / PDF 相同的 2D 仿射排列 [a, b, c, d, e, f]：

    x' = a·x + c·y + e
    y' = b·x + d·y + f

- (x, y) 为 mask 像素坐标（像素边界坐标，像素中心在 +0.5），(x', y') 为源（原图）像素坐标，单位为像素；
- 恒等 [1, 0, 0, 1, 0, 0] 与 G26 一致；
- 例：平移 +4 像素 → [1, 0, 0, 1, 4, 0]；绕原点缩放 2 → [2, 0, 0, 2, 0, 0]；旋转 θ → [cosθ, sinθ, −sinθ, cosθ, 0, 0]；
- 逆映射：det = a·d − b·c，(x, y) = ((d·(x'−e) − c·(y'−f)) / det, (−b·(x'−e) + a·(y'−f)) / det)；
- 双线性：取 (⌊u⌋, ⌊v⌋) 四邻域，权重为小数部分；任一邻居越出 mask 边界时该邻居灰度取 0；
- mask 映射范围之外覆盖率为 0（invert 时为 1）。

依据：该排列是 6 元 2D 仿射最通行的序列化，且恒等形式与 schema 默认和 G26 判定一致。规格未写明，故列为待裁决项（§0）。

### 3.4 SDK 接入点 packages/studio_sdk/lib/studio_sdk.dart

- _applyClipMaskIfAny（:1643）非转场分支：在 :1689 G34 判定之前，若 clipMaskTransformSpec(json, point.clipId) 返回非 null，转入新私有方法 _applyTransformedClipMaskIfAny。
- _applyTransformedClipMaskIfAny：解码并缓存 mask（_clipMaskCache）；mask 尺寸 ≠ 帧尺寸 → UNSUPPORTED_EDIT_TECHNIQUE；图片资产按 G34 :1760–1773 判定透明度，透明或无法判定 → UNSUPPORTED_EDIT_TECHNIQUE（维持现状）；按 layerCoverage 调用 §3.2 两个函数；保留 pts / startPts / timeBase / packetsRead。
- _applyStillAlphaIfAny（:1396）：图片资产路径中，若 stillImageAlphaEligible（:1442）或 stillImageAlphaEffectsEligible 因 clipMaskSpec 抛 UNSUPPORTED_EDIT_TECHNIQUE，且非转场、clipMaskTransformSpec 准入，则吞掉该错误并继续，使帧到达 _applyClipMaskIfAny 的 G36 分支；其他错误照旧传播。_applyStillAlphaMaskIfAny 对非恒等 transform 的 clipMaskSpec 调用同样需在准入时跳过（返回原帧），由后续 G36 分支处理。
- 转场分支 :1659–1686 不改。
- 黑底口径不做 G34 的 YUV420P 往返：G26 黑底口径直接在 native 黑底帧上乘 m，G36 沿用 G26 口径。

### 3.5 退化与一致性保证

- transform 恒等 → clipMaskTransformSpec 返回 null，走 G26，逐字节不变；
- transform 为 [1, 0, 0, 1, 0, 0] 数值等价写法（如 1.0）按恒等处理（与 G26 的 v != 1 判定一致）；
- 整数平移且不 invert、mask 为 0/255：结果等于把 G26 mask 平移同样像素数（越界补 0）后的 G26 输出，逐字节相同；
- 节目音频不受影响。

### 3.6 仍未解决的缺口（本刀不做）

- mask transform 非恒等 + 同片段非恒等 crop / transform2d / colorBasic；
- mask transform 非恒等 + 透明静帧（G27 / G28 / G29 / G31 子集）；
- mask transform 非恒等，转场窗口内（叠化与非叠化）；
- mask 关键帧（含 transform 关键帧）；mask 尺寸 ≠ 源帧尺寸；
- 转场窗口内 mask + 非恒等效果（候选 2）；
- G35 范围（透明静帧 + mask + 非恒等效果）；
- 单轨实时播放（不经过共享采样路径）。

### 3.7 错误码

不新增错误码。

### 3.8 既有测试迁移审计（需四方明确确认）

在 234899c8 上检索所有 studio_document / studio_sdk 测试中非恒等 mask transform 的夹具（检索 transform: [、transform: const [，排除恒等 [1, 0, 0, 1, 0, 0]），并检索「mask transform」字样。

**需要迁移（2 处）**：

| # | 文件 | 测试 | 行号 | 现状 | G36 迁移方式 |
| --- | --- | --- | --- | --- | --- |
| 1 | packages/studio_document/test/preview_export_consistency/g26_clip_mask_20261219_test.dart | D2: 'valid identity mask returns blobHash/invert; out-of-subset -> UNSUPPORTED_EDIT_TECHNIQUE'（:127） | 夹具 :138–139 'non-identity transform' [1, 0, 0, 1, 3, 0]；clipMaskSpec 断言 :156–158；**admittedClipEffects 断言 :159–161** | admittedClipEffects 抛 UNSUPPORTED_EDIT_TECHNIQUE | 仅 'non-identity transform' 一项的 :159–161 改为 admittedClipEffects 不再抛错、isSkippableClipMask 为 true；:156–158 clipMaskSpec 仍拒绝，保持不变；其余 4 项（关键帧、extensions、pluginVersion、多余参数）不变 |
| 2 | packages/studio_sdk/test/preview_export_consistency/g26_clip_mask_preview_export_20261219_test.dart | S6: 'refusals identical on preview and export sides'（:615） | check('transform') :630–636，transform [1, 0, 0, 1, 4, 0]，视频片段 + halfMask | 两侧拒绝 | 改为两侧成功且预览 == 导出逐字节；结果等于 halfMask 向 +x 平移 4 像素（越界补 0）后的 G26 输出；S6 其余项（非灰度、尺寸、role、转场）不变 |

**不受影响（继续断言拒绝或只是夹具默认值）**：

| 文件 | 测试 | 行号 | 原因 |
| --- | --- | --- | --- |
| packages/studio_document/test/preview_export_consistency/g34_clip_mask_effects_20261219_test.dart | D3: 'invalid mask, keyframed effects, missing blob / wrong role keep refusal and error codes'（:287） | 夹具 :308–309，reason :311 'non-identity mask transform'，同片段带非恒等 crop | G36 v1 排除同片段非恒等效果，clipMaskTransformSpec 对此 _refuse()，断言保持 |
| packages/studio_sdk/test/preview_export_consistency/g32_clip_mask_nondissolve_transitions_preview_export_20261219_test.dart | S8: 'fail-closed out-of-subset mask, baselines invariance & stillAlpha measurement'（:760） | 注释 :764；transform [2, 0, 0, 1, 0, 0] :774；断言 :778–779 | 转场窗口内，G36 不改转场分支，保持拒绝 |
| G26 / G27 / G28 / G29 / G30 / G31 / G33 / G34 其余 mask 夹具 | — | transform 均为恒等 [1, 0, 0, 1, 0, 0] | 不涉及 |

**冻结判定**：在 234899c8 上 git grep 在 docs/implementation/ 下检索 g26_clip_mask、g34_clip_mask、g32_clip_mask、g30_clip_mask、s5_clip_mask 均 0 命中，上述均为本线自有非冻结测试。

**审计结论**：需迁移 **2 处**（G26 文档层 D2 的 admittedClipEffects 一项、G26 SDK S6 'transform'）；若编码回归发现其他锁定用例，先停下并在 R2 列出后再送审。

### 3.9 文件冲突核对

- G35 规划 9cf1d990 在审；其编码（若获准）会改 studio_sdk.dart 的 _applyClipMaskWithEffectsIfAny 与 s5_still_alpha_effects.dart，并可能改 studio_document.dart 导出。G36 改 _applyClipMaskIfAny / _applyStillAlphaIfAny 与 isSkippableClipMask。studio_sdk.dart 与 studio_document.dart 有同文件交集，编码先后需与 G35 编码错开或在合并时核对。
- 美术 P2-2 UI Batch 33 d7a9e76b（在审）只涉及 studio_editor_ui/，零交集。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. 新增 packages/studio_document/lib/s5_clip_mask_transform.dart（§3.2、§3.3），并在 studio_document.dart 导出。
2. 修改 packages/studio_document/lib/s5_clip_mask.dart：isSkippableClipMask 增加 G36 准入分支（§3.2）。
3. 修改 packages/studio_sdk/lib/studio_sdk.dart：_applyClipMaskIfAny 接入、新增 _applyTransformedClipMaskIfAny、_applyStillAlphaIfAny / _applyStillAlphaMaskIfAny 图片路径放行（§3.4）。
4. 新增文档层测试 packages/studio_document/test/preview_export_consistency/g36_clip_mask_transform_20261219_test.dart（D1–D6）。
5. 新增 SDK 端到端测试 packages/studio_sdk/test/preview_export_consistency/g36_clip_mask_transform_preview_export_20261219_test.dart（S1–S8）。
6. 迁移（§3.8）G26 文档层 D2 :159–161、G26 SDK S6 :630–636。
7. 本文档追加 R2 编码与验证记录。

**零改动**：clipMaskSpec、clipMaskWithSameClipEffectsSpec、s5_clip_mask_effects.dart、s5_still_image_alpha.dart、s5_still_alpha_effects.dart、解码器、packages/studio_editor_ui/、packages/studio_peer_ui/、packages/studio_peer_io/、apps/studio_demo/、native/、音频域（I-023 / V-024 / I-060 / I-009 / SetAudioTrackState / syncLock）、字幕导出域（零烧录 / CaptionStore）、schemas/project.schema.json 与 SQLite user_version = 9、LICENSE.core、remainingAcceptance、docs/implementation/、冻结测试。

---

## 5. TDD 测试矩阵

### 5.1 文档层 D1–D6

| 编号 | 断言 |
| --- | --- |
| D1 | 非恒等可逆 transform、其余合法、同片段效果恒等：clipMaskTransformSpec 返回 spec 与矩阵；isSkippableClipMask 为 true；admittedClipEffects 不抛错；clipMaskSpec 仍抛 UNSUPPORTED_EDIT_TECHNIQUE |
| D2 | 恒等 transform → clipMaskTransformSpec 返回 null；applyTransformedClipMaskToCoverageLayer / BlackComposite 在 transform 恒等时与 G26 对应函数逐字节相同（含 invert） |
| D3 | 整数平移 [1, 0, 0, 1, 4, 0] 作用于 0/255 halfMask：结果等于手工平移后的 G26 输出，逐字节相同；平移方向符合 §3.3（+x 向右） |
| D4 | 缩放 2、旋转 30°、错切：覆盖率边界位置与 §3.3 逆映射手算一致；mask 映射范围外为 0（invert 时为 1） |
| D5 | 继续拒绝：不可逆矩阵（det = 0，如 [1, 2, 2, 4, 0, 0]）、非 6 元、非数值、mask 关键帧、双 mask、同片段非恒等 crop / transform2d / colorBasic、效果关键帧 → UNSUPPORTED_EDIT_TECHNIQUE；blob 缺失 REF_NOT_FOUND；role 不符 RESOURCE_ROLE_MISMATCH |
| D6 | 覆盖率帧 C' = round(C · m)、C' == 0 清 RGB；黑底帧线性光乘 m；mask 尺寸 ≠ 帧尺寸、缓冲长度不符 → UNSUPPORTED_EDIT_TECHNIQUE |

### 5.2 SDK 端到端 S1–S8（预览 = 时间线合成帧，导出 = 真实 exportVideo preEncoderRgbaDiagnostic，--concurrency=1）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨黑底视频 + halfMask + 平移 [1, 0, 0, 1, 4, 0]：两侧成功，预览 == 导出逐字节；遮罩边界右移 4 像素 |
| S2 | 单轨视频 + 缩放 [2, 0, 0, 2, 0, 0] 与缩小 [0.5, 0, 0, 0.5, 0, 0]：两侧成功且一致；范围外按 0 |
| S3 | 旋转 30° + 平移：两侧成功且一致；斜边双线性过渡 |
| S4 | invert = true + 非恒等 transform：两侧成功且一致；范围外为可见 |
| S5 | 不透明静帧 + 非恒等 transform：两侧成功且一致；透明静帧 + 非恒等 transform：两侧维持 UNSUPPORTED_EDIT_TECHNIQUE |
| S6 | 多轨 PiP 上层视频 + 非恒等 transform mask + opacity 0.5：两侧成功且一致，opacity 只施加一次，覆盖率口径正确透出下层 |
| S7 | 边界 fail-closed 与回归：不可逆矩阵、mask 关键帧、同片段非恒等 crop / transform2d / colorBasic + 非恒等 transform、转场窗口内非恒等 transform、mask 尺寸不符两侧维持拒绝；损坏 mask 两侧同码；G26 / G28 / G30 / G32 / G34 回归逐字节等于基线；§3.8 两处迁移后通过 |
| S8 | 节目音频 PCM：同一工程带 / 不带「非恒等 transform mask」时 captureExportProgramPcm 逐字节不变（沿用 G34 S9 :964 布局：音频片段在下层轨，被编辑片段在上层 PiP 轨） |

回归：packages/studio_document/test/preview_export_consistency/ 全量，以及 studio_sdk 的 G26–G34 相关文件（--concurrency=1 --timeout 2x）；dart analyze 对修改与新增文件 0 新增 issue。

---

## 6. 全局红线与静态门禁

- 纯 Dart；s5_clip_mask_transform.dart 静态扫描 dart:io / dart:ffi / package:flutter 的 import/export 0 命中。
- 零 C++ / FFI / UI；不改 schemas/project.schema.json、SQLite user_version = 9、docs/implementation/、冻结测试、remainingAcceptance、LICENSE.core。
- 字幕零烧录：不改字幕路径。
- 仅云端 Linux CPU 本地口径；不宣称预览与导出整体一致，不宣称真机或商店发行验收。

## 7. 自审清单

- [x] 已在 234899c8 实码确认拒绝点（s5_clip_mask.dart:82–87、s5_clip_mask_effects.dart:91–96、isSkippableClipMask :145–161、静帧谓词、SDK :1698）。
- [x] 已确认候选 1 未实现，且不与 G35 重复。
- [x] 已如实列出 G26 §1.4「规格未写明 transform[6] 约定」，并把 §3.3 约定列为四方待裁决项。
- [x] 未放宽 clipMaskSpec，避免 G27 / G28 / G33 谓词与转场分支误把非恒等 transform 当恒等处理。
- [x] §3.8 审计完成：需迁移 2 处；G34 D3、G32 S8 继续拒绝；docs/implementation/ 0 命中。
- [x] 本提交只有本文件，未推送。

## 8. 修改记录

- R1（2026-12-19 Asia/Shanghai）：初稿。基于 234899c8 代码读取选定「非恒等 mask 自身 transform」，推荐方案 A（逆映射 + 双线性，恒等退化 G26），提出 §3.3 transform[6] 约定待四方确认，列出 §3.8 两处迁移。本阶段未运行定向探针；现状判定依据 234899c8 实码与 G26 S6 / G32 S8 既有断言。

- R2（2026-12-19 Asia/Shanghai）：编码与验证记录。编码工作区 /workspace/studio-pec-g36-code-20261219，分支 jiujiu/pec-g36-clip-mask-transform-code-20261219，基线 27ca134c（已含 G35），push=DISABLED，未推送。按 4/4 过审方案 A 实现：
  - 新增 packages/studio_document/lib/s5_clip_mask_transform.dart：ClipMaskTransformSpec、clipMaskTransformSpec（恒等 transform 返回 null，交给 G26；|det| <= 1e-12、非有限值、非 6 元、非数值拒绝）、clipMaskCoverageAt（源像素中心逆映射 + 双线性，越界邻居取 0，invert 取 1 − m）、applyTransformedClipMaskToCoverageLayer / applyTransformedClipMaskToBlackComposite（恒等矩阵直接委托 G26 函数，逐字节一致）；studio_document.dart 导出。
  - s5_clip_mask.dart：isSkippableClipMask 在 G26 / G34 均拒绝后增加 G36 准入分支；clipMaskSpec、clipMaskWithSameClipEffectsSpec 未改。
  - studio_sdk.dart：_applyClipMaskIfAny 非转场分支在 G34 判定前接入 _applyTransformedClipMaskIfAny（图片资产按 G34 口径判透明，透明或无法判定、mask 尺寸不符 → UNSUPPORTED_EDIT_TECHNIQUE；黑底口径沿用 G26，不做 YUV 往返）；_applyStillAlphaIfAny 中 stillImageAlphaEffectsEligible / stillImageAlphaEligible、_applyStillAlphaMaskIfAny 中 stillImageAlphaMaskEligible 因 clipMaskSpec 抛 UNSUPPORTED_EDIT_TECHNIQUE 时，若非转场且 clipMaskTransformSpec 准入则放行；转场分支未改。
  - §3.8 迁移仅 2 处：G26 文档层 D2 的 'non-identity transform' 项（clipMaskSpec 仍拒绝保持不变，admittedClipEffects 改为不抛错且 isSkippableClipMask 为 true）；G26 SDK S6 'transform' 改为两侧成功、预览 == 导出，且等于 halfMask 向 +x 平移 4 像素后的 G26 输出。G34 D3、G32 S8 及其他既有测试未改。
  - TDD：先写 G36 文档层 D1–D6 与 SDK S1–S8 测试；文档层编译先红（符号未定义，RED_EXIT=1），SDK 8/8 以准入层 UNSUPPORTED_EDIT_TECHNIQUE 先红（RED_EXIT=1）；随后实现生产代码转绿。
  - 云端 Linux CPU 本机验证（仅限此口径，不宣称预览与导出整体一致、六端真机、UI 接线或商店发行验收）：
    - Web 安全扫描：studio_document 的 s5_clip_mask_transform.dart、s5_clip_mask.dart、studio_document.dart 中 dart:io / dart:ffi / package:flutter 的 import/export 0 命中。
    - dart analyze：新增/修改的文档库与测试文件 No issues found!；studio_sdk.dart 为 6 条既有 warning/info，与基线 27ca134c 相同，0 新增。
    - dart test packages/studio_document/test/preview_export_consistency/：482/482 全绿。
    - dart test --concurrency=1 --timeout 2x（studio_sdk G36 + G26 + G34 + G32 四份）：34/34 全绿。
  - 仍未解决：见 §3.6（非恒等 transform + 同片段非恒等效果、+ 透明静帧、转场窗口内、mask 关键帧、尺寸不符等）。
