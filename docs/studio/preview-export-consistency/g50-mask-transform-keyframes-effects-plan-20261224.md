# PEC G50 纯文档规划 R1：clip mask 自身 transform 关键帧 + 同片段静态/动画 crop / transform2d / colorBasic（非转场腿）的预览 == 导出一致（2026-12-24 Asia/Shanghai）

> **For agentic workers:** 编码阶段按任务逐项先红后绿推进，步骤使用 `- [ ]` 复选框。本规划须经 Studio开发 四方 4/4 审阅通过、且 PEC G49（`2b5711f3`）合入主线后，方可基于最新主线开工。
>
> **状态**：R1 纯文档规划，提交 Studio开发 四方 4/4 审阅。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：规划工作区 `/workspace/studio-pec-g50-plan-20261224`（由 `/workspace/studio-pec-g49-code-20261224` 以 `--no-hardlinks` 克隆），分支 `jiujiu/pec-g50-plan-20261224`，基线 **`2b5711f3`**（PEC G49 代码，尚未 4/4 合入）。已推送主线为 `cd531be7`。下文实码行号均以 `2b5711f3` 为准并经逐行核对；编码阶段在 G49 合入后的最新主线起分支，按符号名重新定位行号。
> **诚实口径**：**预览与导出整体仍然不一致（`previewExportConsistent` 仍为 `false`）。** 本刀只处理下述子集。仅云端 Linux CPU 本机验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema 改动、零新增第三方依赖。
> **核验方式**：R1 依据 `2b5711f3` 实码与规格静态核对；未另写探针。SDK 层现状以编码 RED 阶段实测为准并记录。

**Goal:** 在非转场腿上，放行「clip mask 自身 `transform` 关键帧（G49 子集）+ 同片段非恒等静态或带动画关键帧的 crop / transform2d / colorBasic」，使预览（`previewTimelineAt` / 合成器）与真实导出（`encodeS1` 编码前 RGBA）逐字节一致。

**Architecture:** 文档层新增查询 `clipMaskTransformKeyframesWithEffectsSpec`，复用 G49 的 mask 关键帧解析与整段交付帧非奇异检查，并把同片段效果校验改为 G47 口径（允许非恒等静态与 G13 准入的 hold / linear 关键帧）；SDK 在 G49 分支之前新增 G50 分支，按交付帧用 `clipMaskTransformAt` 求值 mask transform，再复用 G38/G47 的 `resampleMaskedSourceWithEffects`（在源坐标施加 mask 后重采样），同片段效果取已逐帧求值的 `point.transform2d` / `point.rasterEffects`。既有 G49 查询与像素路径不改。

**Tech Stack:** Dart（纯 Dart、Web-safe）、`studio_document`、`studio_sdk`、`dart test`、`dart analyze`。

## Global Constraints
- 纯 Dart、Web-safe：不引入 `dart:io` / `dart:ffi` / Flutter 到 `studio_document` 文档层。
- 零 schema、零 `native/`、零 UI、零字幕 / 音频 / 跨端改动；不改冻结测试。
- 不新增错误码；非法输入沿用既有错误码。
- 仅云端 Linux CPU 本机口径；整体 `previewExportConsistent` 仍为 `false`。
- 不推送、不合入、不触碰 `/workspace/agent-foundation-20261125` 或其他助手工作区。

---

## 0. 缺口确认与候选对比（`2b5711f3`）

G49（`2b5711f3`）只准入 mask 自身 `transform` 关键帧，且要求同片段 crop / transform2d / colorBasic **缺失、禁用或恒等且静态**（`packages/studio_document/lib/s5_clip_mask_keyframes.dart:190–209`）；透明静帧在 `packages/studio_sdk/lib/studio_sdk.dart:2189–2201` 拒绝；转场腿在 `:2172–2179` 拒绝。G49 规划 §8 问题 4 明确把这三类组合留作后续切片，且四方审阅已认可该顺序。

| 候选 | 现状锚点（`2b5711f3`） | 可复用的既有路径 | 风险 / 改动面 | 结论 |
| --- | --- | --- | --- | --- |
| **A. mask transform 关键帧 + 同片段静态/动画 crop / transform2d / colorBasic（非转场腿）** | `s5_clip_mask_keyframes.dart:190–209` 同片段效果非恒等或有关键帧即 `_refuse()`；G49 测试 D5 `:398–423`、S6 `:833–870` 断言拒绝 | G38/G47：`s5_clip_mask_transform_effects.dart:115–132`（G47 允许同片段效果静态或 G13 关键帧）；`studio_sdk.dart:2413–2426` `resampleMaskedSourceWithEffects(…, maskTransform:)`；`s5_clip_mask_effects.dart:208–221`（`maskTransform` 可选参数）、`:307–313`、`:320–323`（非空时走 G36 逆映射双线性）；逐帧效果已由 `timeline_graph.dart:252–263` 求值进 `point.transform2d` / `point.rasterEffects` | 只需新增一个文档查询与一个 SDK 分支；不触碰隔离腿与静帧 alpha 解码子集 | **推荐** |
| B. mask transform 关键帧 + 可解码透明静帧（G27/G29/G31 子集） | `studio_sdk.dart:2189–2201` 透明或不可判定静帧拒绝；G49 S6 `:818–831` 断言拒绝 | G40：`studio_sdk.dart:2624–2671` `_applyStillAlphaTransformedMask`；`s5_still_alpha_mask_transform.dart:49`、`:92` 覆盖层 / 黑底合成函数 | 需处理静帧 alpha 前置判定（`:1479–1523`、G28 分支 `:1636–1675`）、透明判定与解码子集边界、上层轨 coverage 与黑底两种输出；且随后若再叠加效果还需 G42 路径，组合面会继续扩大 | 留作 G50 之后 |
| C. mask transform 关键帧在转场腿上（隔离腿烘焙） | `studio_sdk.dart:2172–2179` 拒绝；隔离腿标记 `:1252–1261`、`:3050–3071`、`:5716–5735`；G49 S7 `:873–888` 断言窗内/窗外拒绝 | G39/G41/G48 的隔离腿采样 | `s5_upper_dissolve_layer.dart:70` 剥离本轨转场、`:74–77` 只烘焙 opacity / transform2d / crop / colorBasic 而**不烘焙 mask**、`:123–136` 左把手区前移 `timelineRange.start`，mask 关键帧在隔离腿上会按错误本地时间求值；需改 `studio_document` 隔离腿构建并重审转场腿分类 | 改动面最大，留后 |

**结论**：候选 A 与 G36 → G38/G47 的历史推进顺序一致（先静态 mask transform 叠加效果，再推广到 mask transform 动画），像素算法零改动、不涉及隔离腿时间原点与静帧 alpha，规格依据也最直接：`docs/studio/spec/FULL-SPEC.md:306` 固定顺序「source crop/mask → transform → clip effects」，`:311`「先 crop/mask 再 transform」，mask 在源坐标施加、之后再做同片段 crop / transform2d，与 G34/G38 既有实现一致。选 A 为 G50。

## 1. 实码锚点（`2b5711f3`）

### 1.1 文档层
| 锚点 | 位置 | 含义 |
| --- | --- | --- |
| G49 查询 | `packages/studio_document/lib/s5_clip_mask_keyframes.dart:110` `clipMaskTransformKeyframesSpec` | mask 自身 keyframes 非空且全部 `param == 'transform'` |
| 同片段效果排除 | 同上 `:190–209` | 同片段 crop / transform2d / colorBasic 有关键帧（`:199–200`）或非恒等（`:208`）即拒绝 |
| 整段非奇异检查 | 同上 `:219` 起（交付帧循环） | 任一交付帧求值奇异则整段拒绝 |
| 求值 | 同文件 `:250` `clipMaskTransformAt` | hold / linear 逐分量，端点 hold，半开 `[a,b)` |
| G47 效果校验 | `s5_clip_mask_transform_effects.dart:115–132` | 同片段效果关键帧按 `validatedTransformPoints` / `validatedRasterPoints` 校验，保留 G13 错误码 |
| 效果是否活跃 | `s5_clip_mask_effects.dart:133` `clipMaskHasAnimatedSameClipEffects`；`:153–172` `clipMaskSameClipEffectsActive` | 非恒等参数或非空关键帧即活跃 |
| 可跳过 mask 回退链 | `s5_clip_mask.dart:128` `isSkippableClipMask`；`:178–189` G49 为链尾 | 新查询须追加到链尾，否则 `admittedClipEffects` 仍拒绝该 mask |
| 导出 | `packages/studio_document/lib/studio_document.dart:111` `export 's5_clip_mask_keyframes.dart';` | 新查询放同文件即可随既有 export 导出 |

### 1.2 SDK 层（`packages/studio_sdk/lib/studio_sdk.dart`）
| 锚点 | 位置 | 含义 |
| --- | --- | --- |
| G49 分支 | `:1875–1890` | 直接调用 `clipMaskTransformKeyframesSpec`（`:1878`），同片段效果活跃时该查询**抛出** `UNSUPPORTED_EDIT_TECHNIQUE`，故 G50 必须在此之前拦截 |
| G49 施加 | `:2161–2294`；转场腿 / 隔离腿 / `time == null` 拒绝 `:2172–2179`；透明静帧拒绝 `:2189–2201`；交付帧求值 `:2226–2228` | G50 沿用同一时间基准与拒绝口径 |
| G49 准入辅助 | `:2133–2154` `_clipMaskTransformKeyframesAdmitted` | 供静帧 alpha 前置判定使用 |
| 静帧 alpha 前置判定 | `:1434–1444`、`:1490–1509`、`:1648–1669` | 捕获 `clipMaskSpec` 抛错后按准入辅助放行到 `_applyClipMaskIfAny` |
| G38/G47 像素 | `:2343–2453` `_applyTransformedClipMaskWithEffectsIfAny`；`:2404–2412` 以 coverage 模式取效果前源帧并校验尺寸；`:2413–2426` 重采样；`:2428–2443` 黑底模式 YUV420 往返；透明静帧 `:2362–2393` 拒绝 | G50 复用同一流程 |
| 重采样函数 | `s5_clip_mask_effects.dart:208–221`；`maskTransform != null` 时 `:224–231` 校验、`:307–313`、`:320–323` 逆映射采样 | `maskTransform == null` 保持 G34 路径逐字节一致 |
| 隔离腿标记 | `:1252–1261`、`:3050–3071`、`:5716–5735` | G50 在隔离腿上一律拒绝 |

## 2. 范围与非目标

### 2.1 G50 纳入
- 单个启用的 clip mask，自身 keyframes 非空且每个关键帧 `param == 'transform'`，满足 G49 全部校验（6 元有限数、hold / linear、easing null、时间范围与唯一性、关键帧与整段交付帧非奇异）。
- 同片段 crop / transform2d / colorBasic 至少一个**活跃**：非恒等静态参数，或带 G13 准入的 hold / linear 关键帧（校验同 G47）。
- 视频与不透明静帧；单轨，以及多轨底层可见轨与上层轨（coverage 模式）。
- 静态 `invert`；静态或动画 opacity（沿用既有逐帧 opacity）。
- 片段**不是任何转场的腿**，且本次采样不是隔离腿采样。

### 2.2 保持 fail-closed（非目标）
- 透明或不可判定静帧 + mask transform 关键帧（无论是否带同片段效果）：`UNSUPPORTED_EDIT_TECHNIQUE`。
- 转场腿（单轨、多轨底层、上层轨；窗内与窗外）及隔离腿采样：`UNSUPPORTED_EDIT_TECHNIQUE`。
- `invert` / `blobHash` 关键帧、混合 param、非法关键帧：现状与错误码不变。
- 同片段效果关键帧非法（easing 非 null、越界、重复等）：保留 G13 错误码。
- mask 尺寸 ≠ 帧尺寸、源帧尺寸 ≠ 帧尺寸、损坏 mask（`MASK_MEDIA_UNSUPPORTED`）、双 mask、缺失 blob（`REF_NOT_FOUND`）、role 不符（`RESOURCE_ROLE_MISMATCH`）：现状不变。
- 单轨实时播放：不在范围。

## 3. 方案对比与选型

### 3.1 方案 A（推荐）：新增「mask transform 关键帧 + 活跃同片段效果」查询，按交付帧求值后复用 G38/G47 重采样
1. **文档层**：在 `s5_clip_mask_keyframes.dart` 新增 `ClipMaskKeyframesSpec? clipMaskTransformKeyframesWithEffectsSpec(project, clipId)`：
   - mask 校验与 G49 完全一致；无 mask、mask 禁用、mask keyframes 为空时返回 null；
   - 同片段效果校验改为 G47 口径（`s5_clip_mask_transform_effects.dart:115–132`）：允许非恒等静态与 G13 准入关键帧；
   - 要求 `clipMaskSameClipEffectsActive` 为 true，否则返回 null（交给 G49）；
   - 保留 G49 的整段交付帧非奇异检查。
   - `clipMaskTransformKeyframesSpec` **不改**，继续在 `:190–209` 拒绝活跃同片段效果。
   - 在 `isSkippableClipMask` 链尾（`s5_clip_mask.dart:186–189`）追加该查询。
2. **SDK 层**：在 G49 分支（`:1875`）之前新增 G50 分支：
   - 用 try/catch 调新查询；非 `UNSUPPORTED_EDIT_TECHNIQUE` 错误码原样抛出；
   - 命中后：隔离腿标记、`point.secondary != null`、`time == null`、`json` 或 `assetDocument` 中为转场腿 → 拒绝；透明或不可判定静帧 → 拒绝；
   - 以 `fps.quantize(time, floor) − clip.timelineRange.start` 求 `clipMaskTransformAt`，奇异则拒绝；
   - 以 coverage 模式取效果前源帧并校验尺寸（同 `:2404–2412`）；
   - 求值结果为恒等时传 `maskTransform: null`（走 G34 逐像素路径），非恒等时传求值矩阵；`transform2d` / `rasterEffects` / `opacityQ16` 取 `point` 上的逐帧值；
   - 黑底模式执行与 G38 相同的 YUV420 往返（`:2428–2443`）。
3. **静帧 alpha 前置判定**：新增 `_clipMaskTransformKeyframesWithEffectsAdmitted`（口径同 `:2133–2154`），在 `:1434–1444`、`:1490–1509`、`:1648–1669` 的放行条件中追加；透明静帧随后在 G50 分支拒绝。
- 优点：像素算法零改动；G49 查询与像素路径零改动；预览与导出共用同一采样入口、同一 mask 求值与同一效果求值。

### 3.2 方案 B（备选）：放开 G49 查询的同片段效果限制
直接删除 `s5_clip_mask_keyframes.dart:190–209` 的拒绝，并让 G49 分支按效果是否活跃分流。会改变 `clipMaskTransformKeyframesSpec` 语义，使 G49 D5 `:398–423` 需要迁移，且 G49 分支内混合两条像素路径，回归面更大，不选。

### 3.3 方案 C（放弃）：在隔离腿烘焙阶段处理
与候选 C 同类，需改隔离腿文档构建并处理把手区时间原点，超出本刀最小范围，放弃。

## 4. 既有测试迁移审计

| 层 | 文件 | 位置（`2b5711f3`） | 夹具 | 处理 |
| --- | --- | --- | --- | --- |
| sdk | `packages/studio_sdk/test/preview_export_consistency/g49_mask_transform_keyframes_preview_export_20261224_test.dart` | `:833–870`（S6 第 6 项，断言在 `:870` `await expectBothRefused('s6_crop', w6);`），测试标题 `:762` | 同片段动画 crop（`left` 0 → 0.2 linear）+ mask transform 关键帧，断言预览与导出均 `UNSUPPORTED_EDIT_TECHNIQUE` | **需迁移 1 处**：改为三路逐字节一致（合成器 == `previewTimelineAt` == 导出编码前 RGBA），并断言画面随时间变化；在 S6 标题与用例旁标注「PEC G50 migration」。S6 其余 5 项（invert / blobHash 关键帧、尺寸不符、损坏 mask、透明静帧 `:818–831`）保持拒绝 |
| document | `packages/studio_document/test/preview_export_consistency/g49_mask_transform_keyframes_20261224_test.dart` | `:398–423`（D5 非恒等静态 crop，断言 `:420–423`） | 直接调用 `clipMaskTransformKeyframesSpec` | **不迁移**：方案 A 不改该查询，仍拒绝；新查询对该夹具返回非 null，由 G50 D1 覆盖 |

其余测试：在 `packages/*/test` 中检索 mask 自身 `param: 'transform'` 关键帧，除 G49 两份测试外无命中；G26–G48 的「mask keyframes」旧夹具均为 `param: 'invert'`（G49 规划 §4），继续拒绝。编码回归阶段须实测 `studio_document` PEC 全套与 `studio_sdk` G34–G49 全套；若出现其他受影响旧断言，补记并标注「PEC G50 migration」，且不得改动冻结测试。

## 5. 严格先红后绿 TDD 验收计划

### 5.1 文档层 D1–D5（新增 `packages/studio_document/test/preview_export_consistency/g50_mask_transform_keyframes_effects_20261224_test.dart`）
- [ ] **D1**：mask transform 关键帧 + 非恒等静态 crop → 新查询返回 spec；`isSkippableClipMask` 为 true；`admittedClipEffects` 不抛错；`clipMaskTransformKeyframesSpec` 仍拒绝。
- [ ] **D2**：mask transform 关键帧 + 动画 transform2d / colorBasic 关键帧（hold 与 linear）准入；同片段效果恒等且静态时新查询返回 null。
- [ ] **D3**：`clipMaskTransformAt` 在新 spec 上的求值与 G49 一致（端点 hold、linear 中点、恰在关键帧时刻）。
- [ ] **D4**：invert / blobHash 关键帧、混合 param、非 6 元 value、奇异关键帧或奇异中间交付帧、双 mask 继续拒绝并保持原错误码。
- [ ] **D5**：同片段效果关键帧非法保留 G13 错误码；缺失 blob → `REF_NOT_FOUND`；role 不符 → `RESOURCE_ROLE_MISMATCH`；G49 D5 `:398–423` 原断言不变。

### 5.2 SDK 端到端 S1–S8（新增 `packages/studio_sdk/test/preview_export_consistency/g50_mask_transform_keyframes_effects_preview_export_20261224_test.dart`；三路一致指合成器预览 == `previewTimelineAt` == 真实 `exportVideo` `encodeS1` 的 `preEncoderRgbaDiagnostic`；`--concurrency=1`）
- [ ] **S1**：单轨视频，mask translateX linear 关键帧 + 非恒等静态 crop：多个交付帧三路一致且随时间变化。
- [ ] **S2**：非恒等静态 mask 基底 + 旋转 / 缩放 mask 关键帧（含 hold 段）+ 动画 transform2d 关键帧；`invert = true`。
- [ ] **S3**：不透明静帧 + mask transform 关键帧 + 动画 colorBasic；多轨底层可见轨与上层轨（coverage）。
- [ ] **S4**：常量 mask transform 关键帧 + 活跃效果逐字节等于对应静态 G38/G47 输出；mask 求值恰为恒等的帧逐字节等于 G34/G46 输出；同片段效果恒等静态时逐字节等于 G49 输出。
- [ ] **S5**：mask 关键帧首帧前 / 末帧后 hold；效果关键帧端点 hold；关键帧恰在交付帧上。
- [ ] **S6**：fail-closed：透明静帧、invert / blobHash 关键帧、奇异中间帧、mask 尺寸不符、损坏 mask、非法效果关键帧，预览与导出同码拒绝。
- [ ] **S7**：转场腿：单轨 dissolve / wipe，多轨底层与上层轨，窗内与窗外，mask transform 关键帧 + 活跃同片段效果均两侧同码拒绝（重点验证上层轨隔离腿不被放行）。
- [ ] **S8**：节目音频 PCM 逐字节一致（有 / 无 mask transform 关键帧 + 活跃同片段效果）。

### 5.3 迁移与回归
- [ ] 迁移 G49 SDK S6 第 6 项（`:833–870`），标注「PEC G50 migration」。
- [ ] `studio_document` PEC 全套通过（基线 544/544，加新增 D1–D5）。
- [ ] `studio_sdk` G34–G49 全套通过（含迁移后的 G49），加新增 S1–S8。
- [ ] `dart analyze` 对改动文件无新增诊断。
- [ ] 先红：D1–D3、S1–S5 在基线上失败；S6–S7 预期先通过。RED / GREEN 输出记入本文档实测留证小节。

## 6. 文件结构与任务拆分（编码阶段，须待本规划 4/4 通过且 G49 合入后开始）
- 修改 `packages/studio_document/lib/s5_clip_mask_keyframes.dart`（新增查询）、`packages/studio_document/lib/s5_clip_mask.dart`（仅 `isSkippableClipMask` 链尾）。
- 修改 `packages/studio_sdk/lib/studio_sdk.dart`：G50 分支、准入辅助、静帧 alpha 前置放行。
- 新增上述两份测试文件；迁移 G49 SDK S6 第 6 项。
- [ ] Task 1：文档层 D1–D5 先红 → 实现新查询与链尾追加 → 后绿。
- [ ] Task 2：SDK S1–S8 先红 → 实现 G50 分支、准入辅助与前置放行 → 迁移 G49 S6 第 6 项 → 后绿。
- [ ] Task 3：全量回归、analyze、记录实测留证、提交并送 4/4 复测。

## 7. 边界与红线
- 零触碰 `native/`、`schemas/`、`LICENSE.core`、`docs/implementation/`、`studio_editor_ui/`、`studio_peer_*`、`apps/`、字幕 / 音频 / 跨端域与冻结测试；本提交只新增本文档。
- 不触碰其他助手工作区与 `/workspace/agent-foundation-20261125`；不推送、不合入。
- 仅云端 Linux CPU 本机口径；`previewExportConsistent` 整体仍为 `false`。

## 8. 待四方审阅的问题
1. 是否同意 G50 选候选 A（mask transform 关键帧 + 同片段静态/动画 crop / transform2d / colorBasic，非转场腿），把透明静帧（候选 B）与转场腿（候选 C）留作后续？
2. 新增独立查询、保持 `clipMaskTransformKeyframesSpec` 不变，从而 G49 D5 `:398–423` 不迁移，是否可接受？
3. G49 SDK S6 第 6 项（`:833–870`）由「两侧拒绝」迁移为「三路一致」，是否可接受？
4. mask 求值恰为恒等时传 `maskTransform: null` 走 G34 逐像素路径（避免恒等矩阵逆映射双线性与直接取样的潜在差异），是否可接受？
5. 同片段效果活跃但某一帧求值结果恰为恒等时，仍走效果重采样路径（与 G46/G47 的「活跃」判定一致），是否可接受？

## 9. 修改记录
| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R1 | 2026-12-24 | 基于 `2b5711f3` 实码静态核对，对比候选 A/B/C；推荐 A（新增查询 + 按交付帧求值 + 复用 G38/G47 重采样）；列出迁移清单（G49 SDK S6 第 6 项 1 处）、D1–D5 与 S1–S8 TDD 计划及待审问题。 |

---

## 实施与先红后绿实测留证（2026-12-24 Asia/Shanghai）

> 仅云端 Linux CPU 本机口径；整体 `previewExportConsistent` 仍为 `false`。

### 1. RED（生产代码改动前）
- **文档层**（`dart test -j 1 packages/studio_document/test/preview_export_consistency/g50_mask_transform_keyframes_effects_20261224_test.dart`）：`exitCode=1`，`Error: Method not found: 'clipMaskTransformKeyframesWithEffectsSpec'`。
- **SDK 端到端**（`dart test -j 1 --timeout=2m test/preview_export_consistency/g50_mask_transform_keyframes_effects_preview_export_20261224_test.dart`）：`exitCode=1`（`+1 -7`）；`S1–S5` 与 `S8` 均以 `UNSUPPORTED_EDIT_TECHNIQUE` 失败，`S6` 第 6 项因未达解码阶段返回 `UNSUPPORTED_EDIT_TECHNIQUE`（预期 `MASK_MEDIA_UNSUPPORTED`），`S7` 5 组转场腿均按预期返回 `UNSUPPORTED_EDIT_TECHNIQUE` 通过。

### 2. GREEN（最小生产实装 + G49 SDK S6 第 6 项 1 处迁移）
- **静态分析**：
  - `studio_document`（`lib/s5_clip_mask_keyframes.dart`、`lib/s5_clip_mask.dart`、`test/.../g50_mask_transform_keyframes_effects_20261224_test.dart`）：**`No issues found!`**；`s5_clip_mask_keyframes.dart` 纯 Dart Web-safe（零 `dart:io` / `dart:ffi` / `package:flutter/`）。
  - `studio_sdk`（`g50_..._test.dart`、`g49_..._test.dart`）：**`No issues found!`**；`lib/studio_sdk.dart` **0 新增诊断**（仅 6 处既有 warning/info）。
- **文档层 PEC 全量**：`dart test -j 1 packages/studio_document/test/preview_export_consistency` → **`549/549 All tests passed!`**（基线 544 + 新增 D1–D5，G49 D5 零迁移）。
- **SDK G50 端到端**：`dart test -j 1 --timeout=2m test/preview_export_consistency/g50_mask_transform_keyframes_effects_preview_export_20261224_test.dart` → **`8/8 All tests passed!`**
  - `G50_S7_ST_DISSOLVE=out:UNSUPPORTED_EDIT_TECHNIQUE/in:UNSUPPORTED_EDIT_TECHNIQUE/exp:UNSUPPORTED_EDIT_TECHNIQUE`
  - `G50_S7_ST_WIPE=out:UNSUPPORTED_EDIT_TECHNIQUE/in:UNSUPPORTED_EDIT_TECHNIQUE/exp:UNSUPPORTED_EDIT_TECHNIQUE`
  - `G50_S7_MT_BOTTOM_DISSOLVE=out:UNSUPPORTED_EDIT_TECHNIQUE/in:UNSUPPORTED_EDIT_TECHNIQUE/exp:UNSUPPORTED_EDIT_TECHNIQUE`
  - `G50_S7_MT_UPPER_DISSOLVE=out:UNSUPPORTED_EDIT_TECHNIQUE/in:UNSUPPORTED_EDIT_TECHNIQUE/exp:UNSUPPORTED_EDIT_TECHNIQUE`
  - `G50_S7_MT_UPPER_WIPE=out:UNSUPPORTED_EDIT_TECHNIQUE/in:UNSUPPORTED_EDIT_TECHNIQUE/exp:UNSUPPORTED_EDIT_TECHNIQUE`
  - `G50_S8_PCM_BYTES=384000`
- **SDK 目标回归**（`G49` 含迁移后 S6 第 6 项 + `G48` + `G47` + `G46` + `G38` + `G36` + `G34`）：**`57/57 All tests passed!`**
