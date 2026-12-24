# PEC G52 纯文档规划 R1：clip mask 自身 transform 关键帧（G49 / G50 子集）在转场腿上的预览 == 导出一致（隔离腿逐帧烘焙 + 窗外帧放行，2026-12-24 Asia/Shanghai）

> **For agentic workers:** 编码阶段按任务逐项先红后绿推进，步骤使用 `- [ ]` 复选框。本规划须经 Studio开发 四方 4/4 审阅通过、且 PEC G51（`44b63251`）经 4/4 复测合入主线后，方可基于最新主线开工。
>
> **状态**：R1 纯文档规划，提交 Studio开发 四方 4/4 审阅。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：规划工作区 `/workspace/studio-pec-g52-plan-20261224`（由 `/workspace/studio-pec-g51-code-20261224` 以 `--no-hardlinks` 克隆），分支 `jiujiu/pec-g52-plan-20261224`，基线 **`44b63251`**（PEC G51 代码，尚未合入）。已推送主线为 `56b026c8`（PEC G50 合入）。下文实码行号均以 `44b63251` 为准并经逐行核对；编码阶段在 G51 合入后的最新主线起分支，按符号名重新定位行号。
> **诚实口径**：**预览与导出整体仍然不一致（`previewExportConsistent` 仍为 `false`）。** 本刀只处理下述子集。仅云端 Linux CPU 本机验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema 改动、零新增第三方依赖。
> **核验方式**：R1 依据 `44b63251` 实码与规格静态核对；未另写探针，未复跑测试。SDK 层现状（尤其上层轨窗外帧的实际错误码）以编码 RED 阶段实测为准并记录。

**Goal:** 放行「clip mask 自身 `transform` 关键帧（G49：同片段效果缺失 / 禁用 / 恒等且静态；G50：同片段 crop / transform2d / colorBasic 活跃，静态或 G13 动画）位于转场腿」的组合，覆盖窗内帧与窗外帧、单轨与多轨（底层可见轨、上层轨）、左腿 / 右腿 / 双腿，以及静态 mask transform 转场腿已经支持的素材组合（视频、不透明静帧、dissolve 腿上的可解码透明静帧），使预览（`previewTimelineAt` / 合成器）与真实导出（`encodeS1` 编码前 RGBA）逐字节一致。

**Architecture:** 两处改动，零像素算法改动。
1. **窗内帧（隔离腿烘焙）**：`projectJsonWithIsolatedTransitionLeg`（`packages/studio_document/lib/s5_upper_dissolve_layer.dart:79`）是单轨、多轨底层与上层轨全部隔离腿采样的共同构建点（SDK `studio_sdk.dart:3363`，帧源 `s1_native_cpu_frame_source.dart:416` 起 18 处）。在此把腿片段上已准入的 G49 / G50 mask 按**原片段本地时间**求值为该交付帧的静态矩阵，写回 `parameters.transform` 并清空 `keyframes`。隔离腿文档随后就是「静态 mask transform（恒等或非恒等）± 静态同片段效果」的腿，直接复用 G30 / G32 / G37 / G39 / G41 / G43 / G45 / G48 已验证的转场腿路径。SDK 隔离腿守卫 `isIsolatedTransitionLeg` **不放宽**：烘焙后隔离腿上已无 mask 关键帧，G49 / G50 施加不会被命中。
2. **窗外帧（普通单片段采样）**：转场腿在窗外不经过隔离腿构建，而是按普通单片段路径采样；G49 / G50 施加（`studio_sdk.dart:2217–2225`、`:2427–2434`）与准入辅助（`:2183–2191`、`:2395–2403`）目前因「片段是转场腿」而拒绝。窗外帧不扩展片段范围，`timelineRange.start` 未变，本地时间 `deliveryTime − clipStart` 正确，因此只需在**非隔离腿**采样中不再因「是转场腿」拒绝，沿用 G49 / G50 / G51 的非转场像素路径。

**Tech Stack:** Dart（纯 Dart、Web-safe）、`studio_document`、`studio_sdk`、`dart test`、`dart analyze`。

## Global Constraints
- 纯 Dart、Web-safe：`studio_document` 文档层不引入 `dart:io` / `dart:ffi` / Flutter。
- 零 schema、零 `native/`、零 UI、零字幕 / 音频 / 跨端改动；不改冻结测试。
- 不新增错误码；非法输入沿用既有错误码。
- 不放宽 `isIsolatedTransitionLeg` 守卫：任何仍带 mask 关键帧的隔离腿继续拒绝。
- 仅云端 Linux CPU 本机口径；整体 `previewExportConsistent` 仍为 `false`。
- 不推送、不合入、不触碰 `/workspace/agent-foundation-20261125` 或其他助手工作区。

---

## 0. 缺口确认与候选对比（`44b63251`）

G51（`44b63251`）之后，mask 自身 `transform` 关键帧仍被拒绝的组合：
- **转场腿**（窗内与窗外）：G49 施加 `studio_sdk.dart:2427–2434`、G50 施加 `:2217–2225`；准入辅助 `:2394–2403`、`:2182–2191`。G49 S7（`g49_..._test.dart:904–952`）、G50 S7（`g50_..._test.dart:1027–1082`）、G51 S7（`g51_..._test.dart:1335–1481`）断言两侧拒绝。
- **mask 尺寸 ≠ 帧尺寸**：G50 施加 `:2298–2300`、G49 施加 `:2506–2508`，以及静态路径 `:2704`、`:2775`、`:2940`、`:3037`、`:3127`、`:3206` 与文档层像素函数（如 `s5_clip_mask.dart:257`、`s5_clip_mask_transform.dart:165`）。

| 候选 | 现状锚点（`44b63251`） | 可复用的既有路径 | 风险 / 改动面 | 结论 |
| --- | --- | --- | --- | --- |
| **A. mask transform 关键帧在转场腿上** | 见上「转场腿」 | 隔离腿构建已把 opacity / transform2d / crop / colorBasic 烘焙为该帧静态值（`s5_upper_dissolve_layer.dart:46–51`、`:74–77`、`:239–243`、`:295–308`）；静态 mask transform 转场腿已覆盖 dissolve 与 8 类非 dissolve（G39 S4）、不透明静帧（G39 S5）、多轨底层与上层（G39 S6）、dissolve 腿透明静帧（G45）、动画同片段效果（G48） | 需处理左把手区 `timelineRange.start` 前移（`:123–136`），并补齐窗外帧放行；像素零改动 | **推荐** |
| B. mask 尺寸 ≠ 帧尺寸（非转场腿） | 见上「mask 尺寸」 | 无 | 规格 `docs/studio/spec/FULL-SPEC.md:311` 写「mask 为灰度线性 coverage，尺寸/变换固定绑定原图坐标」，未规定尺寸不等时的缩放 / 对齐规则；需新定义重采样语义并改多处像素函数，存在规格歧义 | 不选，留待规格澄清 |

**A 内部两种切法对比（按 `44b63251` 复用面核实）：**

| 切法 | 范围 | 迁移 | 评价 |
| --- | --- | --- | --- |
| A1. 只做视频 / 不透明静帧转场腿 | 透明静帧转场腿继续拒绝 | 迁移 G49 S7、G50 S7 | 烘焙发生在文档层，构建隔离腿时不判断素材透明度；要让透明静帧继续拒绝，须在 SDK 隔离腿采样里新增「烘焙前是否带 mask 关键帧」的识别，反而增加改动。且 G51 S7 的 dissolve 透明静帧腿会继续拒绝，下一刀仍要回到同一处 |
| **A2. 静态 mask transform 转场腿已支持的全部组合** | 视频 + 不透明静帧 + dissolve 腿可解码透明静帧；G49 与 G50 子集；dissolve 与非 dissolve（透明静帧非 dissolve 腿沿用既有 `HANDLE_UNAVAILABLE`） | 迁移 G49 S7、G50 S7、G51 S7 共 3 处 | 烘焙后隔离腿与对应静态腿文档完全同构，透明与否、dissolve 与否全部由既有路径判定（`_clipAllowsTransparentStillMaskTransform` `studio_sdk.dart:2883–2890`、`_isolatedLegIsDissolveOnly` `:2894–2922`、dissolve 隔离腿 `allowTransparentStillMaskTransform: true` `:3295` / `:3304`）；无需新增判定 |

**结论**：选 **候选 A / A2**。理由：
1. 复用面齐备：隔离腿构建已有「逐帧烘焙为静态值」的先例（G17 对效果关键帧，G48 依赖它处理动画同片段效果），mask 关键帧只是同一模式的延伸。
2. 共同构建点唯一：`projectJsonWithIsolatedTransitionLeg` 覆盖 SDK 内部隔离腿（`studio_sdk.dart:3363`）与多轨上层轨各转场的隔离腿（`s1_native_cpu_frame_source.dart:416`、`:424` 等 18 处），一处烘焙即覆盖全部窗内形态。
3. 规格依据：`FULL-SPEC.md:306` 固定顺序「decode/color→source crop/mask→transform→clip effects→track composite」；`:300` 转场 handles 与窗口定义；`:277` 关键帧区间外 hold 端值、线性插值；`:229` Keyframe 模型（mask 在 type 注册表中）。
4. 候选 B 规格有歧义，不选。

## 1. 实码锚点（`44b63251`）

### 1.1 文档层
| 锚点 | 位置 | 含义 |
| --- | --- | --- |
| 隔离腿构建 | `packages/studio_document/lib/s5_upper_dissolve_layer.dart:79` `projectJsonWithIsolatedTransitionLeg` | **G52 改动点 1** |
| 腿片段副本 | `:105` | 目标片段浅拷贝 |
| 原始起点 / 终点 | `:109–111` `tlStart`；`:115` `tlEnd` | 左把手扩展前的原始起点，G52 以此为 mask 本地时间原点 |
| 左把手扩展 | `:123–136`（`:133` `tlStart = targetStart`） | 采样帧在片段起点之前时，起点前移、时长加长；若按扩展后的起点算本地时间会错 |
| 右把手扩展 | `:137–143` | 只加长时长，不改起点 |
| 移除本轨转场 | `:211–220` | 隔离腿文档中片段不再是转场腿 |
| 效果烘焙集合 | `:46–51` | opacity / transform2d / crop / colorBasic；**mask 不在其中** |
| mask 原样保留 | `:234–248`（`:245–247` 记入 `clipEffectIds`，`:248` 原样加入） | 当前 mask 关键帧原样进入隔离腿 |
| 静态效果写回 | `:295–308` | 由 `leg.rasterEffects` / `leg.transform2d` 写静态值 |
| effectIds 排序写回 | `:325` | |
| 校验 | `:385` `ProjectDocument.fromJson(d)` | fail-closed |
| G49 查询 | `packages/studio_document/lib/s5_clip_mask_keyframes.dart:111` | 含整段非奇异检查 `:224–242` |
| G50 查询 | 同上 `:255` | 含整段非奇异检查 `:366–385` |
| 求值 | 同上 `:394` `clipMaskTransformAt` | 首帧前 / 末帧后 hold 端值，半开 `[a, b)` |
| 静态查询拒绝关键帧 | `packages/studio_document/lib/s5_clip_mask.dart:73–74`（`keyframes` 非空即拒绝） | 烘焙清空关键帧后静态查询可准入 |
| 多轨单轨副本保留本轨转场 | `packages/studio_document/lib/s5_video_track_stack.dart:255–264` | 上层轨窗外帧仍能看到本轨转场 |
| barrel 导出 | `packages/studio_document/lib/studio_document.dart:80`、`:111` | 隔离腿构建与 G49 / G50 查询同包可见 |

### 1.2 SDK 层（`packages/studio_sdk/lib/studio_sdk.dart`）
| 锚点 | 位置 | 含义 |
| --- | --- | --- |
| 窗内腿状态 | `:1775–1892`：`:1779–1781` `_transitionLegMaskState`；`:1873` dissolve、`:1883` 非 dissolve 分流到隔离腿合成 | 窗内任一腿带 mask 时走隔离腿 |
| 腿状态分类 | `:2026–2077` | `:2032` `clipMaskSpec` 对 mask 关键帧抛 `UNSUPPORTED_EDIT_TECHNIQUE`，随后 G34 / G36 / G38 回退均不命中，`:2072` 原样重抛 → **窗外帧拒绝的实际来源之一，G52 需在此分类 mask 关键帧腿** |
| G50 分支 | `:1897–1914` | |
| G49 分支 | `:1918–1930` | |
| G50 准入辅助 | `:2176–2197`：隔离腿 `:2182` 返回 false；转场腿 `:2183–2191` 返回 false | **G52 改动点 3**：非隔离腿时不再因转场腿返回 false |
| G50 施加 | `:2206–2384`：`:2217–2225` 隔离腿 / `secondary != null` / 转场腿拒绝 | **G52 改动点 4**：非隔离腿且 `secondary == null`（窗外）时不再因转场腿拒绝；隔离腿拒绝保留 |
| G49 准入辅助 | `:2388–2409`：隔离腿 `:2394`；转场腿 `:2395–2403` | **G52 改动点 5** |
| G49 施加 | `:2416–`：`:2427–2434` 隔离腿 / 转场腿拒绝 | **G52 改动点 6** |
| 交付帧求值 | G50 `:2285–2287`；G49 `:2493–2495` | `fps.quantize(time, floor) − clip.timelineRange.start`；窗外帧起点未变，正确 |
| 静帧 alpha 前置判定放行 | G33 `:1436–1450`（G49 `:1439`、G50 `:1445`）；G27 `:1497–1523`（`:1500`、`:1506`）；G28 `:1663–1689`（`:1666`、`:1672`） | 依赖准入辅助；改动点 3 / 5 后，透明静帧转场腿窗外帧才能到达 G51 路径 |
| 隔离腿标记 | 预览 `:1252–1262`；SDK 内部 `:3363–3374`；导出 `:6019–6039` | 保持不变 |
| 透明静帧 dissolve 限定 | `:2863–2890`、`:2894–2922`；`:1259–1260`、`:6033` | 烘焙后沿用，不改 |
| 上层轨隔离腿 | `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:416`、`:424`（上层 dissolve），其余转场同类调用共 18 处 | 经共同构建点烘焙 |

## 2. 范围与非目标

### 2.1 G52 纳入
- 单个启用的 clip mask，自身 keyframes 非空且每个关键帧 `param == 'transform'`，满足 G49 全部校验；同片段效果为 G49 子集或 G50 子集。
- 片段是转场腿：**窗内帧**（含左把手区、右把手区）与**窗外帧**。
- 转场类型：dissolve 与 8 类非 dissolve（wipe / luma wipe / push / slide / dip to color / iris wipe / clock wipe / zoom）。
- 单轨；多轨底层可见轨；多轨上层轨。左腿、右腿、双腿。
- 素材：视频、不透明静帧；**dissolve** 腿上的 G27 / G29 / G31 可解码透明静帧（解码尺寸 == 帧尺寸）。
- 静态 `invert`；静态或动画 opacity（沿用既有逐帧值，隔离腿 opacity 固定 1.0 后由合成阶段施加一次）。

### 2.2 保持 fail-closed（非目标）
- 非 dissolve 转场腿上的透明静帧：沿用既有行为（G51 S7 实测为 `HANDLE_UNAVAILABLE`，两侧同码）。
- 不可判定透明度静帧、子集内损坏 PNG、解码尺寸 ≠ 帧尺寸透明静帧：维持既有错误码。
- mask 尺寸 ≠ 帧尺寸（候选 B）：`UNSUPPORTED_EDIT_TECHNIQUE`。
- `invert` / `blobHash` 关键帧、混合 param、非法 / 奇异关键帧、奇异中间交付帧：不烘焙，现状与错误码不变。
- 同片段效果关键帧非法：保留 G13 错误码。
- 双 mask、缺失 blob（`REF_NOT_FOUND`）、role 不符（`RESOURCE_ROLE_MISMATCH`）、损坏 mask（`MASK_MEDIA_UNSUPPORTED`）：现状不变。
- 单轨实时播放：不在范围。

## 3. 方案对比与选型

### 3.1 方案 A（推荐）：隔离腿逐帧烘焙 mask transform + 窗外帧非隔离采样放行
1. **文档层烘焙（`s5_upper_dissolve_layer.dart`）**：在腿片段与效果整理完成、`:385` 校验之前：
   - 对 `leg.clipId` 依次尝试 `clipMaskTransformKeyframesSpec`（G49）与 `clipMaskTransformKeyframesWithEffectsSpec`（G50）；任一抛出 `UNSUPPORTED_EDIT_TECHNIQUE` 视为不命中，其他错误码原样抛出；两者都不命中则不改动（静态 mask、invert / blobHash 关键帧等保持原样）。
   - 命中时记录**左把手扩展前**的原始起点 `originalStart`（在 `:123` 之前保存 `tlStart`），计算 `localTime = fps.quantize(time, floor) − originalStart`（与 G49 / G50 施加同一交付帧基准），`m = clipMaskTransformAt(spec, localTime)`。左把手区 `localTime < 0` 时按 `:394–399` hold 首关键帧值；右把手区 hold 末关键帧值。
   - 若 `m` 非有限或 `|det| <= 1e-12`，不烘焙、保持原样，由既有隔离腿守卫拒绝。
   - 否则把该腿 mask 效果的 `parameters.transform` 写为 `m`，`keyframes` 置为 `[]`；`invert`、`blobHash` 不变。
   - 注意：G50 子集的同片段效果在隔离腿中已被烘焙为静态值；烘焙后若这些静态值恰为恒等，隔离腿会落入 G36 / G39（无活跃效果）路径，像素结果与 G38 / G41 路径一致（G50 S4 已验证恒等静态效果 == G49）。
2. **SDK 窗外帧放行（`studio_sdk.dart`）**：
   - 准入辅助 `:2182–2191`（G50）、`:2394–2403`（G49）：保留 `isIsolatedTransitionLeg` 返回 false，去掉「是转场腿返回 false」。
   - 施加 `:2217–2225`（G50）、`:2427–2434`（G49）：保留 `isIsolatedTransitionLeg` 拒绝（G50 同时保留 `secondary != null` 拒绝），去掉转场腿判定。
   - 腿状态 `_transitionLegMaskState`（`:2026–2077`）：在 `clipMaskSpec` 抛错后的回退链中，若 G49 或 G50 查询命中，按烘焙后的静态形态归类：同片段效果活跃 → `g34Effects`（沿用 `:1818–1867` 的透明 / 不可判定静帧守卫）；否则静态 `parameters.transform` 非恒等 → `g36Transform`；恒等 → `g26`。窗外帧不调用此函数（`secondary == null` 不进入 `:1775` 分支），此处只影响窗内。
   - 上层轨窗外帧：上层轨采样副本保留本轨转场（`s5_video_track_stack.dart:255–264`），同样被上述转场腿判定拒绝；放行后走普通 coverage 采样。RED 阶段实测记录。
- 优点：像素算法零改动；预览与导出共用同一隔离腿构建与同一采样入口；非转场腿路径逐字节不变。

### 3.2 方案 B（备选）：把转场腿窗外帧也改走隔离腿采样
窗外帧统一构建隔离腿并烘焙，可避免改 SDK 转场腿判定；但窗外帧当前不经过隔离腿，改采样路线会改变 opacity、coverage 与静帧 alpha 的施加位置，回归面大于方案 A，且上层轨窗外帧需在帧源中新增分流。不选。

### 3.3 方案 C（放弃）：放宽 `isIsolatedTransitionLeg` 并在隔离腿内按时间求值
隔离腿左把手区起点已前移，`deliveryTime − clipStart` 会错位；修正需要把原始起点传入隔离腿采样，跨文档层、SDK 与帧源三处传参，且要在隔离腿内重新分流透明静帧。放弃。

## 4. 既有测试迁移审计

| # | 层 | 文件（`packages/studio_sdk/test/preview_export_consistency/`） | 位置（`44b63251`） | 夹具 | 处理 |
| --- | --- | --- | --- | --- | --- |
| 1 | sdk | `g49_mask_transform_keyframes_preview_export_20261224_test.dart` | S7 `:904–952`；断言 `:917–919`；5 组：单轨 dissolve `:926–928`、单轨 wipe `:931–933`、多轨底层 dissolve `:936–939`、多轨上层 dissolve `:942–945`、多轨上层 wipe `:948–951` | 视频 + mask translateX 0 → 10（`k1` 在 1/2 s）；窗外 f2、窗内 f15、导出 | **需迁移**：5 组改为三路逐字节一致（合成器预览 == `previewTimelineAt` == 导出编码前 RGBA），并断言窗内不同帧结果随 mask 关键帧变化；标注「PEC G52 migration」 |
| 2 | sdk | `g50_mask_transform_keyframes_effects_preview_export_20261224_test.dart` | S7 `:1027–1082`；断言 `:1040–1042`；5 组 `:1049–1052`、`:1056–1059`、`:1063–1066`、`:1070–1073`、`:1077–1080` | 同上 + 静态 crop `left: 0.1` | **需迁移**：同上 |
| 3 | sdk | `g51_mask_transform_keyframes_transparent_still_preview_export_20261224_test.dart` | S7 `:1335–1481`；断言 `:1360–1362`；单轨 dissolve `:1374–1393`、单轨 wipe `:1396–1419`（`HANDLE_UNAVAILABLE`）、多轨底层 dissolve `:1422–1438`、多轨上层 dissolve `:1441–1458`、多轨上层 wipe `:1461–1480`（`HANDLE_UNAVAILABLE`） | 透明静帧（alpha 128）+ mask 关键帧；第 2、4 组含静态 crop | **需迁移**：3 组 dissolve 改为三路一致并断言静帧 alpha 保留；2 组 wipe 保持 `HANDLE_UNAVAILABLE` 两侧同码拒绝；标注「PEC G52 migration」 |

其余测试：G26–G48 的「mask keyframes」旧夹具均为 `param: 'invert'`（如 `g39_..._test.dart:925–950` 的 `:941`、`g41_..._test.dart:947–973` 的 `:964`、`g45_..._test.dart:136–162` 的 `:151`、`g48_..._test.dart:914–933` 的 `:928`），G52 不烘焙，继续拒绝，不迁移。文档层 G39 / G41 / G43 / G45 隔离腿测试使用静态 mask 或 invert 关键帧，隔离腿输出不变。编码回归阶段须实测 `studio_document` PEC 全套与 `studio_sdk` G34–G51 全套；若出现其他受影响旧断言，补记并标注「PEC G52 migration」，且不得改动冻结测试。

## 5. 严格先红后绿 TDD 验收计划

### 5.1 文档层 D1–D5（新增 `packages/studio_document/test/preview_export_consistency/g52_transition_mask_transform_keyframes_20261224_test.dart`）
- [ ] **D1**：单轨 dissolve 左腿带 G49 mask transform 关键帧，窗内帧隔离腿：mask `keyframes` 为空，`parameters.transform` 等于 `clipMaskTransformAt` 在该交付帧原片段本地时间的值；`invert` / `blobHash` 不变。
- [ ] **D2**：右腿左把手区（采样帧早于右腿起点）：本地时间按扩展前原始起点计算并为负，结果等于首关键帧值（hold），不等于按扩展后起点计算的错误值。
- [ ] **D3**：左腿右把手区 hold 末关键帧值；hold 段、恰在关键帧上的帧取值正确。
- [ ] **D4**：G50 子集（活跃静态 / 动画 crop、transform2d、colorBasic）隔离腿：效果为该帧静态值，mask 关键帧被烘焙；wipe 等非 dissolve 腿同样烘焙。
- [ ] **D5**：不烘焙边界：静态 mask、`invert` / `blobHash` 关键帧、非法 / 奇异关键帧、双 mask 的隔离腿输出与基线逐字段一致；非转场片段不受影响。

### 5.2 SDK 端到端 S1–S8（新增 `packages/studio_sdk/test/preview_export_consistency/g52_transition_mask_transform_keyframes_preview_export_20261224_test.dart`；三路一致指合成器预览 == `previewTimelineAt` == 真实 `exportVideo` `encodeS1` 的 `preEncoderRgbaDiagnostic`；`--concurrency=1`）
- [ ] **S1**：单轨 dissolve 左腿视频 + mask translateX linear 关键帧（G49 子集）：窗内多帧与窗外 f2 三路一致，窗内结果随时间变化。
- [ ] **S2**：单轨 dissolve 右腿与双腿 + 旋转 / 缩放 mask 关键帧（含 hold 段）+ `invert = true`；覆盖右腿左把手区帧。
- [ ] **S3**：单轨非 dissolve 转场（wipe 及其余 7 类）+ 不透明静帧 + mask 关键帧 + 活跃同片段效果（G50 子集，含动画 transform2d / colorBasic）：窗内与窗外三路一致。
- [ ] **S4**：dissolve 腿可解码透明静帧 + mask 关键帧（G49 与 G50 子集）；多轨底层可见轨与上层轨 dissolve / wipe 腿（视频）；三路一致并保留静帧 alpha。
- [ ] **S5**：退化一致：常量 mask 关键帧转场腿逐字节等于对应静态 G39 / G41 / G45 / G48 输出；mask 求值恰为恒等的帧等于 G30 / G37 / G43 / G48 恒等 mask 输出；窗外帧等于同片段去掉转场后的 G49 / G50 / G51 输出。
- [ ] **S6**：fail-closed：mask 尺寸不符、损坏 mask、invert / blobHash 关键帧、奇异中间帧、不可判定透明度静帧、解码尺寸 ≠ 帧尺寸透明静帧、非法效果关键帧，在转场腿窗内与窗外预览与导出同码拒绝。
- [ ] **S7**：边界保持：非 dissolve 透明静帧腿（单轨 wipe、多轨上层 wipe）两侧同码 `HANDLE_UNAVAILABLE`；非转场腿 G49 / G50 / G51 行为不变。
- [ ] **S8**：节目音频 PCM 逐字节一致（有 / 无「转场腿 + mask transform 关键帧」，含 G50 子集与透明静帧），并打印 `G52_S8_PCM_BYTES`。

### 5.3 迁移与回归
- [ ] 迁移 §4 第 1–3 项，标注「PEC G52 migration」。
- [ ] `studio_document` PEC 全套通过（G51 基线 `549/549`，加新增 D1–D5）。
- [ ] `studio_sdk` G34–G51 全套通过（含迁移后的 G49 / G50 / G51），加新增 S1–S8。
- [ ] `dart analyze` 对改动文件无新增诊断。
- [ ] 先红：D1–D4、S1–S5、S8 与迁移后的断言在基线上失败；D5、S6、S7 预期先通过。RED / GREEN 输出记入本文档实测留证小节。

## 6. 文件结构与任务拆分（编码阶段，须待本规划 4/4 通过且 G51 合入后开始）
- 修改 `packages/studio_document/lib/s5_upper_dissolve_layer.dart`：隔离腿 mask transform 关键帧逐帧烘焙（含原始起点保存）。
- 修改 `packages/studio_sdk/lib/studio_sdk.dart`：G49 / G50 准入辅助与施加的转场腿判定（保留隔离腿守卫），`_transitionLegMaskState` 对 mask 关键帧腿的分类。
- 新增上述文档层与 SDK 测试文件；迁移 §4 三处。
- [ ] Task 1：文档层 D1–D5 先红 → 实现烘焙 → 后绿。
- [ ] Task 2：SDK S1–S8 先红 → 实现窗外放行与腿状态分类 → 迁移三处旧断言 → 后绿。
- [ ] Task 3：全量回归、analyze、记录实测留证、提交并送 4/4 复测。

## 7. 边界与红线
- 零触碰 `native/`、`schemas/`、`LICENSE.core`、`docs/implementation/`、`studio_editor_ui/`、`studio_peer_*`、`apps/`、字幕 / 音频 / 跨端域与冻结测试；本提交只新增本文档。
- 不触碰其他助手工作区与 `/workspace/agent-foundation-20261125`；不推送、不合入。
- 仅云端 Linux CPU 本机口径；`previewExportConsistent` 整体仍为 `false`。

## 8. 待四方审阅的问题
1. 是否同意 G52 选候选 A（mask transform 关键帧在转场腿上），候选 B（mask 尺寸不符）因规格未定义缩放规则而留待后续？
2. A 内部是否同意 A2（静态 mask transform 转场腿已支持的全部组合：视频、不透明静帧、dissolve 腿可解码透明静帧，G49 + G50 子集），迁移 G49 S7、G50 S7、G51 S7 共 3 处？
3. 窗内帧在 `projectJsonWithIsolatedTransitionLeg` 烘焙为静态 mask transform，按左把手扩展前的原始起点计算本地时间，且**不放宽** `isIsolatedTransitionLeg` 守卫，是否可接受？
4. 窗外帧不经隔离腿，改为在非隔离腿采样中去掉 G49 / G50 的「是转场腿」拒绝，沿用非转场像素路径；并在 `_transitionLegMaskState` 把 mask 关键帧腿按静态形态归类，是否可接受？
5. 非 dissolve 转场腿上的透明静帧继续沿用既有 `HANDLE_UNAVAILABLE`（G51 S7 实测），是否可接受？

## 9. 修改记录
| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R1 | 2026-12-24 | 基于 `44b63251` 实码静态核对，对比候选 A（转场腿）与 B（mask 尺寸不符），并对比 A1 / A2；推荐 A / A2（隔离腿逐帧烘焙 + 窗外帧非隔离采样放行 + 腿状态分类）；列出迁移清单（3 处）、文档层 D1–D5 与 SDK S1–S8 TDD 计划及待审问题。 |
| Code | 2026-12-24 | 四方 4/4 同意 R1（`e40c40d5`）后，基于主线 `3637085e` 完成 TDD 编码实现、三处 S7 迁移、全量回归与实测留证（见 §10）。 |

## 10. 编码实测留证（2026-12-24，云端 Linux CPU）
- **基线**：`3637085e`（主线 `feat/studio-foundation-20261125` 含 G51）；规划 4/4 通过（`e40c40d5`，字幕导出 / 音频 / 跨端 / 美术设计均同意 A / A2）。
- **先红（RED，基线 `3637085e`）**：
  - `studio_document` G52：`+1 -4`（D1–D4 失败，D5 通过）。
  - `studio_sdk` G52：`+1 -7`（S1–S5、S8 均因 `UNSUPPORTED_EDIT_TECHNIQUE` 失败；S6 损坏 mask 与解码尺寸不符静帧在基线同样失败）。
  - 三处迁移断言（G49 S7 / G50 S7 / G51 S7）将两个生产文件临时回退到 `3637085e` 复验均报 `UNSUPPORTED_EDIT_TECHNIQUE` 失败。
- **后绿（GREEN）**：
  - `dart analyze`：`s5_upper_dissolve_layer.dart`、`g52_transition_mask_transform_keyframes_20261224_test.dart`、`g52/g49/g50/g51` SDK 测试均为 `No issues found!`；`studio_sdk.dart` 与 `3637085e` 同为 6 条既有诊断（5 warning + 1 info），新增 0。
  - `studio_document` PEC 全量回归（仓库根目录）：`+554: All tests passed!`（原 `549/549` + 新增 D1–D5）。
  - `studio_sdk` 端到端回归：G52 `8/8`、G51 `8/8`、G50 `8/8`、G49 `8/8`、G48 `8/8`、G45 `8/8`、G43 `8/8`。
  - 上层转场双码与音频实测：`G52_S4_MT_UPPER_DISSOLVE_CODES=NO_ERROR,NO_ERROR`、`G52_S4_MT_UPPER_WIPE_CODES=NO_ERROR,NO_ERROR`、`G52_S8_PCM_BYTES=768000`（与 G48 S8 同布局、同字节数）。
- **透明口径说明**：
  1. **S3**：非 dissolve 转场腿的演示夹具使用视频素材以覆盖全部 8 类非 dissolve 转场与 G50 活跃效果组合。
  2. **S6 透明静帧尺寸不符**：单次对照静态（无关键帧）mask 同腿实测返回 `out:UNSUPPORTED_EDIT_TECHNIQUE/in:DISSOLVE_SOURCE_MISMATCH/exp:UNSUPPORTED_EDIT_TECHNIQUE`，与关键帧腿三码一致，属既有行为；S6 已精确断言这三码并加注说明。
  3. **G49 / G50 S7 多轨底层 dissolve 组**：该夹具的上层不透明片段完全覆盖底层轨，因此仅断言三路逐字节一致、跳过「窗内帧必须变化」断言（已加注说明）。
  4. **验收口径**：本留证仅覆盖云端 Linux CPU 本机口径；`previewExportConsistent` 整体仍为 `false`。
