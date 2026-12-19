# PEC G34 纯文档规划：G26 片段 mask 与同片段非恒等 crop / colorBasic / transform2d 组合，在时间线预览与真实 encodeS1 导出中一致生效（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待四方审阅齐 4/4 后，基于 PEC G33 合入后的最新主线进入 TDD 编码）。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**a0dd4e26**。规划工作区 /workspace/studio-pec-g34-plan-20261219，分支 jiujiu/pec-g34-plan-20261219，remote.origin.pushurl = DISABLED。下文行号以 a0dd4e26 为准；主线现为 af3285f9（已合入 UI Batch 31 4ac4624a、PEC G32 920cfd52），s5_clip_mask.dart:1–288 在 af3285f9 上逐行不变（G32 只在文件末尾追加），studio_sdk.dart 中 _applyClipMaskIfAny 的行号在 G32 后整体后移约 0–9 行。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理「视频片段或不透明静帧 + G26 准入 mask + 同片段采样时刻非恒等的静态 crop / colorBasic / transform2d（不在转场窗口）」这一组合。该组合在 a0dd4e26 上预览与导出**两侧都以 UNSUPPORTED_EDIT_TECHNIQUE 拒绝**，所以它是「两侧一致地不可用」的功能缺口，不是两侧像素分歧。透明静帧 + mask + 非恒等效果依赖 G33 的静帧 alpha 重采样，**明确不在 G34 范围，继续 fail-closed**。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 1. 现状与代码证据

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 说明 |
| --- | --- | --- |
| G26 | 片段 mask，前提是同片段 crop / transform2d / colorBasic 缺失、禁用或恒等且静态 | 已合入 |
| G27 / G29 / G31 | 静帧自身 alpha（各 PNG 子集），无效果、无 mask | 已合入 |
| G28 | 透明静帧 + G26 准入 mask（无效果） | 已合入 |
| G30 / G32 | 叠化 / 非叠化转场窗口内的 G26 mask | 已合入（G32 = 920cfd52） |
| — | mask + 恒等 crop | 探针 C1h：成功，hash 623aa0a4e576，与 G28 基线 s5-g26（视频 mask only）相同 |
| — | 不带 mask 的 crop / colorBasic / transform2d | native 已实现，预览与导出一致 |
| G33（规划 815878c3，4/4 通过，待编码） | 透明静帧 + 非恒等效果保留自身 alpha | 不含 mask |

### 1.2 拒绝点（a0dd4e26 实码）

| 位置 | 现状 |
| --- | --- |
| packages/studio_document/lib/s5_clip_mask.dart:99–115 | clipMaskSpec 遍历同片段 crop / transform2d / colorBasic：:108 有效果关键帧即 _refuse()；:110–114 参数非恒等即 _refuse()（UNSUPPORTED_EDIT_TECHNIQUE）。注释 :99–100 写明原因：「mask applies in source coordinates before them」，即 mask 定义在**效果之前的源坐标**。 |
| 同文件 :124–149 isSkippableClipMask | :145 调用 clipMaskSpec；:146–147 捕获 UNSUPPORTED_EDIT_TECHNIQUE 返回 false。 |
| packages/studio_document/lib/effect_registry.dart:209–219 admittedClipEffects | :209 不可跳过的 mask 落到 :210–219，因 mask 不在 visualEffectOrder 而抛 UNSUPPORTED_EDIT_TECHNIQUE。这是预览与导出共同的准入拒绝点。 |
| packages/studio_sdk/lib/studio_sdk.dart:1551–1622 _applyClipMaskIfAny | :1568–1569 转场窗口检查两腿 clipMaskSpec；:1586 非转场取 clipMaskSpec。clipMaskSpec 若抛错，两侧同样失败。 |
| 同文件 :1936–1970 共享采样路径 | previewAssetSource（native，已施加该片段的 crop / transform2d / colorBasic / opacity）→ _applyStillAlphaIfAny → _applyClipMaskIfAny。G26 mask 在 native 效果**之后**、按输出坐标逐像素相乘；只因同片段效果恒等，输出坐标才等于源坐标。 |
| native/studio_media/src/studio_media.cpp:454–643 render_opacity_frame | native 不知道 mask。:480 恒等且 opacity 65536 且非 coverage 时走 YUV 直通；否则转 RGBA（:499–516）。:536–577 为 raster（crop / colorBasic）分支；:578–636 为仅 transform2d 分支（coverage 层 :596–614，黑底 :615–631）。 |

**结论**：要把「源坐标 mask」与非恒等效果组合，不能在效果之后的输出帧上按输出坐标乘 mask（那会让 mask 固定在画面上而不跟随 crop / 位移 / 缩放 / 旋转）；必须先在源坐标施加 mask，再按 native 同一数学施加效果。

### 1.3 定向探针（a0dd4e26，云端 Linux CPU，3 次运行共 19 例；临时测试文件已删除，不入库）

预览 = S1ProgramCompositor 时间线合成帧；导出 = 真实 exportVideo 的 preEncoderRgbaDiagnostic。画布 128×72，mask 为左半 0 / 右半 255 的 8 位灰度 PNG。

| 用例 | 预览 / 导出 | 判定 |
| --- | --- | --- |
| C1a 视频 + mask only | 成功，两侧一致 | 已正确（G26） |
| C1b 视频 + mask + crop left 0.25 | UNSUPPORTED_EDIT_TECHNIQUE / 同码 | **缺口** |
| C1c 视频 + mask + colorBasic exposure +1 | UNSUPPORTED_EDIT_TECHNIQUE / 同码 | **缺口** |
| C1d 视频 + mask + transform2d scale 0.5 | UNSUPPORTED_EDIT_TECHNIQUE / 同码 | **缺口** |
| C1e 视频 + crop left 0.25（无 mask） | 成功，两侧一致 | 参照 |
| C1f 不透明静帧 + mask + crop left 0.25 | UNSUPPORTED_EDIT_TECHNIQUE / 同码（第 2 次运行为夹具 BUILD_ERROR STORE_INTEGRITY，第 3 次复跑得到同码拒绝） | **缺口** |
| C1g 透明静帧 + mask + crop left 0.25 | UNSUPPORTED_EDIT_TECHNIQUE / 同码 | 依赖 G33，**不在 G34 范围**，保持拒绝 |
| C1h 视频 + mask + 恒等 crop | 成功，两侧一致，hash 623aa0a4e576（= mask only） | 已正确 |
| C1i 视频 + mask + crop 0.25 + exposure +1 | UNSUPPORTED_EDIT_TECHNIQUE / 同码 | **缺口** |
| C1j 不透明静帧 + mask only | 成功，两侧一致，hash 41b5de3bfd47 | 参照 |
| C2a–C2f 透明静帧尺寸 ≠ 画布（64×36、64×64、256×144，含灰度+alpha） | 成功，两侧逐字节一致，alpha 保留 | 候选 2 **不是缺口** |
| C3a 静帧 64×36 + 同尺寸 mask | 成功，两侧一致 | 参照 |
| C3b 静帧 64×36 + 128×72 mask；C3c 视频 + 64×36 mask | UNSUPPORTED_EDIT_TECHNIQUE / 同码 | mask 尺寸 ≠ 帧尺寸，有意拒绝，保持 |

### 1.4 既有测试影响（§3.8 审计）

| 测试 | 位置 | 现状断言 | G34 影响 |
| --- | --- | --- | --- |
| G26 文档层 D3 | packages/studio_document/test/preview_export_consistency/g26_clip_mask_20261219_test.dart:170–191；:173–175 分别设 crop left 0.1、scaleX 0.5、exposureStops 1；:179–180 断言 clipMaskSpec 抛 UNSUPPORTED_EDIT_TECHNIQUE | 锁定 clipMaskSpec 拒绝 | **不受影响**：方案 A 不改 clipMaskSpec，新增独立查询函数 |
| G28 文档层 D7 | packages/studio_document/test/preview_export_consistency/g28_still_alpha_clip_mask_20261219_test.dart:395–407；:398–400 三种效果；:404–405 断言 clipMaskSpec 抛 UNSUPPORTED_EDIT_TECHNIQUE | 同上（静帧） | **不受影响**，同上；且透明静帧继续拒绝 |
| G28 文档层 D2 | 同文件 :122–169 | 采样 transform2d / crop / colorBasic 时 stillImageAlphaMaskEligible 为 false | 不受影响：不改 s5_still_image_alpha.dart |
| G28 SDK S6 crop | packages/studio_sdk/test/preview_export_consistency/g28_still_alpha_clip_mask_preview_export_20261219_test.dart:885–908；:907–908 断言两侧 UNSUPPORTED_EDIT_TECHNIQUE | 透明静帧（halfAlpha，左半 alpha 0）+ mask + crop left 0.1 | **不受影响**：透明静帧不在 G34 范围，继续拒绝 |
| G26 SDK S5 / S7 | packages/studio_sdk/test/preview_export_consistency/g26_clip_mask_preview_export_20261219_test.dart:598、:742 | PiP 上层片段 scale 0.5，mask 在另一片段或无 mask | 不受影响 |
| G26 SDK S6 transform | 同文件，S6 'transform' 用例 | 非恒等的是 **mask 自身 transform** 参数 | 不受影响：mask transform 非恒等继续拒绝 |
| G30 / G32 SDK PiP 辅助函数 | g30_clip_mask_dissolve_preview_export_20261219_test.dart:460；g32_clip_mask_nondissolve_transitions_preview_export_20261219_test.dart:405（af3285f9） | 上层片段 scale 0.5，用于 PiP 布局 | 不受影响 |

**审计结论**：没有任何既有测试在 SDK 端到端层锁定「视频或不透明静帧 + mask + 非恒等效果」的拒绝；锁定 clipMaskSpec 拒绝的两处文档层测试（G26 D3、G28 D7）因 clipMaskSpec 不变而继续成立。**§3.8 迁移清单为空（0 处）**，无需四方确认迁移；若编码阶段全量回归发现其他锁定用例，先停下并在 R2 列出后再送审。

**冻结判定**：在 a0dd4e26 与 af3285f9 上，rg / git grep 在 docs/implementation/ 下检索 g26_clip_mask、g28_still、g30_clip_mask、g32_clip_mask、s5_clip_mask、clip_mask 均 0 命中，上述均为本线自有的非冻结测试。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| **A** | 纯 Dart：对子集内片段，额外用 previewAssetSource 以 layerCoverage: true、去掉 transform2d / rasterEffects / opacity 采一次**效果前源帧**（coverage 口径），在源坐标把 mask 覆盖率写入 alpha，再用与 native render_opacity_frame 逐式一致的逆变换、双线性、crop 覆盖率、colorBasic 公式重采样，mask 覆盖率计入权重 | 预览与导出共用同一路径，天然一致；mask 全 255 时退化为 native 输出，可逐字节对照；零 C++；clipMaskSpec 语义不变，既有测试不迁移 | 每个命中帧多一次 native 采样；需要逐式对齐 native 浮点与舍入 | **推荐** |
| B | 在效果后的输出帧上按输出坐标乘 mask | 实现简单 | 违背 s5_clip_mask.dart:99–100 的源坐标语义，crop / 位移后 mask 不跟随内容 | 否决 |
| C | 修改 native，在 render_opacity_frame 内接收 mask | 一次采样 | 触及 C++ / FFI 与各平台 native 重建，违反零 C++ 红线 | 否决 |
| D | 放宽 clipMaskSpec 本身 | 少一个函数 | 破坏 G26 D3、G28 D7 断言，且 clipMaskSpec 被静帧 alpha 谓词复用 | 否决 |

---

## 3. 技术规格（方案 A）

### 3.1 准入子集（G34 v1）

同时满足：
1. point.secondary == null（不在任何转场窗口）；
2. 片段有且仅有一个合法的 clip mask，mask 自身参数合法（pluginVersion、owner、transform 恒等、无关键帧、无 extensions），blob 存在且 role 为 mask；
3. 同片段至少一个启用的 crop / transform2d / colorBasic 参数非恒等；这些效果**均无关键帧**（有关键帧维持拒绝）；
4. 采样片段为视频资产，或不透明静帧：图片资产须 decodeStillAlphaPng 返回非 null 且 hasTransparency == false，或属于颜色类型 0 / 2 且无 tRNS 的 PNG（native 不透明路径）；decodeStillAlphaPng 返回 hasTransparency == true 的透明静帧、以及无法判定的其他图片格式，继续 UNSUPPORTED_EDIT_TECHNIQUE；
5. mask 尺寸等于采样帧尺寸（否则维持既有拒绝）。

采样时刻效果全部恒等时走既有 G26 路径，逐字节不变。

### 3.2 文档层

- 新文件 packages/studio_document/lib/s5_clip_mask_effects.dart（纯 Dart、Web-safe：只依赖 dart:typed_data、studio_contracts、effect_registry.dart、s5_clip_mask.dart、s5_video_track_stack.dart）。
- ClipMaskSpec? clipMaskWithSameClipEffectsSpec(project, clipId)：执行与 clipMaskSpec 相同的 mask 自身校验，但跳过 :99–115 中「参数非恒等」一项；效果含关键帧仍拒绝。返回 null 表示无 mask 或 mask 禁用。
- bool clipMaskSameClipEffectsActive(project, clipId)：同片段启用的 crop / transform2d / colorBasic 中存在非恒等静态参数。
- Uint8List resampleMaskedSourceWithEffects({sourceRgba, maskGray, maskWidth, maskHeight, invert, width, height, transform2d, rasterEffects, opacityQ16, layerCoverage})：实现 §3.3–3.4。
- s5_clip_mask.dart 仅改 isSkippableClipMask（:124–149）：clipMaskSpec 抛 UNSUPPORTED_EDIT_TECHNIQUE 时，若 clipMaskWithSameClipEffectsSpec 成功返回非 null，则视为可跳过，使 admittedClipEffects 放行；其余情况不变。clipMaskSpec 本身不改。

### 3.3 源帧获取（SDK）

对命中子集的采样点，调用 previewAssetSource(point.assetId, point.sourceTime, assetDocument, layerCoverage: true)，不传 opacityQ16 / transform2d / rasterEffects / secondary。native :480 的 YUV 直通条件因 layer_rgba_out 非空而不成立，走 :499–516 的 RGBA 转换；此时未变换且 raster 恒等，:583–586 原样输出直通 RGB、alpha 255。这正是效果路径 :532 所用的 input，因此源像素与 native 施加效果前的输入一致。静帧尺寸 ≠ 画布时该帧已由 native 按比例适配并填充到画布（fit_yuv420p_into_canvas），mask 也按画布尺寸校验，坐标一致。

### 3.4 重采样数学（对齐 native，mask 覆盖率计入权重）

记 W、H 为帧尺寸；参数缺省恒等。顺序与 visualEffectOrder（crop → transform2d → colorBasic → opacity）一致，mask 在 crop 之前作用于源坐标。

1. 源 mask 覆盖率：m(px,py) = invert ? 1 − g/255 : g/255（与 s5_clip_mask.dart _coverage 相同）。
2. 逆变换（native :527、:533–535、:547–549）：ax = anchorX·W，ay = anchorY·H，θ = (rotationDeg mod 360)·π/180；dx = x+0.5 − translateX − ax，dy = y+0.5 − translateY − ay；transform2d 矩阵非恒等时 u = (cosθ·dx + sinθ·dy)/scaleX + ax − 0.5，v = (−sinθ·dx + cosθ·dy)/scaleY + ay − 0.5；否则 u = x，v = y。
3. crop 覆盖率（native :538–543）：cropCov(px,py) = 0 若 px,py 在源外；否则 [px,px+1] 与 [left·W, right·W] 的重叠长度 × 纵向同理。无 crop 时源内为 1。
4. 若 u > −1 且 v > −1 且 u < W 且 v < H：ix = floor(u)，iy = floor(v)，对 4 邻域：w = cropCov(px,py) · m(px,py) · 双线性权重；alphaAcc += w；rgbAcc[c] += decodeBt709(源[c]) · w。与 native 相比唯一差别是多乘 m(px,py)；m ≡ 1 时逐式相同。
5. alphaAcc > 0 时：straight[c] = rgbAcc[c] / alphaAcc；有 colorBasic 时（native :537、:563–564）e = 2^exposureStops，straight[c] = (straight[c]·e − 0.18)·contrast + 0.18，luma = 0.2126R + 0.7152G + 0.0722B，straight[c] = luma + saturation·(straight[c] − luma)。
6. 覆盖率口径（layerCoverage == true）：RGB = encodeBt709(straight[c])，A = clamp(round(alphaAcc·255), 0, 255)（native :566–567 用 std::lround，半数远离零，与 Dart round 一致）；alphaAcc == 0 时全 0。opacity 由叠轨时施加一次。
7. 黑底口径（layerCoverage == false）：有 crop / colorBasic 时按 native :569：linear[c] = straight[c] · alphaAcc · (opacityQ16/65536)；仅 transform2d 时按 native :611–629 的等价式 linear[c] = (rgbAcc[c]/alphaAcc) · alphaAcc · (opacityQ16/65536)。输出 encodeBt709(linear[c])，alpha 255；alphaAcc == 0 时黑。
8. 仅 colorBasic（几何恒等）时 u = x、v = y，结果等价于「先按 mask 覆盖率得到覆盖，再调色」，符合源坐标语义。

精度：Dart 与 C++ 的 pow / 三角函数 / float 中间量可能有末位差异。编码阶段必须用「mask 全 255 + 同一效果」与「无 mask + 同一效果」的 native 输出逐字节对照；不全等时记录最大通道差，超过 1 则不得宣称完成，并在 R2 说明。

### 3.5 SDK 接入点 packages/studio_sdk/lib/studio_sdk.dart

- _applyClipMaskIfAny（:1551）：在 :1586 调用 clipMaskSpec 之前，若 point.secondary == null 且 clipMaskSameClipEffectsActive 为 true，转入新私有方法 _applyClipMaskWithEffectsIfAny；否则保持原逻辑逐字不变。
- _applyClipMaskWithEffectsIfAny：取 clipMaskWithSameClipEffectsSpec；按 §3.1 第 4 条判定不透明；解码并缓存 mask（复用 _clipMaskCache）；按 §3.3 取源帧；调用 resampleMaskedSourceWithEffects；保留原帧 pts / startPts / timeBase / packetsRead。
- 转场分支（:1567–1585）不改：转场窗口内任一腿 mask + 非恒等效果继续由 clipMaskSpec 拒绝。
- 透明静帧：在 _applyClipMaskWithEffectsIfAny 判定为透明或不可判定时抛 UNSUPPORTED_EDIT_TECHNIQUE，保持现状。
- 子集内损坏的 mask PNG：沿用 decodeMaskGrayPng 既有错误码，两侧同码。

### 3.6 仍未解决的缺口（本刀不做）

透明静帧 + mask + 非恒等效果（等 G33 后另立）；转场窗口内 mask + 非恒等效果；带关键帧的 crop / transform2d / colorBasic + mask；非恒等 mask transform；无法判定透明度的图片格式 + mask + 效果；单轨实时播放。

### 3.7 错误码

不新增错误码。继续拒绝的组合维持 UNSUPPORTED_EDIT_TECHNIQUE；mask blob 缺失 REF_NOT_FOUND；role 不符 RESOURCE_ROLE_MISMATCH；mask 非灰度 MASK_MEDIA_UNSUPPORTED。

### 3.8 既有非冻结测试的迁移

**无（0 处）。** 依据见 §1.4：clipMaskSpec 不改，G26 D3（g26_clip_mask_20261219_test.dart:170–191）与 G28 D7（g28_still_alpha_clip_mask_20261219_test.dart:395–407）继续成立；G28 SDK S6 crop（:885–908）是透明静帧，继续拒绝。

### 3.9 文件冲突核对

- PEC G32 编码 920cfd52（已合入 af3285f9）：s5_clip_mask.dart 末尾追加 composeCoverageLayerOverBlack（:289–324）；studio_sdk.dart 改 _applyClipMaskIfAny 转场分支并新增 _sampleIsolatedTransitionLeg、_composeMaskedNonDissolveLegs；迁移 G30 SDK 测试并新增 G32 测试。G34 对 s5_clip_mask.dart 只改 isSkippableClipMask（:124–149），与 G32 追加区域不相邻；对 studio_sdk.dart 只在 _applyClipMaskIfAny 非转场段（:1586 附近）加入口，与 G32 的转场分支相邻，可能有文本相邻冲突，编码时基于 G33 合入后的主线处理。
- PEC G33 规划 815878c3（4/4 通过）：新增 s5_still_alpha_effects.dart，修改 studio_sdk.dart _applyStillAlphaIfAny（:1396 附近）并新增私有方法，迁移 G27 / G29 / G31 SDK S6，可能在 studio_document.dart 导出表追加一行。G34 新增 s5_clip_mask_effects.dart，与 G33 新文件不同名；studio_document.dart 导出表可能相邻；studio_sdk.dart 修改区域不同（G33 在静帧 alpha 段，G34 在 mask 段）。G33 还迁移 G27 / G29 / G31 测试，G34 不改这些文件。
- **顺序**：G34 编码分支在 G33 合入之后、从届时最新主线开出。
- 美术 UI Batch 31 4ac4624a（已合入）：只涉及 packages/studio_editor_ui/，与 G34 零交集。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. 新增 packages/studio_document/lib/s5_clip_mask_effects.dart（§3.2、§3.4），并在 packages/studio_document/lib/studio_document.dart 导出。
2. 修改 packages/studio_document/lib/s5_clip_mask.dart 的 isSkippableClipMask（§3.2）。
3. 修改 packages/studio_sdk/lib/studio_sdk.dart（§3.5）。
4. 新增文档层测试 packages/studio_document/test/preview_export_consistency/g34_clip_mask_effects_20261219_test.dart（D1–D6）。
5. 新增 SDK 端到端测试 packages/studio_sdk/test/preview_export_consistency/g34_clip_mask_effects_preview_export_20261219_test.dart（S1–S9）。
6. 本文档追加 R2 编码与验证记录。

**零改动**：clipMaskSpec 函数体、s5_still_image_alpha.dart、解码器、native/、packages/studio_editor_ui/、schemas/project.schema.json、SQLite user_version = 9、LICENSE.core、docs/implementation/、remainingAcceptance、冻结测试、音频、字幕（零烧录）、跨端。

---

## 5. TDD 测试矩阵

### 5.1 文档层 D1–D6

| 编号 | 断言 |
| --- | --- |
| D1 | mask + 非恒等 crop / colorBasic / transform2d：clipMaskWithSameClipEffectsSpec 返回 spec，clipMaskSameClipEffectsActive 为 true；isSkippableClipMask 为 true；admittedClipEffects 不再抛错 |
| D2 | clipMaskSpec 对同样输入仍抛 UNSUPPORTED_EDIT_TECHNIQUE（G26 D3 / G28 D7 语义保持） |
| D3 | mask 自身非法（transform 非恒等、关键帧、双 mask）、效果含关键帧、blob 缺失 / role 不符：新函数与 isSkippableClipMask 维持原拒绝或原错误码 |
| D4 | 全 255 mask + scale 0.5 / crop left 0.25 / exposure +1 / 旋转 30°：输出与按 §3.4 去掉 m 的 native 同式手算一致（允许 ±1） |
| D5 | 左半 0 右半 255 mask + crop left 0.25：mask 边界随 crop 移动（源坐标），裁掉区覆盖为 0；+ scale 0.5：mask 边界随缩放移动 |
| D6 | 尺寸不符 → UNSUPPORTED_EDIT_TECHNIQUE；invert 语义正确 |

### 5.2 SDK 端到端 S1–S9（预览 = S1ProgramCompositor 合成帧，导出 = 真实 exportVideo preEncoderRgbaDiagnostic，--concurrency=1）

| 编号 | 断言 |
| --- | --- |
| S1 | 视频 + 左半 0 / 右半 255 mask + crop left 0.25（C1b）：两侧成功，预览 == 导出逐字节；mask 边界位于源坐标经 crop 后的位置 |
| S2 | 视频 + mask + exposure +1（C1c）：两侧成功且一致；未遮罩区 ≈ 无 mask + exposure +1 的输出，遮罩区黑 |
| S3 | 视频 + mask + scale 0.5（C1d）：两侧成功且一致；mask 随缩放，变换外黑 |
| S4 | 视频 + mask + crop 0.25 + exposure +1（C1i），以及三者同时非恒等含旋转 / 位移：两侧成功且一致 |
| S5 | 不透明静帧 + mask + crop / colorBasic / transform2d（C1f 类）：两侧成功且一致 |
| S6 | 不变量：全 255 mask + 各效果 == 无 mask + 同效果，逐字节一致（记录最大通道差，须为 0，否则 ≤1 并说明） |
| S7 | PiP：上层视频 + mask + scale 0.5，遮罩区透出下层；opacity 0.5 只施加一次；invert mask |
| S8 | 边界保持：透明静帧 + mask + crop（C1g、G28 S6）两侧 UNSUPPORTED_EDIT_TECHNIQUE；转场窗口内 mask + 非恒等效果两侧拒绝；效果关键帧 + mask 两侧拒绝；mask 尺寸不符（C3b / C3c）两侧拒绝；mask + 恒等 crop（C1h）与 G26 / G28 / G30 / G32 回归逐字节等于基线 |
| S9 | 节目音频 PCM：同一工程带 / 不带「mask + 效果」时 captureExportProgramPcm 逐字节不变 |

回归：packages/studio_document/test/preview_export_consistency/ 与 packages/studio_sdk/test/preview_export_consistency/ 全量（含 G26–G33）；dart analyze 对修改与新增文件 0 issue。

---

## 6. 全局红线与静态门禁

- 纯 Dart；s5_clip_mask_effects.dart 静态扫描 dart:io / dart:ffi / package:flutter 0 命中。
- 零 C++ / FFI / UI；不改 schemas/project.schema.json、SQLite user_version = 9、docs/implementation/、冻结测试、remainingAcceptance、LICENSE.core。
- 字幕零烧录：不改字幕路径。
- 仅云端 Linux CPU 本地口径；不宣称预览与导出整体一致，不宣称真机或商店发行验收。

## 7. 自审清单

- [x] 已对照 a0dd4e26 实码确认拒绝点（s5_clip_mask.dart:99–115、effect_registry.dart:209–219）与 mask 源坐标语义。
- [x] 已对照 native render_opacity_frame :454–643 写出逐式一致的重采样顺序。
- [x] 依据 3 次运行共 19 例探针：候选 1 为真实缺口；候选 2 不是缺口。
- [x] §3.8 审计完成：迁移 0 处。
- [x] 核对 G32、G33 文件冲突面与编码顺序。
- [x] 临时探针文件已删除，git status 只含本文件。

## 8. 修改记录

- R1（2026-12-19 Asia/Shanghai）：初稿。基于 a0dd4e26 代码读取与 19 例定向探针，推荐方案 A（纯 Dart 源坐标 mask + 与 native 逐式一致的重采样，mask 全 255 时退化为 native 输出），§3.8 迁移清单为空。

- R2（2026-12-19 11:16 Asia/Shanghai）：编码与验证记录。编码基线 **56725be7**（feat/studio-foundation-20261125 HEAD），工作区 /workspace/studio-pec-g34-code-20261219，分支 jiujiu/pec-g34-clip-mask-crop-color-transform-code-20261219，remote.origin.pushurl = DISABLED，未推送。按方案 A 实现，§3.8 既有测试迁移 **0 处**，未改任何既有测试；s5_still_alpha_effects.dart 未改动。
  - 文件（与 §4 清单一致）：新增 packages/studio_document/lib/s5_clip_mask_effects.dart；修改 packages/studio_document/lib/studio_document.dart（导出）、packages/studio_document/lib/s5_clip_mask.dart（isSkippableClipMask）、packages/studio_sdk/lib/studio_sdk.dart（_applyStillAlphaIfAny 放行、_applyClipMaskIfAny 接入、新增 _applyClipMaskWithEffectsIfAny 与 _isOpaqueNoTrnsPng）；新增文档层测试 packages/studio_document/test/preview_export_consistency/g34_clip_mask_effects_20261219_test.dart（D1–D6）；新增 SDK 测试 packages/studio_sdk/test/preview_export_consistency/g34_clip_mask_effects_preview_export_20261219_test.dart（S1–S9）；本文档。
  - TDD：文档层与 SDK 测试先写并确认 RED（函数未定义 / 组合被拒），再实现生产代码至 GREEN。
  - 失败修复：
    - S5：_applyStillAlphaIfAny 内 stillImageAlphaEffectsEligible 调用 clipMaskSpec，对「mask + 非恒等效果」先抛 UNSUPPORTED_EDIT_TECHNIQUE。改为：该错误且不在转场窗口、且 clipMaskSameClipEffectsActive 时，若 clipMaskWithSameClipEffectsSpec 可准入则放行到 _applyClipMaskIfAny；G34 路径对静帧再判定，透明或无法判定不透明的静帧仍拒绝（S8 验证透明静帧 + mask + crop 两侧仍拒绝）。
    - S9：音频夹具与 admittedAudioClipEffects 不兼容导致导出拒绝。改为沿用 G33 S9 布局：带音频片段在下层轨，被编辑片段（不透明静帧）在上层 PiP 轨。
    - S6（crop 最大通道差 1）：Dart 用 float64 做 BT.709 编解码，与 native C++ 的 float32 精度不同。改为 Float32List 查找表与 FP32 编码 _encodeNative 对齐 native，S6 各效果逐字节一致（差 0）。
    - S2（exposure +1，未遮罩区 255 vs 253，差 2）：不是公式错误，而是阶段差异：单轨黑底合成模式下 native render_opacity_frame 输出 YUV420P，preview_pixels 再转回 RGBA，产生往返量化；G34 直接返回 RGBA，少了这一步。修复：非 coverage（黑底合成）模式下对重采样结果做同样的 RGBA → YUV420P → RGBA 往返（convertProgramRgbaToYuv420 + previewProgramYuv420）；coverage 模式 native 直接返回 RGBA，不做往返。S2 未遮罩区与无 mask 参考在 ≤1 容差内一致。
    - 已删除 SDK 测试中的临时调试 print 与未引用的辅助函数。
  - Web 安全：packages/studio_document/lib/ 下新增/修改文件（s5_clip_mask_effects.dart、s5_clip_mask.dart、studio_document.dart）rg "dart:io|dart:ffi|package:flutter" 仅命中 2 处注释文字「Pure Dart, Web-safe: no dart:io / dart:ffi / package:flutter.」，实际 import/export 0 命中。
  - dart analyze：studio_document 3 个 lib 文件 + 2 个 G34 测试文件 **No issues found!**；studio_sdk/lib/studio_sdk.dart 与基线 56725be7 相同的 6 条既有提示（含 731 行既有 !），**0 新增**。
  - 测试（仅限云端 Linux CPU 本机口径，不宣称六端真机或预览导出整体一致）：
    - `dart test packages/studio_document/test/preview_export_consistency/`（仓库根目录运行，因部分既有测试以相对路径读取 fixtures/）：**+470: All tests passed!**
    - `dart test test/preview_export_consistency/g34_clip_mask_effects_20261219_test.dart`（packages/studio_document）：**+6: All tests passed!**
    - `dart test --concurrency=1 --timeout 2x` G34 + G28 + G30 + G32 + G33（packages/studio_sdk，5 个文件）：**+45: All tests passed!**（G34 S1–S9 为 9/9）。
    - studio_sdk 全量 test/preview_export_consistency/ 目录未完成：该目录在 --concurrency=1 下超过 20 分钟，按调度要求停止并终止了后台全量运行；因此本记录不宣称 studio_sdk 全量 PEC 回归通过。
