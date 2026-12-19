# PEC G35 纯文档规划：G27 / G29 / G31 子集内透明 PNG 静帧 + clipMask + 同片段非恒等 crop / colorBasic / transform2d，在时间线预览与真实 encodeS1 导出中一致生效（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待四方审阅齐 4/4，且前置 PEC G34 编码 557e8db2 经四方复测 4/4 并合入主线后，再基于届时最新主线进入 TDD 编码）。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**56725be7**（feat/studio-foundation-20261125 与 origin/feat/studio-foundation-20261125 当前 HEAD；已合入 PEC G33 73fd6bf2 → 合并 8643852f、XD10 Batch 30 b3ba4925 → 合并 56725be7）。规划工作区 /workspace/studio-pec-g35-plan-20261219，分支 jiujiu/pec-g35-plan-20261219，remote.origin.pushurl = DISABLED。
> **行号口径**：G33 已在基线 56725be7 中；G34 编码 **557e8db2**（在审、未合入，工作区 /workspace/studio-pec-g34-code-20261219）改动了 studio_sdk.dart 静帧 alpha 段与 mask 段、s5_clip_mask.dart 及 studio_document.dart 导出。下文凡涉及 G34 新增/改动代码（studio_sdk.dart 的 _applyStillAlphaIfAny G34 分支、_applyClipMaskIfAny G34 入口、_applyClipMaskWithEffectsIfAny、_isOpaqueNoTrnsPng，以及 s5_clip_mask_effects.dart、G33 / G34 SDK 测试）的行号均以 **557e8db2** 为准；其余行号在 56725be7 与 557e8db2 上一致。G34 合入后行号可能整体平移，编码时按符号名定位。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理「G27 / G29 / G31 解码子集内的透明 PNG 静帧 + 一个合法的 G26 clipMask + 同片段采样时刻非恒等的**静态** crop / colorBasic / transform2d，不在任何转场窗口」这一交集组合。该组合在 557e8db2 上预览与导出**两侧都以 UNSUPPORTED_EDIT_TECHNIQUE 拒绝**（见 §1.3），所以它是「两侧一致地不可用」的功能缺口，不是两侧像素分歧。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 1. 现状与精确缺口

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 状态 |
| --- | --- | --- |
| G26 | 片段 mask，前提是同片段 crop / transform2d / colorBasic 缺失、禁用或恒等且静态 | 已合入 |
| G27 / G29 / G31 | 静帧自身 alpha（G27：8 位非隔行 RGBA / 灰度+alpha；G29：调色板 + tRNS、16 位颜色类型 6 / 4；G31：颜色类型 0 / 2 + tRNS 色键），无效果、无 mask | 已合入 |
| G28 | 上述透明静帧 + G26 准入 mask（无效果） | 已合入 |
| G30 / G32 | 叠化 / 非叠化转场窗口内的 G26 mask | 已合入 |
| G33 | 透明静帧 + 非恒等 crop / colorBasic / transform2d，**无 mask**：用 decodeStillAlphaPng 解码的直通 RGBA 做预乘重采样，保留静帧自身 alpha | **已合入 56725be7**（73fd6bf2） |
| G34 | 视频或不透明静帧 + 合法 mask + 非恒等静态 crop / colorBasic / transform2d：mask 在源坐标施加后按 native 同一数学重采样 | **编码 557e8db2 在审**，规划 §3.6 明确把「透明静帧 + mask + 非恒等效果」留给 G33 之后另立 |

### 1.2 精确缺口（G33 与 G34 的交集）

| 组合 | 56725be7（G33 已合入） | 557e8db2（G34 在审） | G35 |
| --- | --- | --- | --- |
| 透明静帧 + 非恒等效果，无 mask | 成功，alpha 保留（G33） | 同左 | 不改 |
| 视频 / 不透明静帧 + mask + 非恒等效果 | 两侧拒绝 | 成功（G34） | 不改 |
| 透明静帧 + mask，无效果 / 恒等效果 | 成功（G28） | 同左 | 不改（回归） |
| **透明静帧（G27 / G29 / G31 子集）+ mask + 非恒等静态效果，非转场** | 两侧拒绝 | **两侧拒绝**（G34 有意保持） | **本刀** |

### 1.3 拒绝点（557e8db2 实码）

| 位置 | 现状 |
| --- | --- |
| packages/studio_document/lib/s5_clip_mask.dart:100–116 clipMaskSpec | :109 有效果关键帧即 _refuse()；:115 参数非恒等即 _refuse()（UNSUPPORTED_EDIT_TECHNIQUE）。注释 :100–101：「mask applies in source coordinates before them」。 |
| 同文件 :125–160 isSkippableClipMask | :145–147 clipMaskSpec 抛 UNSUPPORTED_EDIT_TECHNIQUE 时，:152–157 若 clipMaskWithSameClipEffectsSpec 返回非 null 则视为可跳过（G34），admittedClipEffects 因此放行；透明与否不在文档层判定。 |
| packages/studio_document/lib/s5_still_alpha_effects.dart:28–42 stillImageAlphaEffectsEligible | :40 调用 clipMaskSpec(project, clipId)；带 mask + 非恒等效果时该调用**抛错**而不是返回 false。 |
| packages/studio_sdk/lib/studio_sdk.dart:1396–1499 _applyStillAlphaIfAny | :1411–1432（G34）：捕获上述 UNSUPPORTED_EDIT_TECHNIQUE；若不在转场窗口且 clipMaskSameClipEffectsActive，且 clipMaskWithSameClipEffectsSpec 可准入，则吞掉错误继续（g33Eligible 保持 false）；:1442–1457 再转交 _applyStillAlphaMaskIfAny，其 stillImageAlphaMaskEligible 在采样有效果时为 false，原样返回 native 帧。 |
| 同文件 :1643–1734 _applyClipMaskIfAny | :1689–1697 非转场且 clipMaskSameClipEffectsActive 时转入 _applyClipMaskWithEffectsIfAny。 |
| 同文件 :1741–1835 _applyClipMaskWithEffectsIfAny | :1760–1773 图片资产：decodeStillAlphaPng 返回非 null 时 opaque = !img.hasTransparency，否则 opaque = _isOpaqueNoTrnsPng(bytes)（:1839–1867）；:1770–1772 **不透明判定失败（透明或无法判定）即抛 UNSUPPORTED_EDIT_TECHNIQUE**。这是透明静帧 + mask + 非恒等效果当前两侧共同的拒绝点。 |
| 同文件 :1659–1686 转场分支 | 转场窗口内两腿 clipMaskSpec 仍按 G26 语义拒绝 mask + 非恒等效果，G35 不改。 |
| 同文件 :2390–2405 共享采样路径 | previewAssetSource（native）→ _applyStillAlphaIfAny → _applyClipMaskIfAny；预览与导出共用。 |

**结论**：G35 的切入点是 _applyClipMaskWithEffectsIfAny :1760–1773 的「非不透明」分支：对 G27 / G29 / G31 子集内、解码后 hasTransparency == true、尺寸等于帧尺寸的透明静帧，改为进入 G35 组合路径；其余仍按现状拒绝。

### 1.4 mask 坐标语义

- G26 注释（s5_clip_mask.dart:100–101）与 G34 方案 A 均规定 mask 定义在**效果之前的源坐标**，随 crop / 位移 / 缩放 / 旋转跟随内容。
- G28（无效果）中源坐标等于输出坐标，composeStillAlphaMaskCoverageLayer（s5_still_image_alpha.dart:152–177）逐像素计算 C' = round(A · m)，黑底口径（:181–213）a_eff = (A/255) · m · opacity。
- 因此 G35 中「静帧 alpha × mask 覆盖率」必须在**源坐标**相乘，再经过 crop / transform2d；若在效果之后按输出（画布）坐标乘 mask，mask 会固定在画面上而不跟随内容，违背 G26 / G34 语义（G34 方案 B 已因此被否决）。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| **A** | 纯 Dart：解码透明 PNG 得到直通 RGBA；在**源坐标**把 mask 覆盖率 m 与静帧自身 alpha A 相乘为有效源 alpha（a_s = A/255 · m）；按 G33 同一逆变换、crop 覆盖率、双线性、预乘插值与 colorBasic 公式重采样，得到直通 RGB + 覆盖率；coverage 口径输出直通 RGB + 覆盖率（opacity 在叠轨时施加一次），黑底口径复用 G27 composeStillAlphaBlackComposite 施加一次 opacity 合成到黑底，非黑背景（G15）与下层轨由后续合成按覆盖率叠加 | 预览与导出共用同一路径，天然一致；mask 全 255 时逐字节退化为 G33；效果恒等时退化为 G28；静帧全不透明时退化为 G34 的 coverage 输出；复用 G33 / G34 / G27 / G28 既有纯 Dart Web 安全函数，零 C++ | 需要在 G33 重采样中加入 mask 权重（见 §3.2 复用方式）；需要核对浮点精度与 G33 一致 | **推荐** |
| B | 先用 G33 resampleStillAlphaWithEffects 得到带效果的直通 RGB + 静帧 alpha 覆盖率，再在输出（画布）坐标逐像素乘 mask 覆盖率（effectiveAlpha = stillAlpha · maskCoverage 在画布坐标计算） | 完全不改 G33 代码，实现最短 | mask 不跟随 crop / 位移 / 缩放 / 旋转，违背 s5_clip_mask.dart:100–101 与 G34 源坐标语义；与 G28（无效果时源坐标 = 输出坐标）只在恒等时一致，非恒等几何下结果错误 | 否决 |
| C | 在 G34 resampleMaskedSourceWithEffects 中改用 native 源帧并额外乘静帧 alpha | 复用 G34 | G34 源帧来自 native previewAssetSource，静帧 alpha 已被 native 丢弃（G33 §1.3）；G34 黑底口径还做 YUV420P 往返，与 G33 直通 RGBA 口径不同 | 否决 |
| D | 修改 native C++ 保留静帧 alpha 并接收 mask | 一次采样 | 触及 C++ / FFI 与各平台 native 重建，违反零 C++ 红线 | 否决 |
| E | 放宽 clipMaskSpec 或 stillImageAlphaEffectsEligible 本身 | 少写谓词 | 破坏 G26 D3、G28 D7、G33 D2、G34 D2 断言 | 否决 |

**流水线顺序（方案 A）**：

decodeStillAlphaPng 解码透明 PNG 直通 RGBA
→ 源坐标有效 alpha：a_s(px,py) = (A(px,py)/255) · m(px,py)，m = g/255（invert 时 1 − g/255）
→ crop 覆盖率（源坐标）
→ transform2d 逆变换 + 双线性预乘插值（权重 = cropCov · 双线性 · a_s；colorBasic 只作用于 RGB，不改 alpha，故与 transform2d 的先后不影响结果；顺序与 visualEffectOrder「crop → transform2d → colorBasic → opacity」一致）
→ colorBasic（BT.709 场景线性：曝光、对比度、饱和度）作用于直通 RGB，保留有效 alpha
→ 输出覆盖率 C = clamp(round(alphaAcc · 255), 0, 255)，C == 0 时 RGB 清零
→ 单次 opacity：coverage 口径在叠轨时施加一次；黑底口径 composeStillAlphaBlackComposite 施加一次
→ 合成到黑底 / G15 非黑背景 / 下层轨。

---

## 3. 技术规格（方案 A）

### 3.1 准入子集（G35 v1）

同时满足：
1. point.secondary == null（不在任何转场窗口）；
2. 采样片段资产 kind == 'image'；
3. clipMaskWithSameClipEffectsSpec(project, clipId) 返回非 null（恰有一个合法 mask，mask 自身 transform 恒等、无关键帧），且 clipMaskSameClipEffectsActive 为 true（同片段启用的 crop / transform2d / colorBasic 至少一个非恒等）；
4. 同片段 crop / transform2d / colorBasic **均无关键帧**（clipMaskWithSameClipEffectsSpec 对关键帧仍拒绝）；
5. decodeStillAlphaPng 返回非 null 且 hasTransparency == true（即 G27 / G29 / G31 解码子集内的透明 PNG）；
6. 解码尺寸等于帧尺寸，且 mask 尺寸等于帧尺寸（否则维持既有拒绝）。

不满足第 5 条（decodeStillAlphaPng 返回 null 且非 _isOpaqueNoTrnsPng 的无法判定格式、Adam7 隔行、奇数尺寸等）维持现状 UNSUPPORTED_EDIT_TECHNIQUE；不透明静帧与视频继续走 G34，逐字节不变。采样时刻效果全部恒等时走 G28，逐字节不变。

### 3.2 文档层

- 新文件 packages/studio_document/lib/s5_still_alpha_mask_effects.dart（纯 Dart、Web-safe：只依赖 dart:typed_data、studio_contracts、s5_clip_mask_effects.dart、s5_still_alpha_effects.dart、s5_clip_mask.dart）。
- Uint8List resampleStillAlphaMaskWithEffects({rgba, width, height, maskGray, maskWidth, maskHeight, invert, transform2d, rasterEffects})：输出直通 RGB + 覆盖率 alpha（coverage 口径），实现 §2 流水线。
- **复用方式（不重复数学）**：推荐给 G33 的 resampleStillAlphaWithEffects（s5_still_alpha_effects.dart:59–229）增加可选命名参数 Uint8List? maskGray、int? maskWidth、int? maskHeight、bool invert = false；为 null 时逐行保持 G33 现状（G33 D1–D6 与 S1–S9 回归逐字节不变）；非 null 时在 :196 的权重中多乘 m(px,py)（与 G34 s5_clip_mask_effects.dart:355–357 同式），mask 尺寸不符抛 UNSUPPORTED_EDIT_TECHNIQUE。新文件只做参数校验与转发，不再复制逆变换 / 双线性 / colorBasic 代码。若四方要求 G33 文件零改动，则退为在新文件中复制 G33 循环并在 R2 说明，且必须用「mask 全 255」与 G33 输出逐字节对照。
- 准入判定复用 clipMaskWithSameClipEffectsSpec 与 clipMaskSameClipEffectsActive，不新增谓词改动；clipMaskSpec、isSkippableClipMask、stillImageAlphaEffectsEligible、stillImageAlphaMaskEligible 均不改。
- 黑底口径复用 G27 composeStillAlphaBlackComposite（s5_still_image_alpha.dart:85–111），与 G33 :1540–1545 相同。

### 3.3 重采样数学

与 G33 规划 §3.3 逐式一致，唯一差别是第 3 步权重多乘源坐标 mask 覆盖率：

1. 逆变换、crop 覆盖率 cropCov(px,py)、双线性权重与 G33 规划 §3.3 第 1–3 步相同。
2. m(px,py) = invert ? 1 − g/255 : g/255；源像素处 w = cropCov(px,py) · 双线性权重 · (A(px,py)/255) · m(px,py)；alphaAcc += w；rgbAcc[c] += decodeBt709(R/G/B) · w（预乘插值）。
3. alphaAcc > 0 时 straight[c] = rgbAcc[c] / alphaAcc，再做 colorBasic（曝光 2^exposureStops、对比度、饱和度，与 G33 相同）；C = clamp(round(alphaAcc·255), 0, 255)；C == 0 时 RGB 清零。alphaAcc == 0 输出全 0。
4. 退化关系（编码阶段必须逐字节验证）：
   - m ≡ 1（mask 全 255 且不 invert）→ 与 G33 resampleStillAlphaWithEffects 输出逐字节相同；
   - 几何与 colorBasic 恒等 → 与 G28 composeStillAlphaMaskCoverageLayer 输出逐字节相同（G28 的 C' = round(A·m)）；
   - A ≡ 255（不透明源）→ 与 G34 resampleMaskedSourceWithEffects 的 layerCoverage == true 输出在容差内一致（记录最大通道差；G33 使用 Float64 BT.709 查找表，G34 为对齐 native 改用 Float32，差异须记录并 ≤1）。

精度：G35 沿用 G33 的 Float64 口径与直通 PNG RGBA（不做 G34 黑底口径的 RGBA → YUV420P → RGBA 往返），因为透明静帧的参照是 G33 / G28 而非 native。

### 3.4 输出合成

- 覆盖率口径（layerCoverage == true，多轨上层 / PiP）：直接输出 §3.3 的直通 RGB + C；opacity 在叠轨时施加一次。
- 黑底口径（layerCoverage == false，单轨）：composeStillAlphaBlackComposite(rgba: 覆盖率结果, opacityQ16: point.opacityQ16)，a_eff = (C/255) · (opacityQ16/65536)，alpha 255；非黑背景（G15）由后续背景合成按 C 叠加。

### 3.5 SDK 接入点 packages/studio_sdk/lib/studio_sdk.dart

- _applyClipMaskWithEffectsIfAny（:1741）：把 :1760–1773 的图片判定改为三分支：
  1. 不透明（现有判定）→ 继续 G34 原逻辑，逐字不变；
  2. decodeStillAlphaPng 返回非 null 且 hasTransparency == true → 进入新私有方法 _applyStillAlphaMaskWithEffectsIfAny；
  3. 其余（无法判定透明度的格式）→ 维持抛 UNSUPPORTED_EDIT_TECHNIQUE。
- _applyStillAlphaMaskWithEffectsIfAny：复用 _stillAlphaCache（:1384）取解码结果；img.width / img.height 不等于 frame 尺寸 → 抛 UNSUPPORTED_EDIT_TECHNIQUE（维持现状）；解码并缓存 mask（复用 _clipMaskCache）；mask 尺寸不等于帧尺寸 → 抛 UNSUPPORTED_EDIT_TECHNIQUE；调用 resampleStillAlphaMaskWithEffects，再按 layerCoverage 选择 §3.4 输出；保留原帧 pts / startPts / timeBase / packetsRead。**不**再调用 previewAssetSource 取 native 源帧（native 已丢静帧 alpha）。
- _applyStillAlphaIfAny 的 G34 放行分支（:1411–1432）与 _applyClipMaskIfAny 的 G34 入口（:1689–1697）不改；转场分支（:1659–1686）不改。
- 子集内损坏的透明 PNG：decodeStillAlphaPng 抛 UNSUPPORTED_EDIT_TECHNIQUE（或 native 先报 FFMPEG_ERROR:*），两侧同码 fail-closed；损坏 mask 沿用 decodeMaskGrayPng 既有错误码。

### 3.6 仍未解决的缺口（本刀不做）

- 转场窗口内（叠化与非叠化）透明静帧 + mask + 非恒等效果，以及转场窗口内 mask + 非恒等效果；
- 带关键帧的 crop / transform2d / colorBasic + mask（透明或不透明均维持拒绝）；
- 非恒等 mask transform；
- 无法解码或不在 G27 / G29 / G31 子集内的透明格式（Adam7 隔行、WebP / APNG / AVIF、奇数尺寸）+ mask + 效果；
- 静帧尺寸 ≠ 画布 + mask + 效果；mask 尺寸 ≠ 帧尺寸；
- 单轨实时播放（不经过共享采样路径）。

### 3.7 错误码

不新增错误码。继续拒绝的组合维持 UNSUPPORTED_EDIT_TECHNIQUE；mask blob 缺失 REF_NOT_FOUND；role 不符 RESOURCE_ROLE_MISMATCH；mask 非灰度 MASK_MEDIA_UNSUPPORTED。

### 3.8 既有非冻结测试的迁移审计（需四方明确确认）

在 557e8db2 上逐文件检索 UNSUPPORTED_EDIT_TECHNIQUE 与 mask / crop / transform 组合，结果如下。

**需要迁移（3 处，均为 SDK 端到端层锁定「透明静帧 + mask + 非恒等 crop」两侧拒绝的断言）**：

| # | 文件 | 测试名 | 行号 | 现状断言 | G35 迁移方式 |
| --- | --- | --- | --- | --- | --- |
| 1 | packages/studio_sdk/test/preview_export_consistency/g28_still_alpha_clip_mask_preview_export_20261219_test.dart | S6: '… masked non-identity crop refused both sides; …'（:838） | 夹具 :885–902（halfAlpha 左半 alpha 0 的 8 位 RGBA PNG + topMask + crop left 0.1）；断言 **:907–908** expect(pc / ec, 'UNSUPPORTED_EDIT_TECHNIQUE') | 两侧拒绝 | 改为：两侧成功且预览 == 导出逐字节；crop 裁掉区、静帧透明区与 mask 为 0 区为黑 [0,0,0,255]，其余不透明且未被遮罩区 ≈ [230,40,60,255]（±1） |
| 2 | packages/studio_sdk/test/preview_export_consistency/g33_still_alpha_effects_preview_export_20261219_test.dart | S8: 'boundaries (out-of-subset, canvas mismatch, mask+crop refused, corrupt fails closed, transition unchanged)'（:881） | 注释 :970；夹具 :971–992（g33-s8-mask：halfAlpha RGBA PNG + crop left 0.1 + mask）；断言 **:994–998** | 两侧拒绝 | 同上语义断言；S8 其余边界（子集外、画布不符、损坏、转场）保持 |
| 3 | packages/studio_sdk/test/preview_export_consistency/g34_clip_mask_effects_preview_export_20261219_test.dart | S8: 'boundaries kept: transparent still + mask + crop, transition-window mask + effect, keyframed effect + mask, mask size mismatch refused both sides; mask + identity crop unchanged'（:899） | 注释 :903；夹具 :904–908（g34-s8-trans：halfAlpha RGBA PNG + crop left 0.1 + halfPng mask）；断言 **:909–911** expect(ct.$1, 'UNSUPPORTED_EDIT_TECHNIQUE')、expect(ct.$2, ct.$1) | 两侧拒绝 | 同上语义断言；S8 其余三项（转场窗口、关键帧、mask 尺寸不符）继续断言拒绝，恒等 crop 不变量保持 |

**不受影响（文档层锁定的是函数语义，G35 不改这些函数）**：

| 文件 | 测试 | 行号 | 原因 |
| --- | --- | --- | --- |
| packages/studio_document/test/preview_export_consistency/g26_clip_mask_20261219_test.dart | D3: non-identity crop/transform2d/colorBasic on same clip refused | :170–191（断言 :179–180） | 断言 clipMaskSpec 拒绝，clipMaskSpec 不改 |
| packages/studio_document/test/preview_export_consistency/g28_still_alpha_clip_mask_20261219_test.dart | D7: masked still with non-identity same-clip crop / colorBasic / transform2d still refused by clipMaskSpec | :395–407（断言 :404–405） | 同上 |
| 同文件 | D2: … sampled transform2d / crop / colorBasic / transition -> stillImageAlphaMaskEligible false | :122–169 | stillImageAlphaMaskEligible 不改 |
| packages/studio_document/test/preview_export_consistency/g33_still_alpha_effects_20261219_test.dart | D2: no effects, transition window, or G26 mask -> not eligible | :167–203（mask 段 :192–202） | 该用例的 mask 片段**未设置非恒等效果**，clipMaskSpec 返回非 null，:40 返回 false；G35 不改 stillImageAlphaEffectsEligible |
| packages/studio_document/test/preview_export_consistency/g34_clip_mask_effects_20261219_test.dart | D2: clipMaskSpec still refuses mask + non-identity same-clip effects | :273–286（断言 :283） | clipMaskSpec 不改 |
| 同文件 | D3: invalid mask, keyframed effects, … keep refusal | :287–370（关键帧 :350、:368） | 关键帧继续拒绝 |
| packages/studio_sdk/test/preview_export_consistency/g26_clip_mask_preview_export_20261219_test.dart | S6 'transform'（mask 自身 transform 非恒等） | :630–636 | 非恒等 mask transform 继续拒绝 |

**审计结论**：SDK 端到端层共 **3 处**既有断言会在 G35 落地后失败，需迁移为语义断言；文档层 0 处。迁移前后差异在编码 R2 中逐条列出。若编码阶段回归发现其他锁定用例，先停下并在 R2 列出后再送审。

**冻结判定**：在 557e8db2 上 git grep 在 docs/implementation/ 下检索 g28_still、g33_still、g34_clip、g26_clip_mask、s5_clip_mask、still_alpha 均 0 命中，上述均为本线自有的非冻结测试。

### 3.9 文件冲突核对

- PEC G34 编码 557e8db2（在审）：G35 依赖其 _applyClipMaskWithEffectsIfAny 与 s5_clip_mask_effects.dart，**必须在 G34 合入后**从届时最新主线开编码分支。G35 只改 _applyClipMaskWithEffectsIfAny 的图片判定分支并新增私有方法。
- 若采用 §3.2 推荐复用方式，G35 会给 s5_still_alpha_effects.dart 的 resampleStillAlphaWithEffects 增加可选参数；该文件当前无其他在审改动。
- XD10 Batch 31 编码 115563b2（在审）只涉及 packages/studio_peer_ui/；美术 P2-2 UI Batch 33（规划 e3f95df3）只涉及 packages/studio_editor_ui/。与 G35 **零文件交集**。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. 新增 packages/studio_document/lib/s5_still_alpha_mask_effects.dart（§3.2），并在 packages/studio_document/lib/studio_document.dart 导出。
2. 修改 packages/studio_document/lib/s5_still_alpha_effects.dart：resampleStillAlphaWithEffects 增加可选 mask 参数（默认 null 时逐字节不变）（§3.2）。
3. 修改 packages/studio_sdk/lib/studio_sdk.dart：_applyClipMaskWithEffectsIfAny 图片判定分支 + 新增 _applyStillAlphaMaskWithEffectsIfAny（§3.5）。
4. 新增文档层测试 packages/studio_document/test/preview_export_consistency/g35_still_alpha_mask_effects_20261219_test.dart（D1–D6）。
5. 新增 SDK 端到端测试 packages/studio_sdk/test/preview_export_consistency/g35_still_alpha_mask_effects_preview_export_20261219_test.dart（S1–S8）。
6. 迁移（§3.8）G28 SDK S6 :907–908、G33 SDK S8 :994–998、G34 SDK S8 :909–911。
7. 本文档追加 R2 编码与验证记录。

**零改动**：clipMaskSpec、isSkippableClipMask、s5_clip_mask.dart、s5_clip_mask_effects.dart、s5_still_image_alpha.dart、解码器、packages/studio_editor_ui/、packages/studio_peer_ui/、packages/studio_peer_io/、apps/studio_demo/、native/、音频域（I-023 / V-024 / I-060 / SetAudioTrackState / syncLock）、字幕导出域（零烧录 / CaptionStore）、schemas/project.schema.json 与 SQLite user_version = 9、LICENSE.core、remainingAcceptance、docs/implementation/、冻结测试。

---

## 5. TDD 测试矩阵

### 5.1 文档层 D1–D6

| 编号 | 断言 |
| --- | --- |
| D1 | 透明静帧 + 合法 mask + 非恒等 crop / colorBasic / transform2d：clipMaskWithSameClipEffectsSpec 返回 spec、clipMaskSameClipEffectsActive 为 true；clipMaskSpec 仍抛 UNSUPPORTED_EDIT_TECHNIQUE |
| D2 | mask 全 255：resampleStillAlphaMaskWithEffects 输出与 G33 resampleStillAlphaWithEffects 对同一输入逐字节相同（scale 0.5、crop left 0.25、exposure +1、旋转 30°） |
| D3 | 恒等效果：输出与 G28 composeStillAlphaMaskCoverageLayer 对同一静帧 + mask 逐字节相同；invert 语义正确 |
| D4 | 不透明源（A ≡ 255）：输出与 G34 resampleMaskedSourceWithEffects（layerCoverage true）最大通道差 ≤1，记录实测值 |
| D5 | 左透明右不透明静帧 + 左半 0 / 右半 255 mask + crop left 0.25 / scale 0.5：mask 边界与静帧透明边界都随源坐标经 crop / 缩放移动；有效 alpha 为 0 处 RGB 清零 |
| D6 | 静帧缓冲长度不符、mask 尺寸 ≠ 帧尺寸、mask 缓冲长度不符 → UNSUPPORTED_EDIT_TECHNIQUE |

### 5.2 SDK 端到端 S1–S8（预览 = 时间线合成帧，导出 = 真实 exportVideo preEncoderRgbaDiagnostic，--concurrency=1）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨黑底，G27 8 位 RGBA 透明静帧 + 左半 0 / 右半 255 mask + crop left 0.25：两侧成功，预览 == 导出逐字节；裁掉区、静帧透明区、mask 0 区为黑 |
| S2 | G29 变体（调色板 + tRNS、16 位颜色类型 6）与 G31 变体（RGB + tRNS 色键）透明静帧 + mask + exposure +1：两侧成功且一致；透明 / 遮罩区显示背景，未遮罩不透明区为调色后颜色 |
| S3 | 单轨 G15 非黑背景（蓝）+ transform2d scale 0.5：两侧成功且一致；静帧透明区、mask 0 区与变换外显示背景色；mask 边界随缩放移动 |
| S4 | crop + colorBasic + transform2d 同时非恒等（含旋转 / 位移）+ 半透明 alpha 128 + 部分灰度 mask：两侧成功且一致；与 §3.3 手算一致（±1） |
| S5 | 多轨 PiP：上层透明静帧 + mask + scale 0.5 / crop，下层视频：两侧成功且一致；静帧透明区、mask 0 区与变换外透出下层 |
| S6 | opacity 0.5 × 静帧 alpha × mask × 效果：预览 == 导出，opacity 只施加一次；invert mask；全 255 mask + 透明静帧 + 效果 == G33 同效果无 mask 逐字节一致 |
| S7 | 边界 fail-closed 与回归：子集外透明格式（隔行、奇数尺寸、WebP）+ mask + crop、静帧尺寸 ≠ 画布、mask 尺寸不符、转场窗口内透明静帧 + mask + 效果、关键帧 crop + mask、非恒等 mask transform 两侧维持拒绝或现状；子集内损坏透明 PNG + mask + 效果、损坏 mask 两侧同码且不为 NO_ERROR；G28（透明静帧 + mask 无效果）、G33、G34（视频 / 不透明静帧 + mask + 效果）回归逐字节等于基线；§3.8 三处迁移后通过 |
| S8 | 节目音频 PCM：同一工程带 / 不带「透明静帧 + mask + 效果」时 captureExportProgramPcm 逐字节不变（沿用 G33 / G34 S9 布局：音频片段在下层轨，被编辑静帧在上层 PiP 轨） |

回归：packages/studio_document/test/preview_export_consistency/ 全量，以及 studio_sdk 的 G26–G35 相关文件（--concurrency=1 --timeout 2x）；dart analyze 对修改与新增文件 0 新增 issue。

---

## 6. 全局红线与静态门禁

- 纯 Dart；s5_still_alpha_mask_effects.dart 与 s5_still_alpha_effects.dart 静态扫描 dart:io / dart:ffi / package:flutter 的 import/export 0 命中。
- 零 C++ / FFI / UI；不改 schemas/project.schema.json、SQLite user_version = 9、docs/implementation/、冻结测试、remainingAcceptance、LICENSE.core。
- 字幕零烧录：不改字幕路径。
- 仅云端 Linux CPU 本地口径；不宣称预览与导出整体一致，不宣称真机或商店发行验收。

## 7. 自审清单

- [x] 已对照 56725be7（G33 已合入）与 557e8db2（G34 在审）实码确认拒绝点（studio_sdk.dart:1760–1773）与放行分支（:1411–1432、:1689–1697）。
- [x] 已区分已完成项（G33 无 mask、G34 视频 / 不透明静帧、G28 无效果）与真实缺口（透明静帧 + mask + 非恒等静态效果）。
- [x] 已按 G26 / G34 源坐标语义选定方案 A，并说明任务描述中「canvas-space」乘 mask 属于 G34 已否决的方案 B，故在效果之后按画布坐标乘 mask 被否决。
- [x] §3.8 审计完成：SDK 端到端 3 处需迁移（G28 S6、G33 S8、G34 S8），文档层 0 处；已核对冻结状态。
- [x] 核对 G34 前置依赖与 XD10 Batch 31、UI Batch 33 文件冲突面。
- [x] 本提交只有本文件，git status 干净，未推送。

## 8. 修改记录

- R1（2026-12-19 Asia/Shanghai）：初稿。基于 56725be7 与 G34 编码 557e8db2 的代码读取，推荐方案 A（纯 Dart：源坐标静帧 alpha × mask 覆盖率，复用 G33 预乘重采样并加入 mask 权重，黑底口径复用 G27 composeStillAlphaBlackComposite），列出 §3.8 三处 SDK 迁移待四方确认。本阶段未运行新的定向探针；现状判定依据 557e8db2 实码与 G33 S8 / G34 S8 / G28 S6 既有断言。

---

## R2 修改与验证记录（2026-12-19，编码交付）

- **基线提交**：`9015f784`（`origin/feat/studio-foundation-20261125`，含 G33、G34 与 UI Batch 33）
- **实现摘要（按 4/4 过审方案 A 落地）**：
  1. `packages/studio_document/lib/s5_still_alpha_effects.dart`：`resampleStillAlphaWithEffects` 增加可选 `maskGray` / `maskWidth` / `maskHeight` / `invert` 参数（默认不传时与 G33 逐字节一致）；传入遮罩时在源坐标先计算联合透明度 `a_s = (A/255) · m` 再参与 `crop` / `transform2d` / `colorBasic` 重采样，恒等几何与色彩下退化为 G28 公式 `C' = round(A·m)`；
  2. `packages/studio_document/lib/s5_still_alpha_mask_effects.dart` 与 `packages/studio_document/lib/studio_document.dart`：新增并导出 `resampleStillAlphaMaskWithEffects` 入口，保持纯 Dart Web 安全（`WEB_SAFE_IMPORT_0_HITS`）；
  3. `packages/studio_sdk/lib/studio_sdk.dart`：`_applyClipMaskWithEffectsIfAny` 中透明 PNG 静帧路由至新增 `_applyStillAlphaMaskWithEffectsIfAny`，复用 G35 重采样与 G27 `composeStillAlphaBlackComposite`，透传原帧 `pts` / `startPts` / `timeBase` / `packetsRead`；不可判定透明度的格式仍 fail-closed 拒收 `UNSUPPORTED_EDIT_TECHNIQUE`，不透明静帧与视频片段维持 G34 路径不变；
  4. **§3.8 三处经 4/4 显式确认的非冻结 SDK 测试迁移**（迁移前回归确认仅此 3 处因现返回 `NO_ERROR` 而失败，`+24 -3`）：
     - `g28_still_alpha_clip_mask_preview_export_20261219_test.dart`（S6）
     - `g33_still_alpha_effects_preview_export_20261219_test.dart`（S8）
     - `g34_clip_mask_effects_preview_export_20261219_test.dart`（S8）
     三处均改为断言双侧 `NO_ERROR`、预览==导出逐字节一致，裁剪区/透明区/遮罩为 0 区全黑且可见区为 `[230, 40, 60]`（±1）。
- **先红后绿 TDD 与云端 Linux CPU 本机验证实证（仅限云端 Linux CPU 本机口径，不宣称六端真机或整体一致验收）**：
  - RED：`g35_still_alpha_mask_effects_20261219_test.dart` 编译失败（exit 1），`g35_still_alpha_mask_effects_preview_export_20261219_test.dart` 8/8 失败（exit 1）；
  - GREEN（文档全量回归，仓库根运行）：`dart test packages/studio_document/test/preview_export_consistency/` → **476/476 全绿**（含 G35 D1–D6 及 G26/G28/G33/G34）；
  - GREEN（SDK 定向回归）：`dart test --concurrency=1 --timeout 2x` 运行 G35 + G28 + G33 + G34 + G26 5 份 SDK 测试 → **43/43 全绿**；
  - Web 安全门禁（`s5_still_alpha_mask_effects.dart`、`s5_still_alpha_effects.dart`、`studio_document.dart` 对 `dart:io`/`dart:ffi`/`package:flutter`）：**`WEB_SAFE_IMPORT_0_HITS`**；
  - `dart analyze`：全部 3 个文档库文件、G35 文档/SDK 测试及 3 个迁移 SDK 测试均为 **`No issues found!`**；`studio_sdk.dart` 与基线 `9015f784` 同为 6 条既有 warning/info（0 新增）。
- **边界核实**：零触碰 `studio_editor_ui/`、`studio_peer_*`、`apps/`、`native/`、音频域、字幕导出域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；`push=DISABLED`，未推送。
