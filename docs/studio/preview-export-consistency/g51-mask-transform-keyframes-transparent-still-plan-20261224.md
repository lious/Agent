# PEC G51 纯文档规划 R1：clip mask 自身 transform 关键帧（G49 / G50 子集）+ 可解码透明静帧（G27 / G29 / G31），非转场腿的预览 == 导出一致（2026-12-24 Asia/Shanghai）

> **For agentic workers:** 编码阶段按任务逐项先红后绿推进，步骤使用 `- [ ]` 复选框。本规划须经 Studio开发 四方 4/4 审阅通过、且 PEC G50（`f244cadb`）经 4/4 复测合入主线后，方可基于最新主线开工。
>
> **状态**：R1 纯文档规划，提交 Studio开发 四方 4/4 审阅。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：规划工作区 `/workspace/studio-pec-g51-plan-20261224`（由 `/workspace/studio-pec-g50-code-20261224` 以 `--no-hardlinks` 克隆），分支 `jiujiu/pec-g51-plan-20261224`，基线 **`f244cadb`**（PEC G50 代码，尚未 4/4 合入）。已推送主线为 `53b80b4c`（PEC G49 合入）。下文实码行号均以 `f244cadb` 为准并经逐行核对；编码阶段在 G50 合入后的最新主线起分支，按符号名重新定位行号。
> **诚实口径**：**预览与导出整体仍然不一致（`previewExportConsistent` 仍为 `false`）。** 本刀只处理下述子集。仅云端 Linux CPU 本机验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema 改动、零新增第三方依赖。
> **核验方式**：R1 依据 `f244cadb` 实码与规格静态核对；未另写探针，未复跑测试。SDK 层现状以编码 RED 阶段实测为准并记录。

**Goal:** 在非转场腿上，放行「clip mask 自身 `transform` 关键帧（G49：同片段效果缺失 / 禁用 / 恒等且静态；G50：同片段 crop / transform2d / colorBasic 活跃，静态或 G13 动画）+ G27 / G29 / G31 解码子集的可解码透明静帧」，使预览（`previewTimelineAt` / 合成器）与真实导出（`encodeS1` 编码前 RGBA）逐字节一致，并保留静帧自身 alpha。

**Architecture:** 文档层零改动：G49 / G50 查询不区分素材类型，透明与否只在 SDK 采样时按 PNG 字节判定。SDK 只改两处静帧判定：`_applyKeyframedClipMaskIfAny`（G49 施加，`:2398–2411`）与 `_applyKeyframedClipMaskWithEffectsIfAny`（G50 施加，`:2237–2250`）。当静帧可解码且带透明时，改用 Dart 解码的直通 RGBA（原生帧会丢失静帧 alpha），按 G49 / G50 同一交付帧时间用 `clipMaskTransformAt` 求值 mask transform，然后分别复用 G40 的 `composeStillAlphaTransformedMaskCoverageLayer` / `composeStillAlphaTransformedMaskBlackComposite`（`:49`、`:92`）与 G42 的 `resampleStillAlphaTransformedMaskWithEffects`（`:60`）加 `composeStillAlphaBlackComposite`。不可判定 / 子集外静帧、尺寸不符、转场腿与隔离腿继续 fail-closed。

**Tech Stack:** Dart（纯 Dart、Web-safe）、`studio_document`、`studio_sdk`、`dart test`、`dart analyze`。

## Global Constraints
- 纯 Dart、Web-safe：不引入 `dart:io` / `dart:ffi` / Flutter 到 `studio_document` 文档层（本刀文档层零改动）。
- 零 schema、零 `native/`、零 UI、零字幕 / 音频 / 跨端改动；不改冻结测试。
- 不新增错误码；非法输入沿用既有错误码。
- 仅云端 Linux CPU 本机口径；整体 `previewExportConsistent` 仍为 `false`。
- 不推送、不合入、不触碰 `/workspace/agent-foundation-20261125` 或其他助手工作区。

---

## 0. 缺口确认与候选对比（`f244cadb`）

G50（`f244cadb`）之后，mask 自身 `transform` 关键帧仍有两类组合被拒绝：
- **可解码透明静帧**：G49 施加在 `packages/studio_sdk/lib/studio_sdk.dart:2398–2411` 拒绝，G50 施加在 `:2237–2250` 拒绝；G49 SDK S6 第 5 项（`g49_..._test.dart:818–831`）与 G50 SDK S6 第 1 项（`g50_..._test.dart:904–918`）断言两侧拒绝。
- **转场腿**：G49 施加 `:2380–2388`、G50 施加 `:2216–2225` 拒绝；准入辅助 `:2182–2191`、`:2348–2357` 在隔离腿上返回 false。

| 候选 | 现状锚点（`f244cadb`） | 可复用的既有路径 | 风险 / 改动面 | 结论 |
| --- | --- | --- | --- | --- |
| **A. mask transform 关键帧（G49 / G50 子集）+ 可解码透明静帧，非转场腿** | `studio_sdk.dart:2398–2411`（G49）、`:2237–2250`（G50）透明或不可判定静帧拒绝 | G40：`_applyStillAlphaTransformedMask` `:2833–2880`，像素函数 `s5_still_alpha_mask_transform.dart:49`、`:92`（恒等 transform 时分别委托 G28，逐字节一致）；G42：`_applyStillAlphaTransformedMaskWithEffectsIfAny` `:2668–2713`，像素函数 `s5_still_alpha_mask_transform_effects.dart:60`（恒等 maskTransform 委托 G35，恒等几何与颜色委托 G40）；G35：`_applyStillAlphaMaskWithEffectsIfAny` `:3096–3143`；解码 `packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart:124–127` `decodeStillAlphaPng` | 只需在 G49 / G50 施加函数的静帧判定处分流；像素算法零改动；静帧 alpha 前置判定已由 G49 / G50 准入辅助放行（见 §1.2） | **推荐** |
| B. mask transform 关键帧在转场腿上（隔离腿烘焙） | `studio_sdk.dart:2380–2388`、`:2216–2225` 拒绝 | G39 / G41 / G48 的隔离腿采样 | 隔离腿文档构建 `s5_upper_dissolve_layer.dart:70` 剥离本轨转场、`:74–77` 只把 opacity / transform2d / crop / colorBasic 替换为该帧静态求值而**不处理 mask 关键帧**；左把手区 `:123–136` 把 `timelineRange.start` 前移到采样帧，mask 关键帧按 `deliveryTime − clipStart` 求值会得到错误的本地时间；需改 `studio_document` 隔离腿构建并重审转场腿分类 | 改动面最大，留后 |

**A 内部两种切法对比（按 `f244cadb` 复用面核实）：**

| 切法 | 改动 | 迁移 | 评价 |
| --- | --- | --- | --- |
| A1. 只做透明静帧 + G49 | 只改 G49 施加 `:2398–2411` | 迁移 G49 S6 第 5 项 1 处 | 更小，但 G50 子集的透明静帧（`+ 活跃同片段效果`）仍拒绝，下一刀必然再碰同一处静帧判定逻辑、再迁移 G50 S6 第 1 项 |
| **A2. 透明静帧 + G49 与 G50 一起做** | 改 G49 施加 `:2398–2411` 与 G50 施加 `:2237–2250` 两处 | 迁移 G49 S6 第 5 项、G50 S6 第 1 项共 2 处 | 两处判定结构相同（同一「image → 读字节 → decodeStillAlphaPng → opaque」判断），G40 与 G42 像素函数都已接受任意非奇异 transform，且都对恒等 transform 做了逐字节委托；一次闭合「透明静帧 + mask transform 关键帧」的全部非转场组合，避免下一刀重复迁移 |

**结论**：选 **A2**。理由：
1. 像素复用面已经齐备。G46 / G47 已把透明静帧 + 静态 mask（含动画效果）纳入 G35 / G42 路径（G46 规划 §2.1、G47 规划 §2），G40 / G42 的静态 mask transform 版本也已稳定；G51 只是把「静态 mask transform」换成「按交付帧求值的 mask transform」，与 G49 / G50 对视频所做的替换完全同构。
2. 文档层零改动，G49 / G50 查询与 `isSkippableClipMask` 链（`s5_clip_mask.dart:178–200`）不动。
3. 规格依据：`docs/studio/spec/FULL-SPEC.md:306` 固定顺序「decode/color→source crop/mask→transform→clip effects→track composite」，`:311`「先 crop/mask 再 transform，alpha 和 RGB 同乘 coverage」，`:305`「内部 linear Rec.709 FP16、premultiplied alpha」「透明边缘无黑边」。G28 / G35 / G40 / G42 的静帧 alpha × mask coverage 合成已按此实现。
4. 转场腿（候选 B）继续 fail-closed。

## 1. 实码锚点（`f244cadb`）

### 1.1 文档层（本刀零改动，仅列出依据）
| 锚点 | 位置 | 含义 |
| --- | --- | --- |
| G49 查询 | `packages/studio_document/lib/s5_clip_mask_keyframes.dart:111` `clipMaskTransformKeyframesSpec` | 不检查素材类型；同片段效果活跃时 `:191–211` 拒绝 |
| G50 查询 | 同上 `:255` `clipMaskTransformKeyframesWithEffectsSpec` | 同片段效果不活跃时 `:337` 返回 null（交给 G49） |
| 求值 | 同上 `:394` `clipMaskTransformAt` | hold / linear 逐分量，端点 hold，半开 `[a, b)` |
| 整段非奇异检查 | G49 `:220–242`；G50 `:366–385` | 任一交付帧奇异则整段拒绝，G51 沿用 |
| 可跳过 mask 回退链 | `packages/studio_document/lib/s5_clip_mask.dart:178–200` | G49 在 `:181–185`，G50 为链尾 `:191–196` |
| G40 像素 | `packages/studio_document/lib/s5_still_alpha_mask_transform.dart:49` coverage、`:92` 黑底 | 恒等 transform 分别在 `:60–70`、`:105–116` 委托 G28 |
| G42 像素 | `packages/studio_document/lib/s5_still_alpha_mask_transform_effects.dart:60` | `:80–92` 恒等 maskTransform 委托 G35；效果取逐帧 `transform2d` / `rasterEffects` |
| 导出 | `packages/studio_document/lib/studio_document.dart:116–117` | G40 / G42 像素函数已由 barrel 导出，SDK 经 `:43` 引入 |

### 1.2 SDK 层（`packages/studio_sdk/lib/studio_sdk.dart`）
| 锚点 | 位置 | 含义 |
| --- | --- | --- |
| 采样顺序 | `:3709–3716` `_applyStillAlphaIfAny` → `:3717–3727` `_applyClipMaskIfAny` | 静帧 alpha 前置判定先于 mask 施加 |
| G33 前置判定 | `:1424–1432` 调 `stillImageAlphaEffectsEligible`；捕获后 `:1436–1450` 由 `_clipMaskTransformKeyframesAdmitted`（`:1439`）与 `_clipMaskTransformKeyframesWithEffectsAdmitted`（`:1445`）放行 | G49 / G50 片段不会在此被拒 |
| G27 前置判定 | `:1486–1494` 调 `stillImageAlphaEligible`（`s5_still_image_alpha.dart:24`，`:37` 调 `clipMaskSpec`，mask 关键帧非空时抛错）；捕获后 `:1497–1523` 的放行列表含 G49（`:1500`）与 G50（`:1506`）准入辅助 | 同上 |
| G28 分支 | `:1640–1691` `_applyStillAlphaMaskIfAny`：`:1650–1658` 调 `stillImageAlphaMaskEligible`（`s5_still_image_alpha.dart:118`，`:131` 调 `clipMaskSpec`）；捕获后 `:1663–1689` 放行列表含 G49（`:1666`）与 G50（`:1672`），`:1690` 原样返回帧 | G49 / G50 片段到达 `_applyClipMaskIfAny` 时仍是原生帧，不会被 G28 预先乘 mask，也不会设置 `_g28HandledFrame`（`:1751`），故 `:1768–1772` 的跳过不会触发 |
| 准入辅助 | G50 `:2176–2197`、G49 `:2342–2363` | 只看 mask 查询与转场腿 / 隔离腿，不看素材透明度；G51 无需改 |
| G50 分支 | `:1897–1914` | 命中 G50 查询后进入 `:2206` 施加 |
| G49 分支 | `:1918–1930` | 命中 G49 查询后进入 `:2370` 施加 |
| **G50 静帧判定** | `:2226–2250`：`:2237` `kind == 'image'`；`:2243` `decodeStillAlphaPng`；`:2244–2246` 不透明度判定；`:2247–2249` 非不透明即 `UNSUPPORTED_EDIT_TECHNIQUE` | **G51 改动点 1** |
| G50 交付帧求值 | `:2271–2279` | `fps.quantize(time, floor) − clip.timelineRange.start` |
| G50 效果前源帧 | `:2289–2297` `previewAssetSource(…, layerCoverage: true)` | 原生源帧，不含静帧 alpha，透明静帧不能走这里 |
| G50 重采样 | `:2298–2311` `resampleMaskedSourceWithEffects(…, maskTransform: 恒等 ? null : transform)`；黑底 YUV420 往返 `:2313–2328` | 仅视频 / 不透明静帧 |
| **G49 静帧判定** | `:2389–2412`：`:2398` `kind == 'image'`；`:2404` `decodeStillAlphaPng`；`:2405–2407` 不透明度判定；`:2408–2410` 非不透明即拒绝 | **G51 改动点 2** |
| G49 交付帧求值 | `:2433–2441` | 同上时间基准 |
| G49 像素 | 恒等 `:2452–2471`（G26 路径）、非恒等 `:2472–2493`（G36 路径） | 仅视频 / 不透明静帧 |
| 转场腿 / 隔离腿拒绝 | G50 `:2216–2225`；G49 `:2380–2388` | G51 不改，透明静帧转场腿继续拒绝 |
| G40 施加 | `:2833–2880`：mask 缓存与尺寸校验 `:2840–2848`；coverage `:2849–2859`；黑底 `:2860–2870` | G51 复用其像素调用形态 |
| G42 施加 | `:2668–2713`：mask 尺寸校验 `:2675–2683`；重采样 `:2684–2695`；coverage 直接返回 `:2696–2697`；黑底 `composeStillAlphaBlackComposite` `:2698–2703` | G51 复用 |
| G40 / G42 透明静帧准入条件 | G38 路径 `:2587–2592`；G36 路径 `:2919–2924` | `img != null && img.hasTransparency && img.width == frame.width && img.height == frame.height` |
| 解码器 | `packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart:124–127` | 子集外返回 null；子集内损坏抛 `UNSUPPORTED_EDIT_TECHNIQUE` |
| 不透明 PNG 判定 | `studio_sdk.dart:3147` `_isOpaqueNoTrnsPng` | 解码为 null 时判断是否不透明无 tRNS PNG |
| 隔离腿标记 | `:1252–1262`、`:3271–3280`、`:5936–5945` | G51 在隔离腿上一律拒绝 |

## 2. 范围与非目标

### 2.1 G51 纳入
- 单个启用的 clip mask，自身 keyframes 非空且每个关键帧 `param == 'transform'`，满足 G49 全部校验。
- 同片段 crop / transform2d / colorBasic：缺失 / 禁用 / 恒等且静态（G49 子集），**或**活跃的非恒等静态 / G13 准入 hold / linear 关键帧（G50 子集）。
- 素材为 G27 / G29 / G31 解码子集的可解码透明静帧（`decodeStillAlphaPng` 非 null 且 `hasTransparency == true`），且解码尺寸等于帧尺寸。
- 单轨（黑底模式），以及多轨底层可见轨与上层轨（coverage 模式）。
- 静态 `invert`；静态或动画 opacity（沿用既有逐帧 `opacityQ16`）。
- 片段**不是任何转场的腿**，且本次采样不是隔离腿采样。

### 2.2 保持 fail-closed（非目标）
- 透明静帧 + mask transform 关键帧位于转场腿（单轨、多轨底层、上层轨；窗内与窗外）或隔离腿采样：`UNSUPPORTED_EDIT_TECHNIQUE`（转场腿判定先于静帧判定执行）。
- 不可判定透明度的静帧（`decodeStillAlphaPng` 为 null 且不是不透明无 tRNS PNG）、子集内损坏 PNG、`originalBlobHash` 缺失：维持 `UNSUPPORTED_EDIT_TECHNIQUE`。
- 解码尺寸 ≠ 帧尺寸的透明静帧、mask 尺寸 ≠ 帧尺寸：`UNSUPPORTED_EDIT_TECHNIQUE`。
- `invert` / `blobHash` 关键帧、混合 param、非法关键帧、奇异关键帧或奇异中间交付帧：现状与错误码不变。
- 同片段效果关键帧非法：保留 G13 错误码。
- 双 mask、缺失 blob（`REF_NOT_FOUND`）、role 不符（`RESOURCE_ROLE_MISMATCH`）、损坏 mask（`MASK_MEDIA_UNSUPPORTED`）：现状不变。
- 单轨实时播放：不在范围。

## 3. 方案对比与选型

### 3.1 方案 A（推荐）：在 G49 / G50 施加函数的静帧判定处分流到 G40 / G42 静帧 alpha 像素路径
1. **G49 施加（`_applyKeyframedClipMaskIfAny`，`:2398–2411`）**：静帧判定改为三分支：
   - 不透明（现状判定）→ 继续既有 G49 路径；
   - `img != null && img.hasTransparency && img.width == frame.width && img.height == frame.height` → 记为 G51 透明静帧，跳过 `previewAssetSource`，在交付帧求值（`:2433–2441`）与 mask 解码、尺寸校验（`:2442–2450`）之后，用 `img.rgba` 调用：
     - `layerCoverage` → `composeStillAlphaTransformedMaskCoverageLayer(…, transform: 求值矩阵, invert: spec.invert)`；
     - 黑底 → `composeStillAlphaTransformedMaskBlackComposite(…, transform: 求值矩阵, opacityQ16: point.opacityQ16, invert: spec.invert)`；
     - 不做 YUV420 往返（与 G40 `_applyStillAlphaTransformedMask` 一致）；
   - 其余（不可判定、尺寸不符）→ 维持 `UNSUPPORTED_EDIT_TECHNIQUE`。
   - 求值矩阵为恒等时直接传恒等矩阵：G40 两个函数在恒等时委托 G28（`s5_still_alpha_mask_transform.dart:60–70`、`:105–116`），与透明静帧 + 恒等 mask（G28）逐字节一致，无需像视频路径那样另选函数。
2. **G50 施加（`_applyKeyframedClipMaskWithEffectsIfAny`，`:2237–2250`）**：同样三分支；透明静帧分支在交付帧求值（`:2271–2279`）与 mask 校验（`:2280–2288`）之后，不取 `:2289–2297` 的原生源帧，改用：
   - `coverage = resampleStillAlphaTransformedMaskWithEffects(rgba: img.rgba, …, maskTransform: 求值矩阵, invert: spec.invert, transform2d: point.transform2d, rasterEffects: point.rasterEffects)`；
   - `layerCoverage` → 直接返回 coverage；黑底 → `composeStillAlphaBlackComposite(rgba: coverage, …, opacityQ16: point.opacityQ16)`（同 G42 `:2696–2703`）；
   - 不做 YUV420 往返（G42 静帧路径不做；`:2313–2328` 的往返只用于视频 / 不透明静帧）。
   - 求值矩阵为恒等时直接传恒等矩阵：G42 函数在恒等 maskTransform 时委托 G35（`s5_still_alpha_mask_transform_effects.dart:80–92`），与透明静帧 + 恒等 mask + 效果（G35 / G46）逐字节一致。G50 视频路径「恒等时传 `maskTransform: null`」的写法只适用于 `resampleMaskedSourceWithEffects`，不照搬到 G42 函数。
3. **文档层、准入辅助、静帧 alpha 前置判定、G49 / G50 分支入口、转场腿判定：零改动。**
- 优点：像素算法零改动；视频 / 不透明静帧路径逐字节不变；预览与导出共用同一采样入口、同一静帧解码、同一 mask 求值。

### 3.2 方案 B（备选）：只做透明静帧 + G49（A1）
改动更小，但 G50 S6 第 1 项继续拒绝，下一刀仍需回到同一判定处并迁移该断言；两处判定结构相同，拆开做会重复 RED / GREEN 与回归。除非四方认为应保持每刀只迁移 1 处断言，否则不选。

### 3.3 方案 C（放弃）：在隔离腿烘焙阶段处理转场腿
即候选 B，需改 `studio_document` 隔离腿构建并修正把手区时间原点，超出本刀最小范围，放弃。

## 4. 既有测试迁移审计

| 层 | 文件 | 位置（`f244cadb`） | 夹具 | 处理 |
| --- | --- | --- | --- | --- |
| sdk | `packages/studio_sdk/test/preview_export_consistency/g49_mask_transform_keyframes_preview_export_20261224_test.dart` | S6 第 5 项 `:818–831`，断言 `:831` `await expectBothRefused('s6_tstill', w5);`；S6 标题 `:762` | 透明静帧（`alpha: 128`）+ mask transform 关键帧（translateX 0 → 8 linear），断言预览与导出均 `UNSUPPORTED_EDIT_TECHNIQUE` | **需迁移 1 处**：改为三路逐字节一致（`_assertThreeWayParity`），并断言画面随时间变化、透明区保留静帧 alpha；在 S6 标题与用例旁标注「PEC G51 migration」 |
| sdk | `packages/studio_sdk/test/preview_export_consistency/g50_mask_transform_keyframes_effects_preview_export_20261224_test.dart` | S6 第 1 项 `:904–918`，断言 `:918` `await expectBothRefused('s6_tstill', w1);`；S6 标题 `:888` | 透明静帧（`alpha: 128`）+ 非恒等静态 crop（`left: 0.1`）+ mask transform 关键帧，断言两侧拒绝 | **需迁移 1 处**（仅 A2）：同上改为三路一致并断言随时间变化、透明区保留；标注「PEC G51 migration」。若四方选 A1，则此项不迁移 |
| sdk | `packages/studio_sdk/test/preview_export_consistency/g40_transparent_still_mask_transform_preview_export_20261219_test.dart` | `:1053–1062` | 「Mask keyframes」夹具 `param: 'invert'`（`:1061`） | 不迁移，继续拒绝 |
| sdk | `packages/studio_sdk/test/preview_export_consistency/g42_transparent_still_mask_transform_effects_preview_export_20261219_test.dart` | `:992–1004` | 「Mask keyframes refused」夹具 `param: 'invert'`（`:1002`） | 不迁移，继续拒绝 |

其余测试：`packages/*/test` 中构造 mask 自身 `transform` 关键帧的只有 G49 与 G50 的两份 SDK 测试（`.dart` 中出现 mask transform 关键帧辅助 `_mkf(` 的文件仅此两份）与两份文档层测试；文档层 G49 / G50 测试不涉及素材透明度。G26–G48 的「mask keyframes」旧夹具均为 `param: 'invert'`。编码回归阶段须实测 `studio_document` PEC 全套与 `studio_sdk` G34–G50 全套；若出现其他受影响旧断言，补记并标注「PEC G51 migration」，且不得改动冻结测试。

## 5. 严格先红后绿 TDD 验收计划

### 5.1 文档层
- 文档层零改动，不新增文档层测试；以 `studio_document` PEC 全套回归（基线 `549/549`）确认 G49 / G50 查询与回退链不变。

### 5.2 SDK 端到端 S1–S8（新增 `packages/studio_sdk/test/preview_export_consistency/g51_mask_transform_keyframes_transparent_still_preview_export_20261224_test.dart`；三路一致指合成器预览 == `previewTimelineAt` == 真实 `exportVideo` `encodeS1` 的 `preEncoderRgbaDiagnostic`；`--concurrency=1`）
- [ ] **S1**：单轨可解码透明静帧 + mask translateX linear 关键帧（G49 子集）：多个交付帧三路一致、随时间变化，透明区保留静帧 alpha（输出 alpha 为静帧 alpha × mask coverage，黑底模式下合成为黑底）。
- [ ] **S2**：透明静帧 + 非恒等静态 mask 基底 + 旋转 / 缩放 mask 关键帧（含 hold 段）+ `invert = true`；G27 / G29 / G31 中至少两种解码子集（如 RGBA 与调色板 / tRNS）。
- [ ] **S3**：透明静帧 + mask transform 关键帧 + 活跃同片段效果（G50 子集）：非恒等静态 crop，以及动画 transform2d / colorBasic 关键帧；多轨底层可见轨与上层轨（coverage），下层在透明区与遮罩区透出。
- [ ] **S4**：退化一致：常量非恒等 mask 关键帧 + 透明静帧逐字节等于对应静态 G40 输出；常量非恒等 mask 关键帧 + 活跃效果 + 透明静帧逐字节等于对应静态 G42 / G47 输出；mask 求值恰为恒等的帧逐字节等于 G28（无效果）或 G35 / G46（有效果）输出；不透明静帧 + mask transform 关键帧逐字节等于 G49 / G50 输出。
- [ ] **S5**：mask 关键帧首帧前 / 末帧后 hold；效果关键帧端点 hold；关键帧恰在交付帧上。
- [ ] **S6**：fail-closed：不可判定透明度静帧、解码尺寸 ≠ 帧尺寸的透明静帧、invert / blobHash 关键帧、奇异中间帧、mask 尺寸不符、损坏 mask、非法效果关键帧，预览与导出同码拒绝（子集内损坏 PNG 记录实测错误码）。
- [ ] **S7**：转场腿：单轨 dissolve / wipe，多轨底层与上层轨，窗内与窗外；透明静帧 + mask transform 关键帧（含 G50 子集活跃效果）均两侧同码拒绝（重点验证上层轨隔离腿不被放行）。
- [ ] **S8**：节目音频 PCM 逐字节一致（有 / 无「透明静帧 + mask transform 关键帧」，含 G50 子集），并打印 `G51_S8_PCM_BYTES`。

### 5.3 迁移与回归
- [ ] 迁移 G49 SDK S6 第 5 项（`:818–831`）与 G50 SDK S6 第 1 项（`:904–918`），标注「PEC G51 migration」。
- [ ] `studio_document` PEC 全套通过（基线 `549/549`）。
- [ ] `studio_sdk` G34–G50 全套通过（含迁移后的 G49 / G50），加新增 S1–S8。
- [ ] `dart analyze` 对改动文件无新增诊断。
- [ ] 先红：S1–S5 与迁移后的两处断言在基线上失败；S6–S7 预期先通过。RED / GREEN 输出记入本文档实测留证小节。

## 6. 文件结构与任务拆分（编码阶段，须待本规划 4/4 通过且 G50 合入后开始）
- 修改 `packages/studio_sdk/lib/studio_sdk.dart`：仅 G49 施加 `:2398–2411` 与 G50 施加 `:2237–2250` 的静帧判定及其透明静帧分流（含对应像素调用）。
- 新增上述 SDK 测试文件；迁移 G49 SDK S6 第 5 项与 G50 SDK S6 第 1 项。
- `packages/studio_document/` 零改动。
- [ ] Task 1：SDK S1–S8 先红 → 实现 G49 / G50 透明静帧分流 → 迁移两处旧断言 → 后绿。
- [ ] Task 2：全量回归、analyze、记录实测留证、提交并送 4/4 复测。

## 7. 边界与红线
- 零触碰 `native/`、`schemas/`、`LICENSE.core`、`docs/implementation/`、`studio_editor_ui/`、`studio_peer_*`、`apps/`、字幕 / 音频 / 跨端域与冻结测试；本提交只新增本文档。
- 不触碰其他助手工作区与 `/workspace/agent-foundation-20261125`；不推送、不合入。
- 仅云端 Linux CPU 本机口径；`previewExportConsistent` 整体仍为 `false`。

## 8. 待四方审阅的问题
1. 是否同意 G51 选候选 A（mask transform 关键帧 + 可解码透明静帧，非转场腿），把转场腿（候选 B）留作后续？
2. A 内部是否同意 A2（透明静帧 + G49 与 G50 一起做，迁移 G49 S6 第 5 项 `:818–831` 与 G50 S6 第 1 项 `:904–918` 共 2 处），而不是 A1（只做 G49，迁移 1 处）？
3. 透明静帧分支求值矩阵为恒等时直接把恒等矩阵传给 G40 / G42 函数（由其内部委托 G28 / G35），而不沿用 G50 视频路径的 `maskTransform: null` 写法，是否可接受？
4. 透明静帧分支不做黑底模式的 YUV420 往返（与 G40 / G42 静帧路径一致），是否可接受？
5. 解码尺寸 ≠ 帧尺寸的透明静帧继续 `UNSUPPORTED_EDIT_TECHNIQUE`（与 G40 / G42 准入条件一致），是否可接受？

## 9. 修改记录
| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R1 | 2026-12-24 | 基于 `f244cadb` 实码静态核对，对比候选 A（透明静帧）与 B（转场腿），并对比 A1 / A2；推荐 A2（G49 / G50 施加函数静帧判定分流到 G40 / G42 静帧 alpha 路径，文档层零改动）；列出迁移清单（2 处）、SDK S1–S8 TDD 计划及待审问题。 |
| R1 实施 | 2026-12-24 | 4/4 审阅通过后基于 `56b026c8` 按 A2 先红后绿实施：SDK 两处静帧判定分流到 G40 / G42 静帧 alpha 路径，迁移 G49 S6 第 5 项与 G50 S6 第 1 项；S7 静帧 wipe 腿按既有行为对齐为 `HANDLE_UNAVAILABLE`；RED `+1 -7`，GREEN G51 `8/8`，详见 `10。 |

## 10. 实施留证（PEC G51 TDD 代码，2026-12-24 Asia/Shanghai）

- **审阅结论**：R1（规划提交 `16a6a4f7`）经 Studio开发 四方 4/4 审阅通过（字幕导出、美术设计、跨端、音频），5 点待审问题全部同意：候选 A、A2（G49 + G50 一起做，迁移 2 处）、恒等矩阵直接传入 G40 / G42、黑底不做 YUV420 往返、解码尺寸 ≠ 帧尺寸继续拒绝。
- **编码基线**：`56b026c8`（PEC G50 合入后主线）；工作区 `/workspace/studio-pec-g51-code-20261224`，分支 `jiujiu/pec-g51-mask-transform-keyframes-transparent-still-code-20261224`，`push=DISABLED`，未推送、未合入。
- **实现**：仅改 `packages/studio_sdk/lib/studio_sdk.dart` 两处静帧判定（G50 施加、G49 施加）。可解码透明静帧且解码尺寸 == 帧尺寸时记录 Dart 解码直通 RGBA，在交付帧求值与 mask 尺寸校验之后：G49 子集调用 `composeStillAlphaTransformedMaskCoverageLayer` / `composeStillAlphaTransformedMaskBlackComposite`（G40），G50 子集调用 `resampleStillAlphaTransformedMaskWithEffects`（G42），黑底再 `composeStillAlphaBlackComposite`；求值矩阵为恒等时直接传恒等矩阵；黑底不做 YUV420 往返。不可判定静帧、解码尺寸 ≠ 帧尺寸透明静帧、转场腿 / 隔离腿判定不变。`studio_document` 零改动。
- **迁移（恰 2 处，均标注「PEC G51 migration」）**：G49 SDK S6 第 5 项、G50 SDK S6 第 1 项由两侧拒绝改为三路逐字节一致，并断言随时间变化、与同夹具不透明静帧输出不同（静帧 alpha 保留）。

### 10.1 RED（生产代码未改，`56b026c8`）
- `dart test -j 1` G51 新测试：退出码 `1`，`+1 -7: Some tests failed.`
- S1–S5、S8 失败：`UNSUPPORTED_EDIT_TECHNIQUE`（G49 施加透明静帧拒绝处）。
- S6 失败：损坏 mask 在基线先命中透明静帧前置拒绝，返回 `UNSUPPORTED_EDIT_TECHNIQUE` 而非 `MASK_MEDIA_UNSUPPORTED`；GREEN 后 mask 解码生效，返回 `MASK_MEDIA_UNSUPPORTED`。其余 S6 项两侧均为 `UNSUPPORTED_EDIT_TECHNIQUE`（非法效果关键帧为 `KEYFRAME_NOT_ON_FRAME`）。
- S7 对齐：静帧 wipe 转场腿（单轨 wipe、多轨上层 wipe）在窗外 / 窗内预览与导出均返回 `HANDLE_UNAVAILABLE`，与 G40 S7、G41、G43–G45 记录的静帧 wipe 行为一致；测试对这两条腿断言 `HANDLE_UNAVAILABLE`（仍为两侧同码拒绝），其余转场腿（单轨 dissolve、多轨底层 dissolve、多轨上层 dissolve）断言 `UNSUPPORTED_EDIT_TECHNIQUE`。对齐后 S7 在 RED 即通过。

### 10.2 GREEN（云端 Linux CPU 本机）
- `dart analyze`：`studio_sdk.dart` 共 6 条既有诊断（5 warning + 1 info），与 `56b026c8` 相同，零新增；G51 / G49 / G50 测试文件 `No issues found!`。
- `studio_document` PEC 全套：`+549: All tests passed!`（零迁移）。注：按 `(cd packages/studio_document && dart test ...)` 运行时，部分旧测试以相对路径 `fixtures/project/local-video.json` 读取仓库根夹具，因工作目录不对而 `PathNotFoundException`（`+426 -123`，与本刀无关）；从仓库根运行，或在 `packages/studio_document` 临时链接 `../../fixtures` 后运行（随后删除），均为 `549/549`。
- `studio_sdk`：G51 S1–S8 `+8: All tests passed!`，`G51_S8_PCM_BYTES=384000`；G50 `8/8`（`G50_S8_PCM_BYTES=384000`）；G49 `8/8`（`G49_S8_PCM_BYTES=384000`）；G42 `8/8`；G40 `8/8`；G35 `8/8`；G28 `9/9`。
- S6 GREEN 实测：损坏透明静帧两侧均为 `FFMPEG_ERROR:Generic error in an external library`（两侧同码拒绝）。
- S7 GREEN 实测：单轨 dissolve、多轨底层 dissolve、多轨上层 dissolve 窗外 / 窗内 / 导出均 `UNSUPPORTED_EDIT_TECHNIQUE`；单轨 wipe、多轨上层 wipe 均 `HANDLE_UNAVAILABLE`。
- 边界：`git diff --name-only 56b026c8` 仅本文档、`packages/studio_sdk/lib/studio_sdk.dart`、G49 测试、G50 测试、G51 新测试共 5 个文件。

### 10.3 诚实口径
仅云端 Linux CPU 本机静态分析与单测口径；不宣称六端真机、UI 接线或发行验收。**整体 `previewExportConsistent` 仍为 `false`。**
