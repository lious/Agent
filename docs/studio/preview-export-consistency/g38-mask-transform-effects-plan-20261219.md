# PEC G38 纯文档规划：非恒等 mask.transform + 同片段非恒等静态 crop / colorBasic / transform2d 的预览==导出一致（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待 @字幕导出 @音频 @跨端 @美术设计 四方审阅齐 4/4 后，再基于届时最新主线进入 TDD 编码）。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**0f315f27**（feat/studio-foundation-20261125 当前 HEAD；已合入 PEC G35 6f23b1a4 → 27ca134c、PEC G36 881acd0f → 0f315f27）。规划工作区 /workspace/studio-pec-g38-plan-20261219，分支 jiujiu/pec-g38-mask-transform-effects-plan-20261219，remote.origin.pushurl = DISABLED。下文行号均以 **0f315f27** 为准；后续合入可能使行号平移，编码时按符号名定位。
> **与 G35 / G37 的关系**：G35（已合入）处理透明静帧 + mask（mask transform 恒等）+ 非恒等效果；G37（编码 99535d02，尚未合入 0f315f27）处理转场窗口内 mask（mask transform 恒等）+ 非恒等效果。G38 只处理**非转场、视频 / 不透明静帧、mask 自身 transform 非恒等 + 同片段非恒等静态效果**，与 G35 / G37 零重叠。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理上述子集。在 0f315f27 上该子集预览与导出**两侧都以 UNSUPPORTED_EDIT_TECHNIQUE 拒绝**，拒绝发生在文档层准入 admittedClipEffects（§1.3 探针），所以是「两侧一致地不可用」的功能缺口，不是两侧像素分歧。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 0. 缺口选择依据

| 候选 | 0f315f27 实码核对 | 结论 |
| --- | --- | --- |
| 非恒等 mask.transform + 同片段非恒等静态 crop / colorBasic / transform2d（非转场，视频 / 不透明静帧） | clipMaskTransformSpec（G36）在 s5_clip_mask_transform.dart:139 拒绝非恒等效果；clipMaskWithSameClipEffectsSpec（G34）在 s5_clip_mask_effects.dart:93–95 拒绝非恒等 mask transform；G36 规划 §3.6 第一条将其列为未解决 | **未实现，选为本刀** |
| 转场窗口内 mask + 非恒等效果 | G37 范围（编码中，未合入） | 不做 |
| 透明静帧 + 非恒等 mask.transform | G36 SDK S5 :781–783 锁定两侧拒绝 | 不做（§3.6） |

---

## 1. 现状与精确缺口

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 状态 |
| --- | --- | --- |
| G26 | 片段 mask：静态、mask transform 恒等、同片段效果缺失 / 禁用 / 恒等且静态、非转场 | 已合入 |
| G27 / G28 / G29 / G31 | 透明静帧自身 alpha；透明静帧 + G26 mask | 已合入 |
| G30 / G32 | 叠化 / 非叠化转场窗口内的 G26 mask | 已合入 |
| G33 | 透明静帧 + 非恒等效果，无 mask | 已合入 |
| G34 | 视频 / 不透明静帧 + mask（transform 恒等）+ 非恒等静态 crop / colorBasic / transform2d，非转场 | 已合入 |
| G35 | 透明静帧 + mask（transform 恒等）+ 非恒等静态效果，非转场 | 已合入 |
| G36 | 非恒等可逆静态 mask.transform，同片段效果恒等 / 缺省，非转场 | **已合入 0f315f27**（881acd0f） |
| G37 | 转场窗口内 mask（transform 恒等）+ 非恒等静态效果 | 编码 99535d02，未合入 0f315f27；不在本刀范围 |

### 1.2 精确缺口

| 组合 | 0f315f27 | G38 |
| --- | --- | --- |
| 视频 / 不透明静帧 + mask，transform 恒等 + 非恒等静态效果 | 成功（G34） | 不改（回归） |
| 视频 / 不透明静帧 + mask，transform 非恒等，同片段效果恒等 / 缺省 | 成功（G36） | 不改（回归） |
| **视频 / 不透明静帧 + mask，transform 非恒等可逆静态 + 同片段至少一个非恒等静态 crop / colorBasic / transform2d，非转场** | **两侧 UNSUPPORTED_EDIT_TECHNIQUE** | **本刀** |
| 同上但透明静帧 | 两侧拒绝（准入层） | 不做（§3.6） |
| 同上但位于转场窗口 | 两侧拒绝 | 不做（§3.6） |

### 1.3 拒绝点（0f315f27 实码 + 探针）

| 位置 | 现状 |
| --- | --- |
| packages/studio_document/lib/s5_clip_mask.dart:83–88 clipMaskSpec | :83 transform 非 6 元即 _refuse()；:85–87 逐项不等于 [1, 0, 0, 1, 0, 0] 即 _refuse()（UNSUPPORTED_EDIT_TECHNIQUE）。另 :110 效果关键帧、:116 效果非恒等也拒绝。 |
| packages/studio_document/lib/s5_clip_mask_effects.dart:91–96 clipMaskWithSameClipEffectsSpec（G34） | :93–95 要求 mask transform 逐项恒等，否则 _refuse()。 |
| packages/studio_document/lib/s5_clip_mask_transform.dart:121–141 clipMaskTransformSpec（G36） | :131 效果关键帧 _refuse()；**:139 同片段 crop / transform2d / colorBasic 参数非恒等即 _refuse()**（注释 :122 写明「G36 v1 excludes non-identity same-clip effects」）。 |
| packages/studio_document/lib/s5_clip_mask.dart:126–175 isSkippableClipMask | :147 clipMaskSpec → :154 clipMaskWithSameClipEffectsSpec → :164 clipMaskTransformSpec 依次回退；三者对 G38 组合都抛 UNSUPPORTED_EDIT_TECHNIQUE，:166 返回 false。 |
| packages/studio_document/lib/effect_registry.dart:209 → :219 admittedClipEffects | :209 mask 不可跳过，:210 'mask' 不在 visualEffectOrder，**:219 抛 UNSUPPORTED_EDIT_TECHNIQUE。这是实测的直接拒绝点。** |
| packages/studio_sdk/lib/studio_sdk.dart:1720 _applyClipMaskIfAny 非转场 G36 分支 | 准入放行后才会到达；clipMaskTransformSpec 对 G38 组合在此抛 UNSUPPORTED_EDIT_TECHNIQUE（潜在拒绝点，需接入 G38）。 |
| packages/studio_sdk/lib/studio_sdk.dart:1421–1438、:1459–1466 _applyStillAlphaIfAny；:1599–1608 _applyStillAlphaMaskIfAny | 图片资产路径：静帧谓词 stillImageAlphaEffectsEligible（s5_still_alpha_effects.dart:40）、stillImageAlphaEligible（s5_still_image_alpha.dart:37）、stillImageAlphaMaskEligible（s5_still_image_alpha.dart:131）调用 clipMaskSpec，对 G38 组合抛错；G36 放行条件 _clipMaskTransformAdmitted（:1783–1789）为 false，G34 放行条件 clipMaskWithSameClipEffectsSpec（:1434）抛错，故 rethrow（潜在拒绝点，需放行）。 |
| packages/studio_sdk/lib/studio_sdk.dart:1690–1716 转场分支 | 两腿 clipMaskSpec 拒绝；G38 不改。 |
| packages/studio_sdk/lib/studio_sdk.dart:2588–2603 共享采样路径 | previewAssetSource → _applyStillAlphaIfAny → _applyClipMaskIfAny，预览与导出共用。 |

**探针（云端 Linux CPU 本机，0f315f27，native 库 /workspace/agent-foundation-20261125/native/studio_media/build/libstudio_media.so；探针文件仅临时放入测试目录后删除，工作区保持干净）**：

文档层（mask transform [1, 0, 0, 1, 4, 0]）：

| 同片段效果 | clipMaskSpec | G34 查询 | G36 查询 | isSkippableClipMask | admittedClipEffects |
| --- | --- | --- | --- | --- | --- |
| 无 / 恒等 crop | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | 返回 spec | true | 准入 |
| crop left 0.1 | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | false | **UNSUPPORTED_EDIT_TECHNIQUE** |
| transform2d scaleX 0.5 | 同上 | 同上 | 同上 | false | **UNSUPPORTED_EDIT_TECHNIQUE** |
| colorBasic exposure +1 | 同上 | 同上 | 同上 | false | **UNSUPPORTED_EDIT_TECHNIQUE** |

SDK 端到端（mask transform [1, 0, 0, 1, 4, 0]，帧 1）：

| 工程 | 预览 | 导出 | 抛出位置 |
| --- | --- | --- | --- |
| 视频 + 非恒等 transform（G36 对照） | NO_ERROR | NO_ERROR | — |
| 视频 + 非恒等 transform + crop left 0.25 | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | effect_registry.dart:219 admittedClipEffects |
| 视频 + 非恒等 transform + scale 0.5 | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | 同上 |
| 视频 + 非恒等 transform + exposure +1 | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | 同上 |
| 不透明静帧（RGBA PNG 全不透明）+ 非恒等 transform | NO_ERROR | NO_ERROR | — |
| 不透明静帧 + 非恒等 transform + crop | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | effect_registry.dart:219 |
| 透明静帧 + 非恒等 transform（G36 S5 边界） | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | studio_sdk.dart:1823 _applyTransformedClipMaskIfAny |
| 透明静帧 + 非恒等 transform + crop | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | effect_registry.dart:219 |

### 1.4 坐标语义

- mask.transform 沿用 G36 已过审约定（G36 §3.3）：Canvas / SVG [a, b, c, d, e, f]，x' = a·x + c·y + e，y' = b·x + d·y + f，把 **mask 像素坐标映射到源（原图）像素坐标**，单位像素。
- s4.md:18 / FULL-SPEC.md:311：「mask 为灰度线性 coverage，尺寸/变换固定绑定原图坐标……先 crop/mask 再 transform」。
- G34 resampleMaskedSourceWithEffects（s5_clip_mask_effects.dart:177 起）在**源坐标**读取 mask（:264–267 maskAt(px, py) 以源像素整数索引取灰度），乘入逆 transform2d 双线性采样权重（:355–357 cov · m · wx · wy），crop 覆盖率同在源坐标（:304–317），colorBasic 在加权平均之后施加（:372–379）。
- 因此 G38 的顺序为：**mask.transform（mask → 源）→ 在源坐标得到覆盖率 m → crop 覆盖率（源坐标）→ transform2d 逆映射双线性重采样 → colorBasic**。mask 经自身 transform 后仍随 crop / transform2d 跟随内容。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| **A** | 纯 Dart：新增文档层查询 clipMaskTransformWithSameClipEffectsSpec，复用 G36 的 mask / transform 校验（非恒等、有限、可逆），复用 G34 的「同片段效果可非恒等但必须静态」校验；isSkippableClipMask 在 G26 / G34 / G36 都拒绝后，若该查询准入则视为可跳过。像素层给 G34 的 resampleMaskedSourceWithEffects 增加可选参数 maskTransform（默认 null = 现状），非 null 时把 maskAt 换成 G36 的 clipMaskCoverageAt（源像素索引对应的源像素中心逆映射到 mask 坐标、双线性）。SDK 在 _applyClipMaskIfAny 非转场分支、G36 分支之前 / 之后接入 G38 分支，复用 G34 的预效果源帧取样、透明静帧判定与黑底 YUV420P 往返 | 预览与导出共用同一路径；maskTransform 为 null 时 G34 逐字节不变；maskTransform 恒等时 clipMaskCoverageAt 与逐像素取值一致（见 §3.5）；mask transform 非恒等 + 效果恒等不进入 G38，继续走 G36 逐字节不变；零 C++；不改 clipMaskSpec / 两个既有查询的语义 | 需要改 s5_clip_mask_effects.dart 的函数签名（仅新增可选参数）；需要在静帧路径放行并继续拒绝透明静帧 | **推荐** |
| B | 先按 G36 把变换后的 mask 栅格化成源尺寸灰度图（0–255 量化），再交给 G34 resampleMaskedSourceWithEffects | 不改 G34 函数体 | 中间量化到 8 位带来额外误差，与直接浮点覆盖率不逐位一致；多一次全帧分配 | 否决 |
| C | 放宽 clipMaskTransformSpec 接受非恒等效果 | 少写函数 | clipMaskTransformSpec 返回的 spec 会被 SDK :1720 交给 _applyTransformedClipMaskIfAny，后者在**输出帧**上逐像素施加变换 mask，忽略 crop / transform2d 重采样，产生错误像素 | 否决 |
| D | 修改 native render_opacity_frame 读取 mask transform | — | 触及 C++ / FFI，违反零 C++ 红线 | 否决 |

---

## 3. 技术规格（方案 A）

### 3.1 准入子集（G38 v1）

同时满足：
1. point.secondary == null（不在任何转场窗口）；
2. 片段恰有一个启用的 mask，除 transform 外满足 G26 校验（pluginVersion '1.0.0'、owner 为该片段、extensions 为空、keyframes 为空、参数键恰为 {blobHash, transform, invert}、invert 为 bool、blob 存在且 role 为 'mask'）；
3. mask.transform 为 6 个有限数值、可逆（|det| > 1e-12，与 s5_clip_mask_transform.dart:107–108 同一判定）、**非恒等**；
4. 同片段启用的 crop / transform2d / colorBasic 无关键帧，且**至少一个非恒等**（clipMaskSameClipEffectsActive 为 true，s5_clip_mask_effects.dart:124–141）；全部恒等或缺省时继续走 G36；
5. 采样资产为视频，或不透明静帧（G34 / G36 同一判定：decodeStillAlphaPng 非 null 时 !hasTransparency，否则 _isOpaqueNoTrnsPng，studio_sdk.dart:2037 起）；
6. 解码后 mask 宽高等于帧宽高，预效果源帧尺寸等于帧尺寸（G34 :1923–1934 同一要求）。

不满足时维持现状错误码：mask 关键帧、双 mask、不可逆矩阵、效果关键帧、透明静帧、无法判定的静帧、转场窗口、尺寸不符继续 UNSUPPORTED_EDIT_TECHNIQUE；blob 缺失 REF_NOT_FOUND；role 不符 RESOURCE_ROLE_MISMATCH；损坏 / 非灰度 mask MASK_MEDIA_UNSUPPORTED。

### 3.2 文档层

- 新文件 packages/studio_document/lib/s5_clip_mask_transform_effects.dart（纯 Dart、Web-safe：只依赖 dart:typed_data、studio_contracts、effect_registry.dart、s5_clip_mask_transform.dart、s5_clip_mask_effects.dart、s5_video_track_stack.dart）。
- final class ClipMaskTransformEffectsSpec { String blobHash; bool invert; List<double> transform; }。
- ClipMaskTransformEffectsSpec? clipMaskTransformWithSameClipEffectsSpec(project, clipId)：无 mask / mask 禁用 / transform 恒等 → null；mask 校验与 s5_clip_mask_transform.dart:67–120 相同；同片段效果只要求静态（与 s5_clip_mask_effects.dart:111–117 相同），允许非恒等；blob 缺失 REF_NOT_FOUND，role 不符 RESOURCE_ROLE_MISMATCH。
- 修改 packages/studio_document/lib/s5_clip_mask.dart isSkippableClipMask：在 :166 返回 false 之前，若 clipMaskTransformWithSameClipEffectsSpec 返回非 null 且 clipMaskSameClipEffectsActive 为 true，则返回 true；REF_NOT_FOUND / RESOURCE_ROLE_MISMATCH 原样传播。clipMaskSpec、clipMaskWithSameClipEffectsSpec、clipMaskTransformSpec 不改。
- packages/studio_document/lib/studio_document.dart 导出新文件。

### 3.3 像素层：G34 重采样增加 maskTransform

- 修改 packages/studio_document/lib/s5_clip_mask_effects.dart resampleMaskedSourceWithEffects（:177–401）：新增可选参数 List<num>? maskTransform（默认 null）。
- maskTransform == null：代码路径与现状完全相同，G34 / G35 逐字节不变。
- maskTransform != null：要求长度 6、元素有限、|det| > 1e-12，否则 _refuse()；maskAt(px, py) 改为 clipMaskCoverageAt(maskGray, maskWidth, maskHeight, maskTransform, invert, px, py)（s5_clip_mask_transform.dart:172–203）。几何与颜色均恒等的快速分支（:270–290）在 maskTransform 非恒等时不走逐像素取值，改用同一 clipMaskCoverageAt；其余插值、crop 覆盖率、colorBasic、FP32 BT.709 编码、layerCoverage / 黑底口径全部不变。
- 坐标顺序：mask.transform 在源坐标求覆盖率，crop 在源坐标，transform2d 把源映射到输出，colorBasic 最后。

### 3.4 SDK 接入点 packages/studio_sdk/lib/studio_sdk.dart

- _applyClipMaskIfAny（:1674）非转场分支：在 :1720 G36 分支处，若 clipMaskTransformSpec 抛 UNSUPPORTED_EDIT_TECHNIQUE，则尝试 G38 查询；G38 查询返回非 null 且 clipMaskSameClipEffectsActive 为 true → 转入新私有方法 _applyTransformedClipMaskWithEffectsIfAny；否则重新抛出原错误。其他错误码原样传播。这样 G36 成功路径不增加任何判断结果变化。
- _applyTransformedClipMaskWithEffectsIfAny：以 G34 _applyClipMaskWithEffectsIfAny（:1873–1978）为模板：图片资产非不透明 → UNSUPPORTED_EDIT_TECHNIQUE（**不进入 G35 透明静帧分支** :1903–1915，G38 v1 排除透明静帧）；mask 尺寸 ≠ 帧尺寸 → 拒绝；previewAssetSource(..., layerCoverage: true) 取预效果源帧，尺寸不符 → 拒绝；调用 resampleMaskedSourceWithEffects(..., maskTransform: spec.transform)；!layerCoverage 时沿用 G34 :1954–1968 的 RGBA → YUV420P → RGBA 往返；保留 pts / startPts / timeBase / packetsRead。
- _applyStillAlphaIfAny（:1396）与 _applyStillAlphaMaskIfAny（:1581）：图片路径中静帧谓词因 clipMaskSpec 抛 UNSUPPORTED_EDIT_TECHNIQUE 时，若非转场且 G38 查询准入并有效果活跃，则放行（_applyStillAlphaMaskIfAny 返回原帧），让帧到达 _applyClipMaskIfAny；透明静帧随后在 G38 分支被拒绝。其他错误照旧传播。
- 转场分支 :1690–1716 不改。

### 3.5 退化与一致性保证

- maskTransform 为 null → G34 / G35 逐字节不变；
- 同片段效果全部恒等或缺省 → 不进入 G38，G36 逐字节不变；
- mask transform 恒等 → 不进入 G38，G26 / G34 逐字节不变；
- 全 255 mask + 非恒等 mask.transform（invert false）+ 效果 → 与「无 mask + 同效果」的 native 输出一致（G34 S6 不变量的推广；mask 映射未覆盖的源区域除外）；
- 整数平移且 mask 为 0/255：结果等于把 mask 平移相同像素（越界补 0）后的 G34 输出，逐字节相同；
- 节目音频不受影响。

### 3.6 仍未解决的缺口（本刀不做）

- 透明静帧 + 非恒等 mask.transform（无论同片段效果是否恒等）；
- 非恒等 mask.transform 位于转场窗口内（含叠加非恒等效果）；
- 效果关键帧 + mask；mask 关键帧（含 transform 关键帧）；
- mask 尺寸 ≠ 源帧尺寸；
- 单轨实时播放（不经过共享采样路径）。

### 3.7 错误码

不新增错误码。

### 3.8 既有测试迁移审计（需四方明确确认）

在 0f315f27 上检索 packages/ 下所有 *test.dart 中非恒等 mask transform 的 6 元数组字面量（排除恒等 [1, 0, 0, 1, 0, 0]），并检索「mask transform」字样。

**需要迁移（3 处，共 6 条断言）**：

| # | 文件 | 测试 | 行号 | 现状 | G38 迁移方式 |
| --- | --- | --- | --- | --- | --- |
| 1 | packages/studio_document/test/preview_export_consistency/g34_clip_mask_effects_20261219_test.dart | D3: 'invalid mask, keyframed effects, missing blob / wrong role keep refusal and error codes'（:287） | 夹具 :306–309（非恒等 crop + mask transform [1, 0, 0, 1, 3, 0]），reason :311；refused() :291–303 断言 clipMaskWithSameClipEffectsSpec 抛错、isSkippableClipMask 为 false、admittedClipEffects 抛错 | 拒绝 | 仅该项：clipMaskWithSameClipEffectsSpec 仍拒绝（不变）；isSkippableClipMask 改为 true；admittedClipEffects 改为不抛错；G38 查询返回 spec。D3 其余项（mask 关键帧、双 mask、blob、role、效果关键帧）不变 |
| 2 | packages/studio_document/test/preview_export_consistency/g36_clip_mask_transform_20261219_test.dart | D5: 'out-of-subset stays refused with unchanged error codes'（:316） | :346–356，_withEffect（:125–127）给 crop / transform2d / colorBasic 各加 mask transform [1, 0, 0, 1, 4, 0]；:352 clipMaskTransformSpec 拒绝；:354 admittedClipEffects 拒绝 | 拒绝 | 仅 :354–355 admittedClipEffects 改为不抛错（并断言 isSkippableClipMask 为 true）；:352–353 clipMaskTransformSpec 仍拒绝，保持不变 |
| 3 | packages/studio_sdk/test/preview_export_consistency/g36_clip_mask_transform_preview_export_20261219_test.dart | S7: 'fail-closed boundaries and regressions'（:829） | :854–855 s7-crop、:856–857 s7-scale、:858–859 s7-exposure（mask transform [1, 0, 0, 1, 4, 0] + 非恒等效果），refused() :832–836 断言两侧 UNSUPPORTED_EDIT_TECHNIQUE | 两侧拒绝 | 三项改为两侧成功且预览 == 导出逐字节；并各与「同 mask 平移后的 G34 输出」对照（整数平移时逐字节相同）。S7 其余项（不可逆、mask 关键帧、尺寸、叠化、损坏 mask、G26 回归）不变 |

**不受影响（继续断言拒绝或与本刀无关）**：

| 文件 | 测试 | 行号 | 原因 |
| --- | --- | --- | --- |
| packages/studio_sdk/test/preview_export_consistency/g35_still_alpha_mask_effects_preview_export_20261219_test.dart | S7 | :895–902，透明静帧 + mask transform [1, 0, 0, 1, 4, 0] + crop，:901–902 断言两侧非 NO_ERROR 且同码 | 透明静帧，G38 v1 排除；准入放行后由 G38 SDK 分支拒绝透明静帧，断言仍成立 |
| packages/studio_sdk/test/preview_export_consistency/g32_clip_mask_nondissolve_transitions_preview_export_20261219_test.dart | S8 | :764–780，转场窗口内 mask transform [2, 0, 0, 1, 0, 0] | 转场窗口，G38 不改转场分支 |
| packages/studio_sdk/test/preview_export_consistency/g36_clip_mask_transform_preview_export_20261219_test.dart | S5 / S7 | :781–783 透明静帧；:863–869 叠化窗口内非恒等 transform | 透明静帧 / 转场，保持拒绝 |
| packages/studio_document/test/preview_export_consistency/g26_clip_mask_20261219_test.dart | D2 | :138–139 'non-identity transform'（G36 已迁移） | 无同片段效果，属 G36 |
| packages/studio_sdk/test/preview_export_consistency/g26_clip_mask_preview_export_20261219_test.dart | S6 | :630–638（G36 已迁移） | 无同片段效果，属 G36 |

**冻结判定**：在 0f315f27 上 rg 在 docs/implementation/ 下检索 'mask.transform'、'mask transform'、'maskTransform' 均 0 命中；docs/implementation/ 下没有任何文件提及 clipMask / clip mask / clip_mask（DOCS_IMPL_0_HITS）。上述需迁移测试均为本线自有非冻结测试。

**审计结论**：需迁移 **3 处**（G34 文档层 D3 一项、G36 文档层 D5 admittedClipEffects 断言、G36 SDK S7 三项）。若编码回归发现其他锁定用例，先停下并在 R2 列出后再送审。

### 3.9 文件冲突核对

- G37 编码 99535d02（未合入）改 studio_sdk.dart 的 _applyClipMaskIfAny 转场分支；G38 改非转场分支与静帧放行。studio_sdk.dart 同文件有交集，合并时按符号核对，并以届时最新主线重新定位行号。
- 其他并行线（XD10、美术 UI）不涉及 studio_document 的 mask 文件与 studio_sdk.dart 采样路径，零交集。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. 新增 packages/studio_document/lib/s5_clip_mask_transform_effects.dart（§3.2），并在 studio_document.dart 导出。
2. 修改 packages/studio_document/lib/s5_clip_mask.dart：isSkippableClipMask 增加 G38 准入分支（§3.2）。
3. 修改 packages/studio_document/lib/s5_clip_mask_effects.dart：resampleMaskedSourceWithEffects 增加可选 maskTransform（§3.3）。
4. 修改 packages/studio_sdk/lib/studio_sdk.dart：_applyClipMaskIfAny 接入、新增 _applyTransformedClipMaskWithEffectsIfAny、静帧路径放行（§3.4）。
5. 新增文档层测试 packages/studio_document/test/preview_export_consistency/g38_mask_transform_effects_20261219_test.dart（D1–D6）。
6. 新增 SDK 端到端测试 packages/studio_sdk/test/preview_export_consistency/g38_mask_transform_effects_preview_export_20261219_test.dart（S1–S8）。
7. 迁移（§3.8）3 处。
8. 本文档追加 R2 编码与验证记录。

**零改动**：clipMaskSpec、clipMaskWithSameClipEffectsSpec、clipMaskTransformSpec、s5_clip_mask_transform.dart、s5_still_image_alpha.dart、s5_still_alpha_effects.dart、解码器、packages/studio_editor_ui/、packages/studio_peer_ui/、packages/studio_peer_io/、apps/、native/、音频域（I-023 / V-024 / I-060 / I-009 / SetAudioTrackState / syncLock）、字幕导出域（零烧录 / CaptionStore）、schemas/project.schema.json 与 SQLite user_version = 9、LICENSE.core、remainingAcceptance、docs/implementation/、冻结测试。studio_document 保持纯 Dart Web-safe。

---

## 5. TDD 测试矩阵

### 5.1 文档层 D1–D6

| 编号 | 断言 |
| --- | --- |
| D1 | 非恒等可逆 mask.transform + 非恒等 crop / transform2d / colorBasic（各单独及三者同时）：G38 查询返回 spec（blobHash、invert、矩阵）；isSkippableClipMask 为 true；admittedClipEffects 不抛错；clipMaskSpec、clipMaskWithSameClipEffectsSpec、clipMaskTransformSpec 仍抛 UNSUPPORTED_EDIT_TECHNIQUE |
| D2 | 退化：mask.transform 恒等 → G38 查询返回 null；同片段效果全部恒等或缺省 → G38 查询可返回 spec，但 isSkippableClipMask 仍由 G36 分支决定；resampleMaskedSourceWithEffects 在 maskTransform 为 null 时与现状逐字节相同；maskTransform 为 [1, 0, 0, 1, 0, 0] 时与 G34 输出逐字节相同（含 invert） |
| D3 | 整数平移 [1, 0, 0, 1, 4, 0] + crop left 0.25 / scale 0.5：结果等于把 0/255 halfMask 向 +x 平移 4 像素（越界补 0）后的 G34 resampleMaskedSourceWithEffects 输出，逐字节相同 |
| D4 | 缩放、旋转 30°、错切 mask.transform + transform2d 旋转 / 平移：覆盖率边界位置与「mask.transform 逆映射 → 源坐标 → transform2d 逆映射」手算一致；invert 语义正确 |
| D5 | 继续拒绝：不可逆矩阵、非 6 元、非有限值、mask 关键帧、双 mask、效果关键帧 → UNSUPPORTED_EDIT_TECHNIQUE；blob 缺失 REF_NOT_FOUND；role 不符 RESOURCE_ROLE_MISMATCH |
| D6 | 缓冲 / mask 尺寸不符 → UNSUPPORTED_EDIT_TECHNIQUE；覆盖率口径与黑底口径分别符合 G34 公式 |

### 5.2 SDK 端到端 S1–S8（预览 = 时间线合成帧，导出 = 真实 exportVideo preEncoderRgbaDiagnostic，--concurrency=1）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨黑底视频 + halfMask + mask.transform [1, 0, 0, 1, 4, 0] + crop left 0.25：两侧成功，预览 == 导出逐字节；等于平移后 mask 的 G34 输出 |
| S2 | 视频 + mask.transform 缩放 [2, 0, 0, 2, 0, 0] / [0.5, 0, 0, 0.5, 0, 0] + colorBasic exposure +1：两侧成功且一致 |
| S3 | 视频 + mask.transform 旋转 30° + 平移 + transform2d scale 0.5 / 旋转：两侧成功且一致；斜边双线性过渡 |
| S4 | 视频 + 三者同时非恒等（crop + colorBasic + transform2d）+ 非恒等 mask.transform：两侧成功且一致；不透明静帧同样两侧成功且一致 |
| S5 | invert = true + 非恒等 mask.transform + 非恒等效果：两侧成功且一致；灰度渐变 mask（无独立 feather 参数，schema 的 mask 参数键只有 blobHash / transform / invert，多余键如 feather 仍拒绝）覆盖软边 |
| S6 | 多轨 PiP 上层视频 + 非恒等 mask.transform + 非恒等效果 + opacity 0.5：两侧成功且一致，opacity 只施加一次，覆盖率口径正确透出下层 |
| S7 | 边界 fail-closed 与回归：透明静帧 + 非恒等 mask.transform + 非恒等效果两侧维持拒绝（G35 S7 不变）；透明静帧 + 非恒等 mask.transform 维持拒绝（G36 S5 不变）；转场窗口内非恒等 mask.transform（含 + 效果）维持拒绝（G32 S8 不变）；效果关键帧、mask 关键帧、不可逆矩阵、mask 尺寸不符两侧维持拒绝；损坏 mask 两侧同码；G26 / G34 / G35 / G36 回归逐字节等于基线；§3.8 三处迁移后通过 |
| S8 | 节目音频 PCM：同一工程带 / 不带「非恒等 mask.transform + 非恒等效果」时 captureExportProgramPcm 逐字节不变（沿用 G34 S9 布局） |

回归：packages/studio_document/test/preview_export_consistency/ 全量，以及 studio_sdk 的 G26 / G30 / G32 / G34 / G35 / G36 相关文件（--concurrency=1 --timeout 2x）；dart analyze 对修改与新增文件 0 新增 issue。

---

## 6. 全局红线与静态门禁

- 纯 Dart；新增与修改的 studio_document 文件静态扫描 dart:io / dart:ffi / package:flutter 的 import/export 0 命中（WEB_SAFE_IMPORT_0_HITS）。
- docs/implementation/ 下本刀相关检索 0 命中（DOCS_IMPL_0_HITS）；零冻结测试改动。
- dart analyze 0 新增 issue。
- 零 C++ / FFI / UI；不改 schemas/project.schema.json、SQLite user_version = 9、docs/implementation/、冻结测试、remainingAcceptance、LICENSE.core。
- 字幕零烧录：不改字幕路径。
- 仅云端 Linux CPU 本地口径；不宣称预览与导出整体一致，不宣称真机或商店发行验收。

## 7. 自审清单

- [x] 已在 0f315f27 实码确认拒绝点（s5_clip_mask_transform.dart:139、s5_clip_mask_effects.dart:93–95、isSkippableClipMask :164–166、effect_registry.dart:209/:219），并用文档层与 SDK 探针实测两侧 UNSUPPORTED_EDIT_TECHNIQUE 及抛出位置。
- [x] 已确认 G34、G36 已合入，本刀是二者的组合缺口。
- [x] 与 G35 / G37 零重叠：排除透明静帧与转场窗口。
- [x] 坐标顺序明确：mask.transform → 源坐标覆盖率 → crop → transform2d → colorBasic，复用 G34 重采样与 G36 逆映射双线性。
- [x] 不放宽 clipMaskSpec / clipMaskWithSameClipEffectsSpec / clipMaskTransformSpec。
- [x] §3.8 审计完成：需迁移 3 处；G35 S7、G32 S8 继续拒绝；docs/implementation/ 0 命中。
- [x] 本提交只有本文件，未推送。

## 8. 修改记录

- R1（2026-12-19 Asia/Shanghai）：初稿。基于 0f315f27 选定「非恒等 mask.transform + 同片段非恒等静态 crop / colorBasic / transform2d（非转场，视频 / 不透明静帧）」，推荐方案 A（新增 G38 文档层查询 + G34 重采样增加可选 maskTransform，用 G36 clipMaskCoverageAt 取源坐标覆盖率），列出 §3.8 三处迁移。现状由 0f315f27 实码与本机探针确认；探针为临时文件，运行后已删除。
- R2（2026-12-19 Asia/Shanghai）：TDD 编码落地（基于主线 3bb10d50）。按方案 A 新增 `packages/studio_document/lib/s5_clip_mask_transform_effects.dart`（导出 `ClipMaskTransformEffectsSpec` 与 `clipMaskTransformWithSameClipEffectsSpec`）、扩展 `isSkippableClipMask` / `resampleMaskedSourceWithEffects(maskTransform:)` 与 `studio_sdk.dart` 单轨/多轨/不透明静帧路径（转场分支与透明静帧分支保持 fail-closed）。补充第 4 处非冻结 §3.8 迁移：`packages/studio_document/test/preview_export_consistency/g37_transition_clip_mask_effects_20261219_test.dart` D4 `nt` 用例（因 G37 在本规划基线 `0f315f27` 之后合入，该行与下一行 `nt2` 相同改为 `admissionRefused: false`，同时保持 `clipMaskWithSameClipEffectsSpec` 与 SDK 转场窗口继续拒绝，且 `docs/implementation/` 0 命中）。文档层全量 `packages/studio_document/test/preview_export_consistency/` 494/494 全绿，SDK 端到端 G38 S1–S8（8/8）及 G26/G30/G32/G34/G35/G36/G37 回归共 67/67 全绿，`WEB_SAFE_IMPORT_0_HITS`、`DOCS_IMPL_0_HITS`、`dart analyze` 0 新增 issue。
