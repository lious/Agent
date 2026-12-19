# PEC G33 纯文档规划：带 crop / colorBasic / transform2d 的透明静帧，其自身 alpha 在时间线预览与真实 encodeS1 导出中一致保留（2026-12-19 Asia/Shanghai）

> **状态**：编码完成（R2，四方规划审阅及 §3.8 迁移确认已齐 4/4，基于主线 `af3285f9` 按方案 A 完成 TDD 编码与云端 Linux CPU 验证，待四方代码复测）。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**a0dd4e26**（已合入 UI Batch 30 8f7732ff、XD10 Batch 28 a0dd4e26；PEC G32 编码 920cfd52 在审、未合入）。规划工作区 /workspace/studio-pec-g33-plan-20261219，分支 jiujiu/pec-g33-still-alpha-effects-plan-20261219，remote.origin.pushurl = DISABLED。下文行号均以 a0dd4e26 为准。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理「G27 / G29 / G31 子集内的透明静帧，采样时刻带非恒等 crop / colorBasic / transform2d（不含转场、不含 G26 mask）」这一组合。探针显示该组合在 a0dd4e26 上**预览与导出逐字节一致，但两侧都丢失了静帧自身 alpha**（透明区域被当作不透明颜色显示）。因此 G33 不是修复两侧分歧，而是让两侧一致地**正确保留**静帧 alpha。转场窗口内的透明静帧、G26 mask 与非恒等效果的组合、Adam7 隔行、WebP / APNG、奇数尺寸、静帧尺寸 ≠ 画布等仍维持现状。单轨实时播放不经过 _previewTimelineDocument，不在范围。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 1. 现状与代码证据（a0dd4e26 实测读取 + 定向探针）

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 说明 |
| --- | --- | --- |
| G26 | 片段 mask（同片段 crop / transform2d / colorBasic 须缺失、禁用或恒等） | 已合入 |
| G27 | 静帧自身 alpha：8 位非隔行 RGBA / 灰度+alpha PNG，**无** transform2d / crop / colorBasic / 转场 / mask | 已合入；探针 P0 透明左半为 [0,0,0,255] |
| G28 | G27 透明静帧 + G26 准入 mask | 已合入 |
| G29 | 调色板 + tRNS、16 位颜色类型 6 / 4 | 已合入 |
| G31 | 颜色类型 0 / 2 + tRNS 色键 | 已合入 |
| — | 不带静帧 alpha 的 crop / colorBasic / transform2d 本身（视频与不透明静帧） | native 已实现，预览与导出一致（探针 P5 / P6） |
| — | 透明静帧 + G26 mask + 非恒等 crop | 两侧同码拒绝 UNSUPPORTED_EDIT_TECHNIQUE（G28 S6 :885–908；探针 P12 复现），属有意的 fail-closed 边界，**不是**本刀缺口 |

### 1.2 准入门禁现状（为什么带效果的透明静帧走 native）

| 位置 | 现状 |
| --- | --- |
| packages/studio_document/lib/s5_still_image_alpha.dart:24–39 stillImageAlphaEligible | :34 若 transform2d != null、rasterEffects != null 或在转场窗口 → false；:37 有 G26 mask → false。 |
| 同文件 :118–131 stillImageAlphaMaskEligible | :128 同样在 transform2d / rasterEffects / 转场窗口时 → false。 |
| packages/studio_document/lib/effect_registry.dart:278–310 clipTransform2d | :306–308 恒等 transform2d 返回 null（恒等视为旁路）。 |
| 同文件 :694–727 clipRasterEffects | :721–724 恒等 crop / colorBasic 不写入结果；全恒等返回 null。因此「带效果」= 采样时刻**非恒等**。 |
| packages/studio_sdk/lib/studio_sdk.dart:1396–1463 _applyStillAlphaIfAny | :1406 准入不通过时 :1414 转交 _applyStillAlphaMaskIfAny（:1471–1547），后者 :1479 不通过即 :1487 原样返回 native 帧。 |
| 同文件 :1955–1970 | 共享采样路径：previewAssetSource → _applyStillAlphaIfAny → _applyClipMaskIfAny；预览与导出都经过这里。 |

### 1.3 native 为什么丢 alpha

- native/studio_media/src/studio_media.cpp:1721：预览帧先经 ensure_yuv420p_bt709_limited 归一为 YUV420P，静帧的 alpha 平面在进入 render_opacity_frame 前已丢失。
- :536–575：非恒等 crop / colorBasic 分支按 crop 覆盖率与双线性权重累加 alpha（几何覆盖），不含源 alpha；:560–566 在线性光下做曝光、对比度、饱和度。
- :590–614：仅 transform2d 的覆盖率出口，同样只累加几何权重。
- 结论：带非恒等效果时 native 输出把透明静帧当作不透明图处理。

### 1.4 定向探针（a0dd4e26，云端 Linux，临时测试文件已删除，不入库）

夹具：128×72，8 位 RGBA PNG，左半 alpha 0、右半 alpha 255，RGB [230,40,60]；预览 = 时间线静帧合成帧，导出 = 真实 exportVideo 的 preEncoderRgbaDiagnostic 第 1 帧。共 13 个用例。

| 用例 | 预览 / 导出 | 两侧逐字节 | 关键像素（y=36） | 判定 |
| --- | --- | --- | --- | --- |
| P0 透明静帧，无效果 | NO_ERROR / NO_ERROR | 是 | x=32 [0,0,0,255]；x=96 [230,40,60,255] | 已正确（G27） |
| P1 + transform2d scale 0.5 | NO_ERROR / NO_ERROR | 是，sha256:b4bd294e…（= G27 S6 s6-transform 基线） | x=32、48 [227,38,56,255]（源左半透明区显示红色） | **alpha 丢失，两侧一致地错** |
| P2 + crop left 0.25 | NO_ERROR / NO_ERROR | 是 | x=2 [0,0,0,255]（裁掉区）；x=32、48 [227,38,56,255] | **alpha 丢失** |
| P3 + colorBasic exposure +1 | NO_ERROR / NO_ERROR | 是 | x=2、32 [253,61,85,255]（透明区被调色后显示） | **alpha 丢失** |
| P4 + crop left 0.25 + exposure +1 | NO_ERROR / NO_ERROR | 是 | x=32 [253,61,85,255] | **alpha 丢失** |
| P5 不透明 RGBA + exposure +1 | NO_ERROR / NO_ERROR | 是 | [32,87,254,255] | 参照，不在缺口 |
| P6 不透明 RGBA + scale 0.5 | NO_ERROR / NO_ERROR | 是 | x=32 [16,56,216,255]；x=2 [0,0,0,255] | 参照，不在缺口 |
| P7 PiP：上层透明静帧，无效果 | NO_ERROR / NO_ERROR | 是 | x=32 [0,215,0,255]（下层绿） | 已正确（G27） |
| P8 PiP：上层透明静帧 + scale 0.5 | NO_ERROR / NO_ERROR | 是 | x=32、48 [228,39,57,255]（应透出下层绿） | **alpha 丢失** |
| P9 PiP：上层透明静帧 + crop left 0.25 | NO_ERROR / NO_ERROR | 是 | x=2 下层绿；x=32、48 [228,39,57,255] | **alpha 丢失** |
| P10 单轨蓝背景 [0,0,1,1] + exposure +1 | NO_ERROR / NO_ERROR | 是 | x=2、32 [255,63,87,255]（应显示背景蓝） | **alpha 丢失** |
| P11 下层绿色视频参照 | NO_ERROR / NO_ERROR | 是 | [0,215,0,255] | 参照 |
| P12 透明静帧 + G26 mask + crop left 0.1 | UNSUPPORTED_EDIT_TECHNIQUE / 同码 | — | — | 有意拒绝，保持 |

**结论**：目标组合在 a0dd4e26 上没有两侧分歧，缺口是「两侧一致地丢失静帧自身 alpha」。G27 / G29 / G31 的 S6 把这一现状锁为基线（见 §3.8）。

### 1.5 既有测试影响

| 测试 | 位置 | 现状断言 | G33 影响 |
| --- | --- | --- | --- |
| G27 SDK S6 transform | packages/studio_sdk/test/preview_export_consistency/g27_still_image_alpha_preview_export_20261219_test.dart:814–838；基线 :606–607 s6-transform = sha256:b4bd294e… | :825–831 成功时断言两侧相同且等于基线 | **会失败**，需迁移（§3.8） |
| G29 SDK S6 transform | packages/studio_sdk/test/preview_export_consistency/g29_palette_16bit_still_alpha_preview_export_20261219_test.dart:979–999；基线 :742 s6-transform = sha256:9a562526… | :990–992 同上 | **会失败**，需迁移 |
| G31 SDK S6 transform | packages/studio_sdk/test/preview_export_consistency/g31_png_trns_colorkey_still_alpha_preview_export_20261219_test.dart:1072–1076；基线 :871 s6-transform = sha256:51e02d3e…；辅助函数 :893–907 | 成功时断言等于基线 | **会失败**，需迁移 |
| G27 文档层 D2 | packages/studio_document/test/preview_export_consistency/g27_still_image_alpha_20261219_test.dart:111–159 | transform2d / crop / colorBasic 时 stillImageAlphaEligible 为 false | 不受影响：G33 不改 stillImageAlphaEligible，新增独立谓词 |
| G28 文档层 D2 | packages/studio_document/test/preview_export_consistency/g28_still_alpha_clip_mask_20261219_test.dart:122–169 | 同上，对 stillImageAlphaMaskEligible | 不受影响，同上 |
| G28 SDK S6 crop | packages/studio_sdk/test/preview_export_consistency/g28_still_alpha_clip_mask_preview_export_20261219_test.dart:885–908 | mask + crop 两侧 UNSUPPORTED_EDIT_TECHNIQUE | 不受影响：带 mask 的片段不进入 G33 |
| G26 / G30 中的 transform 用例 | g26_clip_mask_preview_export_20261219_test.dart:598、:742；g30_clip_mask_dissolve_preview_export_20261219_test.dart:460 | 视频片段，不是静帧 | 不受影响 |

**冻结判定**：rg 在 docs/implementation/ 下检索 g27_still、g28_still、g29_palette、g31_png_trns、g26_clip_mask、g30_clip_mask、s1_image_clip、task13_effect_matrix、s5_letterbox 均 0 命中，上述测试为本线自有的**非冻结测试**。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| **A** | 纯 Dart：在共享采样路径中，对「子集内透明静帧 + 非恒等 crop / colorBasic / transform2d、无转场、无 mask」用 decodeStillAlphaPng 解码的直通 RGBA，按 native render_opacity_frame 的同一逆变换、双线性、crop 覆盖率与 colorBasic 公式重采样，但把**源 alpha 计入权重**（预乘插值），输出覆盖率层或黑底合成 | 预览与导出共用同一路径，天然一致；零 C++；不透明静帧与无效果静帧完全不动；与 G32 只在 studio_sdk.dart 相邻区域可能冲突，可在新文件中实现数学 | 需要逐式对齐 native 浮点顺序，边缘像素允许 ±1 级别差异，须在测试中量化 | **推荐** |
| B | 修改 native C++，让静帧解码保留 alpha 并参与变换 | 一次覆盖更多格式 | 触及 C++ / FFI 与各平台 native 库重建，违反零 C++ 红线 | 否决 |
| C | 带效果的透明静帧两侧统一拒绝 | 实现简单 | 功能倒退，当前这些工程可以正常导出 | 否决 |
| D | 放宽 stillImageAlphaEligible 本身 | 少一个谓词 | 会破坏 G27 D2 断言语义，且 G27 路径不含重采样 | 否决 |

---

## 3. 技术规格（方案 A）

### 3.1 准入子集（G33 v1）

同时满足：
1. 采样片段资产 kind == 'image'；
2. 采样时刻 point.transform2d != null 或 point.rasterEffects != null（即非恒等 crop / colorBasic / transform2d 至少一项）；
3. point.secondary == null（不在任何转场窗口）；
4. 片段没有准入或非法的 G26 mask（clipMaskSpec 返回 null 且不抛错；抛错时保持既有拒绝）；
5. 解码器 decodeStillAlphaPng 返回非 null 且 hasTransparency == true；
6. 解码尺寸等于 native 帧尺寸（即静帧尺寸等于画布；不等时保持 native 现状，与 G27 :1441 同口径）；
7. 采样的 transform2d / rasterEffects 若含关键帧，取其采样值（clipTransform2d / clipRasterEffects 已在采样时刻求值）。

不满足任一项：保持现状（native 帧或既有拒绝），不新增拒绝。

### 3.2 新增文档层文件 packages/studio_document/lib/s5_still_alpha_effects.dart

纯 Dart、Web-safe：只 import dart:typed_data、studio_contracts、s5_video_track_stack.dart（decodeBt709 / encodeBt709），零 dart:io / dart:ffi / package:flutter。

- bool stillImageAlphaEffectsEligible({project, clipId, assetId, transform2d, rasterEffects, inTransitionWindow})：实现 §3.1 第 1–4 条。
- Uint8List resampleStillAlphaWithEffects({rgba, width, height, transform2d, rasterEffects})：输出直通 RGB + 覆盖率 alpha。

### 3.3 重采样数学（对齐 native :536–614，加入源 alpha）

记 W、H 为帧尺寸；参数缺省为恒等。顺序与 effect_registry.dart:516 visualEffectOrder（crop → transform2d → colorBasic → opacity）一致。

1. 逆变换（native :527、:535、:547–548）：ax = anchorX·W，ay = anchorY·H，θ = (rotationDeg mod 360)·π/180；
   dx = x+0.5 − translateX − ax，dy = y+0.5 − translateY − ay；
   非恒等矩阵时 u = (cosθ·dx + sinθ·dy)/scaleX + ax − 0.5，v = (−sinθ·dx + cosθ·dy)/scaleY + ay − 0.5；恒等矩阵时 u = x，v = y。
2. crop 覆盖率（native :538–543）：cov(px,py) = clamp 后的 [px,px+1] 与 [left·W, right·W] 重叠长度 × 纵向同理；源外为 0。
3. 若 u > −1 且 v > −1 且 u < W 且 v < H：ix = floor(u)，iy = floor(v)，对 4 邻域：
   w = cov(px,py) · 双线性权重；a_s = A(px,py)/255；
   **alphaAcc += w · a_s**；**rgbAcc[c] += decodeBt709(R/G/B) · w · a_s**（预乘插值）。native 原式没有 a_s，这是唯一的语义差异。
4. alphaAcc > 0 时：straight[c] = rgbAcc[c] / alphaAcc；再按 native :561–565：
   e = 2^exposureStops；straight[c] = (straight[c]·e − 0.18)·contrast + 0.18；luma = 0.2126R + 0.7152G + 0.0722B；out[c] = luma + saturation·(straight[c] − luma)。
   覆盖率 alpha C = clamp(round(alphaAcc·255), 0, 255)（native 用 std::lround）。C == 0 时 RGB 清零。
5. alphaAcc == 0：输出全 0（透明）。

说明：源全不透明时 a_s = 1，结果退化为 native 几何覆盖；Dart 与 C++ 的 pow / 三角函数可能有末位差异，编码阶段用「不透明静帧 + 同一效果」的 native 输出做对照，记录最大通道差，若超过 1 则在 R2 说明。

### 3.4 输出合成

- 覆盖率口径（layerCoverage == true，多轨上层）：直接使用 §3.3 输出（直通 RGB + C），opacity 在叠轨时施加一次。
- 黑底口径（单轨）：a_eff = (C/255)·(opacityQ16/65536)；各通道 encodeBt709(decodeBt709(v)·a_eff)，alpha 255；与 G27 composeStillAlphaBlackComposite 同口径。非黑背景由后续合成按 C 叠加，无需在此处理。

### 3.5 SDK 接入点 packages/studio_sdk/lib/studio_sdk.dart

- 在 _applyStillAlphaIfAny（:1396）开头，当 stillImageAlphaEffectsEligible 为 true 时转入新的私有方法 _applyStillAlphaEffectsIfAny；否则保持现有逻辑逐字不变。
- _applyStillAlphaEffectsIfAny：按 blob hash 复用 _stillAlphaCache（:1384）与 decodeStillAlphaPng；img == null、!img.hasTransparency 或尺寸不等 → 返回原 native 帧；否则调用 resampleStillAlphaWithEffects，再按 layerCoverage 选择 §3.4 输出；保留 pts / startPts / timeBase / packetsRead。
- 子集内损坏 PNG：decodeStillAlphaPng 抛 UNSUPPORTED_EDIT_TECHNIQUE，两侧同码 fail-closed（与 G27 一致；若 native 先报错则两侧同为 native 错误码）。
- 不修改 _applyClipMaskIfAny、_applyStillAlphaMaskIfAny、转场路径。

### 3.6 仍未解决的缺口（本刀不做）

转场窗口内（叠化与非叠化）的透明静帧；透明静帧 + G26 mask + 非恒等效果（维持拒绝）；Adam7 隔行、WebP / APNG / AVIF；奇数尺寸；静帧尺寸 ≠ 画布；transform2d 关键帧动画与 raster 关键帧的专项覆盖（采样值路径预计可用，但不在本刀断言范围）；单轨实时播放。

### 3.7 错误码

不新增错误码。子集内损坏：UNSUPPORTED_EDIT_TECHNIQUE（或 native 先报的 FFMPEG_ERROR:*）；mask + 非恒等效果：维持 UNSUPPORTED_EDIT_TECHNIQUE。

### 3.8 既有非冻结测试的迁移（需四方明确确认）

三处都是「透明静帧 + transform2d scale 0.5」锁住 alpha 丢失现状的基线断言，G33 后输出会改变：

1. G27 SDK S6：g27_still_image_alpha_preview_export_20261219_test.dart:825–831，由 expectBaseline('s6-transform', pt) 迁移为：两侧成功且逐字节一致；缩放后的透明源区域（输出 x ∈ [32,64)）为黑 [0,0,0,255]，不透明源区域（x ∈ [64,96)）接近 [227,38,56]（允许 ±1），变换外区域为黑。基线常量 :606–607 保留并注明仅作历史记录。
2. G29 SDK S6：g29_palette_16bit_still_alpha_preview_export_20261219_test.dart:990–992，同样迁移（调色板夹具左索引 0 透明、右索引 1 不透明）。
3. G31 SDK S6：g31_png_trns_colorkey_still_alpha_preview_export_20261219_test.dart:1076，将 checkBaselineOrCode(wt, …, 's6-transform') 替换为同上的语义断言（RGB + tRNS 左半命中色键透明）。

迁移前后差异在编码 R2 中逐条列出。

### 3.9 文件冲突核对

- PEC G32 编码 920cfd52（在审）：改 studio_sdk.dart（hunk 位于 :1568、:1638、:1701 附近，_applyClipMaskIfAny 与新增非叠化转场腿合成）、s5_clip_mask.dart、G26 SDK 测试与新测试。G33 改 studio_sdk.dart 的 :1396 附近与新增私有方法，**同文件不同区域**，可能产生文本相邻冲突；G33 不改 s5_clip_mask.dart。编码分支从届时最新主线开出，若 G32 先合入则在其上重放。
- 美术 UI Batch 31 编码 4ac4624a：只涉及 packages/studio_editor_ui/，与 G33 **零交集**。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. 新增 packages/studio_document/lib/s5_still_alpha_effects.dart（§3.2–3.4），并在 packages/studio_document/lib/studio_document.dart 导出。
2. 修改 packages/studio_sdk/lib/studio_sdk.dart（§3.5）。
3. 新增文档层测试 packages/studio_document/test/preview_export_consistency/g33_still_alpha_effects_20261219_test.dart（D1–D6）。
4. 新增 SDK 端到端测试 packages/studio_sdk/test/preview_export_consistency/g33_still_alpha_effects_preview_export_20261219_test.dart（S1–S9）。
5. 迁移（§3.8）G27 / G29 / G31 SDK S6 的 transform 断言。
6. 本文档追加 R2 编码与验证记录。

**零改动**：s5_still_image_alpha.dart 既有谓词、s5_clip_mask.dart、s5_still_rgba_png_decoder.dart、native/、packages/studio_editor_ui/、schemas/project.schema.json、SQLite user_version = 9、LICENSE.core、docs/implementation/、remainingAcceptance、冻结测试、音频、字幕（零烧录）、跨端。

---

## 5. TDD 测试矩阵

### 5.1 文档层 D1–D6

| 编号 | 断言 |
| --- | --- |
| D1 | 图片资产 + 非恒等 transform2d / crop / colorBasic、无转场、无 mask → stillImageAlphaEffectsEligible true；视频资产 → false |
| D2 | 无效果（两者皆 null）、转场窗口、带 G26 mask → false |
| D3 | 恒等重采样（参数恒等）输出等于输入直通 RGBA（A=0 处 RGB 清零） |
| D4 | 不透明输入 + scale 0.5 / crop / exposure：覆盖率与手算几何覆盖一致，颜色与 colorBasic 手算一致 |
| D5 | 左透明右不透明 + scale 0.5：缩放后透明源区域 C=0 且 RGB 清零；crop left 0.25：裁掉区 C=0，保留的透明源区 C=0 |
| D6 | 尺寸非法或缓冲长度不符 → UNSUPPORTED_EDIT_TECHNIQUE |

### 5.2 SDK 端到端 S1–S9（预览 = 时间线静帧合成帧，导出 = 真实 exportVideo preEncoderRgbaDiagnostic，--concurrency=1）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨黑底，透明静帧 + scale 0.5：预览 == 导出；缩放后透明源区黑，不透明源区 ≈ [227,38,56]，变换外黑 |
| S2 | 单轨 + 非黑背景，透明静帧 + crop left 0.25：预览 == 导出；裁掉区与保留的透明源区显示背景，不透明区不变 |
| S3 | 单轨蓝背景 + colorBasic exposure +1：预览 == 导出；透明区 == 背景；不透明区 ≈ P3 的调色值 |
| S4 | crop + colorBasic + transform2d 同时非恒等，含半透明 alpha 128：预览 == 导出；半透明区与手算一致（允许 ±1） |
| S5 | PiP：上层透明静帧 + scale 0.5 / crop：预览 == 导出；透明源区与变换外显示下层视频 |
| S6 | opacity 0.5 × 静帧 alpha × 效果：预览 == 导出，opacity 只施加一次 |
| S7 | 回归：无效果透明静帧（G27 / G28 / G29 / G31）、不透明静帧 + 效果（P5 / P6 哈希）、视频 + 效果，逐字节等于基线 |
| S8 | 边界：子集外静帧（隔行、奇数尺寸、WebP）+ 效果、静帧尺寸 ≠ 画布 + 效果保持基线；mask + crop 两侧 UNSUPPORTED_EDIT_TECHNIQUE；子集内损坏 + 效果两侧同码且不为 NO_ERROR；转场窗口内透明静帧保持现状 |
| S9 | 节目音频 PCM：同一工程带 / 不带「透明静帧 + 效果」时 captureExportProgramPcm 逐字节不变 |

---

## 6. 全局红线与静态门禁

- 纯 Dart，s5_still_alpha_effects.dart 静态扫描 dart:io / dart:ffi / package:flutter 0 命中。
- 零 C++ / FFI / UI；不改 schemas/project.schema.json、SQLite user_version = 9、docs/implementation/、冻结测试、remainingAcceptance、LICENSE.core。
- 字幕零烧录：不改字幕路径。
- 仅云端 Linux CPU 本地口径；不宣称预览与导出整体一致，不宣称真机或商店发行验收。

## 7. 自审清单

- [x] 已对照 a0dd4e26 实码确认门禁位置与 native 丢 alpha 原因。
- [x] 已用 13 个定向用例确认：目标组合两侧一致但 alpha 丢失；mask + crop 两侧拒绝；无效果透明静帧已正确。
- [x] 未把已正常工作的项列为缺口。
- [x] 列出 3 处需迁移的非冻结测试并核对冻结状态。
- [x] 核对 G32 与 UI Batch 31 文件冲突面。
- [x] 临时探针文件已删除，git status 只含本文件。

## 8. 修改记录

- R1（2026-12-19 Asia/Shanghai）：初稿。基于 a0dd4e26 代码读取与 13 例定向探针，推荐方案 A（纯 Dart 预乘重采样，源 alpha 计入权重），列出 §3.8 三处迁移待四方确认。

- R2（2026-12-19 Asia/Shanghai，编码与验证记录，基线 `af3285f9`，分支 `jiujiu/pec-g33-still-alpha-effects-code-20261219`，仅云端 Linux CPU 本机口径）：
  - **严格 TDD 先红后绿**：先写文档层测试 `packages/studio_document/test/preview_export_consistency/g33_still_alpha_effects_20261219_test.dart`（D1–D6）与 SDK 端到端测试 `packages/studio_sdk/test/preview_export_consistency/g33_still_alpha_effects_preview_export_20261219_test.dart`（S1–S9），实测 RED（文档层因符号未实现失败；SDK S1–S4 因 native 丢 alpha 返回红像素而非黑/蓝背景、S8 损坏 PNG 未走 Dart 解码返回 `NO_ERROR` 而失败）；随后按方案 A 新增纯 Dart `packages/studio_document/lib/s5_still_alpha_effects.dart`（并在 `studio_document.dart` 导出）、在 `packages/studio_sdk/lib/studio_sdk.dart` `_applyStillAlphaIfAny` 入口接入 `_applyStillAlphaEffectsIfAny`，实测全绿。
  - **直通 PNG RGBA 与 native YUV420P 差异说明（§3.3）**：G33 按方案 A 直接对 `decodeStillAlphaPng` 解码的直通 RGBA 做 BT.709 场景线性预乘重采样，不经过 FFmpeg YUV420P 往返；因此不透明源区颜色精确保持 PNG 原值（G27/G29 为 `[230, 40, 60]`，G31 为 `[20, 180, 90]`），而非探针 P1 中 native 经 YUV420P 往返产生的 `[227, 38, 56]`（相差 3–4 级，属消除 YUV420P 损失的预期行为）。预览与导出共用同一路径，逐字节一致。
  - **§3.8 三处非冻结测试迁移前后差异（已获 4/4 明确确认）**：
    1. `packages/studio_sdk/test/preview_export_consistency/g27_still_image_alpha_preview_export_20261219_test.dart`：保留 `baseline['s6-transform']` 常量并标注 `// G33: ... pre-G33 baseline kept as history only (Plan §3.8)`；S6 `if (tfCode == 'NO_ERROR')` 块内将 `expectBaseline('s6-transform', pt);` 替换为语义断言：两侧逐字节一致，变换外（`x=4, cw-4`）与缩放后透明左半（`x=36, 48, 58`）为黑 `[0, 0, 0, 255]`，缩放后不透明右半（`x=68, 80, 92`）为 `[230, 40, 60, 255]`（允许 ±1）。
    2. `packages/studio_sdk/test/preview_export_consistency/g29_palette_16bit_still_alpha_preview_export_20261219_test.dart`：保留 `baseline['s6-transform']` 常量并标注历史记录；S6 `if (tfCode == 'NO_ERROR')` 块内将 `expectBaseline('s6-transform', pt);` 替换为同口径语义断言（调色板索引 0 左半透明缩放区与变换外为黑 `[0, 0, 0, 255]`，索引 1 右半不透明缩放区为 `[230, 40, 60, 255]` ±1）。
    3. `packages/studio_sdk/test/preview_export_consistency/g31_png_trns_colorkey_still_alpha_preview_export_20261219_test.dart`：保留 `baseline['s6-transform']` 常量并标注历史记录；S6 将 `await checkBaselineOrCode(wt, m.root, 's6-transform');` 替换为 `final pt = await bothSides(wt, m.root, 's6-transform');` 及同口径语义断言（RGB + tRNS 左半命中色键透明缩放区与变换外为黑 `[0, 0, 0, 255]`，右半不透明缩放区为 `_otherRgb = [20, 180, 90]` ±1）。
  - **静态门禁与测试实证（仅云端 Linux CPU 本机口径）**：
    - Web 安全扫描 `packages/studio_document/lib/s5_still_alpha_effects.dart`：`dart:io` / `dart:ffi` / `package:flutter` **0 命中**。
    - `dart analyze`：`s5_still_alpha_effects.dart`、`studio_document.dart`、`g33_still_alpha_effects_20261219_test.dart`、`g33_still_alpha_effects_preview_export_20261219_test.dart` 均 **0 issues**；`studio_sdk.dart` 新增/改动行 **0 新增 issues**。
    - `studio_document` G26–G33（6 文件）：**41/41 全绿**（含 G33 D1–D6 6/6）。
    - `studio_sdk` G27–G33（9 文件，`--concurrency=1 --timeout 2x`）：**78/78 全绿**（G27 8/8、G28 9/9、G29 decoder 9/9 + SDK 9/9、G30 9/9、G31 decoder 8/8 + SDK 8/8、G32 9/9、G33 S1–S9 9/9）。
    - 仍不宣称预览与导出整体一致，不宣称六端真机、UI 已接线、付费接口或商店发行验收。
