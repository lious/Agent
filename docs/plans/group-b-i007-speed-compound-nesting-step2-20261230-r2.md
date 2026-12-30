# 组 B 规划：I-007 变速嵌套 + 复合嵌套 Step 2 — 嵌套序列预览与导出渲染投影（G8，R2）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R2，待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **前版基线**：R1 为 `docs/plans/group-b-i007-speed-compound-nesting-step2-20261230.md`（远端 `c8bd10e9765d9fe2f7c78909effaf51942ea87fe`，180 行，sha256 `1304d89e3cf099f50e2dc6d136c76ff33d8adfacef539afbad229581484ac337`）。
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `c8bd10e9765d9fe2f7c78909effaf51942ea87fe`（产品代码同 `3e2c40388961072a3aa4de6b64955f60e52acc05`）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按该基线核对。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`SDK` = `packages/studio_sdk/lib`，`UI` = `packages/studio_editor_ui/lib`，`DOCTEST` = `packages/studio_document/test`，`SDKTEST` = `packages/studio_sdk/test`，`TEST` = `packages/studio_editor_ui/test`。
- **核查环境说明**：本机无 `libstudio_media.so`，文档层与纯采样投影已在 `/workspace/i007-step2-audit` 副本实测，原生编码/播放链路为源码逐行核对，`/tmp/agent-repo` 保持干净。

### R1 → R2 修订对照（逐条闭环四方 12 项必改与全部校准）

1. **（美术设计必改 #1）7 键 `transform2d` 复合公式与切变显式拒绝（§3.2 #2）**：对齐 `DOC/effect_registry.dart:242-250` 与 `validateTransform2d`（`SDK/studio_sdk.dart:889`）的 7 键 TRS+锚点模型，给出精确矩阵公式 `M = Translate(ax+tx, ay+ty) · Rotate(deg) · Scale(sx, sy) · Translate(-ax, -ay)`；`M_parent · M_child` 线性部分列不正交（含切变，如父非均匀缩放叠加子非 90° 旋转）时显式抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_TRANSFORM_SHEAR`），绝不静默丢弃切变。
2. **（字幕导出必改 #1）子序列不透明背景保留（§3.2 #2）**：活跃嵌套片段若子序列 `backgroundRGBA` alpha > 0，在子视频轨叶层之下产出 1 个背景层（`isBackground: true`，携带 `backgroundRGBA` 及父级复合 `opacityQ16` / `transform2d`），子序列空隙或越界时正确遮盖下层根轨画面，不透底。
3. **（跨端必改 #2 + 字幕导出提醒）父子调色/运动/遮罩/光栅效果与子局部时间求值写死（§3.2 #2）**：
   - 叶片段自身光栅效果/调色/运动/遮罩按**叶片段 ID + 精确子局部时间 `leafLocalTime = childTime - childClipStart`** 求值；
   - 嵌套片段自身仅支持静态 `opacity`（Q16 乘法复合）与静态 7 键 `transform2d`（无切变复合）；若嵌套片段自身挂有光栅效果、调色、运动、遮罩或关键帧动画，本步一律显式抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_CLIP_EFFECT_UNSUPPORTED`），写死二选一，零静默丢失。
4. **（美术设计必改 #2 + 跨端必改 #1）完整打通多叶层画面解码通路（§3.3 #2/#4）**：
   - 将 `SDK/studio_sdk.dart:3718-3824`（`_previewTimelineDocument`）与 `SDK/studio_sdk.dart:765-820`（单轨播放画面）纳入修改范围，统一改调 `graph.sampleLayersAt(time)`，按底→顶顺序解码（背景层纯色填充 + 叶素材 `previewAssetSource` + `_fitPreviewFrameToSequenceCanvas`）并 alpha-over 合成；
   - `S1NativeCpuFrameSource` 经 `previewDocumentAt` 自动复用该多层解码，明确 `singleMotionNonIdentity`（`209-230`）不重复乘父/子透明度；`s1_native_cpu_frame_source.dart:636-646` 仅对根序列调整首条视频轨顺序。
5. **（音频必改 #1 + 跨端必改 #3 + 字幕导出必改 #2/#3）音频根轨归属、跨层增益累加与曲线/自动化显式拒绝（§3.2 #3）**：
   - `ResolvedNestedAudioContribution` 明确归属根轨 `rootTrackId` 与根总线 `busId = rootTrack['busId'] ?? rootSequence['masterBusId']`；
   - 跨层静态增益逐层累加：`composedGainDb = sum(各层嵌套片段 gainDb + 各子轨 gainDb) + 叶片段 gainDb`；
   - 全线性常速路径输出精确有理数 `effectiveRate = Π r_i` 与 `timeMap: {'kind': 'linear', 'rate': effectiveRate.toJson()}`，不再直接把单层 `officialClipGainForAudioSegment` 套到嵌套片段；
   - 若嵌套音频路径中任意祖先嵌套片段或子片段带变速曲线、`piecewise` `timeMap`、增益自动化或 `_clipAudioGainCurvesByClipId`，因 `studio_media/lib/audio_pipeline.dart:355-396` 无法无损表达跨层二次曲线，Step 2 显式抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`），绝不用平均速率失真重采样。
6. **（音频必改 #2 + 美术设计必改 #3 + 跨端必改 #3）三处音频段构建与导出循环彻底叶子化（§3.3 #3/#4）**：
   - `SDK/product_shell_program_audio_evaluator.dart:84-215`、`SDK/studio_sdk.dart:5373-5475`（`playTimeline`，同步消除 `5414-5416` `singleWhere` 抛 `StateError`）与 `SDK/studio_sdk.dart:5757-5942`（`exportVideo`）三处统一通过共享构造器直接遍历 `resolveNestedProgramAudioContributions` 组装音频段（含 `destStart`/`sampleCount`/`decodeSampleCount`/`startSample`/`busId`/`gainDb`/`timeMap`），彻底消除导出静默无声；
   - `exportVideo` 视频循环（`5775-5941`）遇到嵌套片段跳过 `5779` 原始 `RetimeMap`、走 `resolveNestedExportAssetRefs` 校验/探测叶素材，并跳过 `5927-5940` 的 `videoGraph!.encoderSegment(...)`（与 `clipHasAnimatedRaster` 同策略）。
7. **（字幕导出必改 #4）修复 `adoptPreservedResources`（`SDK/studio_sdk.dart:4715-4755`）**：遇到 `source['kind'] == 'sequence'` 时不再执行 `definition['assets'].singleWhere(...)` 抛 `StateError`，改为经 `resolveNestedExportAssetRefs` 对叶素材逐一做效果资格验证（历史引脚仍报 `NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED`）。
8. **（四方非阻塞校准全部合入）**：校准 `DOC/timeline_graph.dart:65`、类名 `TimelineVideoPoint`、方法名 `sampleFrame(Q time)`、`clipSourceOffsetAt(clip, timelineLocal, {project})`（`retime.dart:221-225`）；明确子序列内部转场报 `UNSUPPORTED_EDIT_TECHNIQUE`、内嵌/独立音频模式一致性、以及投影零写回 `ProjectDocument` 不变量。

---

## 一、现状核查（按 `c8bd10e9` / `3e2c4038`）

### 1.1 嵌套片段在预览、音频、资源采纳与导出链路上的 5 处断裂点

| # | 位置 | 现状失败 | 根因 |
| --- | --- | --- | --- |
| R1（视频采样图） | `DOC/timeline_graph.dart:65, 116-127` | 构造 `TimelineVideoGraph` 抛 `REF_NOT_FOUND`；`_previewTimelineDocument`（`SDK/studio_sdk.dart:3718-3824`）与单轨播放（`765-820`）只消费单个 `TimelineVideoPoint`。 | 只读 `sequences[0]` 查 `assets`，无跨层时间/透明度/变换投影，无多叶层叠绘。 |
| R2（多视频轨拆轨） | `DOC/s5_video_track_stack.dart:137-156` + `SDK/s1_native_cpu_frame_source.dart:636-646` | 根序列多视频轨 + 子序列报 `DUPLICATE_ID at /sequences/tracks`。 | `projectJsonWithSingleVideoTrack` 与首视频轨重排遍历了全部 `sequences` 而非仅根序列。 |
| R3（节目音频三处） | `SDK/product_shell_program_audio_evaluator.dart:83, 135-138`、`SDK/studio_sdk.dart:5373, 5414-5416`、`SDK/studio_sdk.dart:5757, 5832-5919` | 分别抛 `ASSET_MISSING`、`StateError`（`singleWhere`），或导出按根 `clip['id']` 匹配不到子片段导致静默无声。 | 三处均只读根序列并用根 `clip['source']['id']` 查 `assets` / 按根 `clip['id']` 组装 `audioSegments`。 |
| R4（导出片段循环） | `SDK/studio_sdk.dart:5779, 5786-5789, 5927-5940` | 多视频轨导出 `assets[id] as Map` 抛 `TypeError`；单视频轨还会调 `videoGraph!.encoderSegment(clip['id'], ...)`。 | 假定每个根片段直接对应单个 asset 与单个 encoderSegment。 |
| R5（资源采纳资格） | `SDK/studio_sdk.dart:4717-4732`（`adoptPreservedResources`） | `TimelineVideoGraph` 放行嵌套后，带透明度的视频嵌套片段在 `4730` 行 `singleWhere` 抛 `StateError: No element`。 | 直接用根轨道 `clip['source']['id']` 查 `definition['assets']`。 |

### 1.2 字幕与诚实门边界

- **字幕（无需改产品代码）**：字幕仅存于根字幕轨（`DOC/local_admission.dart:283-285, 304-306`、`DOC/validator.dart:377`），由预览（`program_compositor_monitor.dart:538`）与导出（`studio_sdk.dart:6087`）在视频合成后叠绘。T7 补回归测试。
- **诚实门保持不变**：`SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false`（`DOC/speed_mapping_display.dart:16, 51, 52, 151-153`、`DOC/track_edit_availability_display.dart:57` 及相关冻结测试与证据契约）本步**不翻转**（历史引脚快照字节渲染、原生 `libstudio_media.so` 实机验收与 V-003 播放资格仍未闭合）。

---

## 二、Step 2 范围

### 2.1 本步交付

1. 修复 `projectJsonWithSingleVideoTrack` 与 `S1NativeCpuFrameSource` 仅作用于根序列（修 R2）。
2. 新增纯只读文档层投影 `DOC/nest_render_projection.dart`（零 `dart:io`，100% Web 可编译，绝不写回 `ProjectDocument`）：
   - 在线引脚校验：历史引脚报 `NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED`，版本缺失报 `SOURCE_VERSION_MISSING`，环报 `NEST_CYCLE`，深度 > 8 报 `NEST_DEPTH`，嵌套片段及子序列内转场报 `UNSUPPORTED_EDIT_TECHNIQUE`；
   - 视频投影：支持单层 / A→B→C 多层 / 共享子序列 / 子序列多视频轨叠层 / 子序列不透明背景层 / 常速与变速曲线跨层复合（`clipSourceOffsetAt(clip, timelineLocal, {project})`）/ 裁短（`sourceRange.start > 0`）/ Q16 透明度乘法 / 无切变 7 键 `transform2d` 复合（切变报 `UNSUPPORTED_EDIT_TECHNIQUE`）/ 叶片段按 `leafLocalTime` 求值自身效果；嵌套片段自身非 opacity/transform 效果显式报 `UNSUPPORTED_EDIT_TECHNIQUE`；
   - 音频投影：支持全线性常速的纯音频 / 内嵌音频 / 音视频复合片段，逐层遵守 `muted` / `solo` / `enabled`，归属根 `trackId`/`busId`，逐层累加静态 `gainDb`，输出精确复合线性 `effectiveRate`；任意祖先或子片段含曲线/`piecewise`/增益自动化时显式报 `UNSUPPORTED_EDIT_TECHNIQUE`。
3. 完整接入 `DOC/timeline_graph.dart`、`SDK/s1_native_cpu_frame_source.dart`、`SDK/product_shell_program_audio_evaluator.dart` 与 `SDK/studio_sdk.dart`（`_previewTimelineDocument`、单轨播放、`adoptPreservedResources`、`playTimeline` 音频、`exportVideo` 音频段与素材探测），保证预览与导出 PEC 逐字段一致，不含嵌套片段的工程输出与现状逐值一致。

### 2.2 留给 Step 3 及以后

- 历史引脚（`retainedSources`）经由已校验快照字节的画面与音频渲染；
- 嵌套片段自身调色/蒙版/光栅离屏合成（Render-to-Texture）与 2D 切变矩阵渲染；
- 嵌套音频跨层变速曲线（二次曲线复合）与增益自动化重采样；
- 原生 `libstudio_media.so` 真机预览与 MP4 导出端到端像素/PCM 校验，及据此评审 `nestRuntimeOpened`。

---

## 三、目标设计

### 3.1 修复多视频轨拆轨与重排（`DOC/s5_video_track_stack.dart:137-156`、`SDK/s1_native_cpu_frame_source.dart:636-646`）

- `projectJsonWithSingleVideoTrack`：确定 `rootId = d['rootSequenceId'] as String? ?? (sequences.first as Map)['id'] as String`，仅当 `seq['id'] == rootId` 时把视频轨替换为 `[videoTrack]`，其余子序列 `tracks` 原样深拷贝保留。
- `s1_native_cpu_frame_source.dart:636-646`：首视频轨移到索引 0 同样仅对根序列执行，不改变子序列内部视频轨顺序。

### 3.2 新增 `DOC/nest_render_projection.dart`（由 `DOC/studio_document.dart` 导出）

导出常量：
```dart
const nestHistoricalPinRenderUnsupported =
    'NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED';
```

提供五个纯只读 API：

1. **`validateNestedClipForRender(Map<String, dynamic> d, Map clip, {required bool allowSourceCanvasMismatch, required Map<String, Map> assetsById, required Map canvas})`**
   - 校验在线引脚（历史引脚抛 `StudioException(nestHistoricalPinRenderUnsupported, clipId)`，缺失抛 `SOURCE_VERSION_MISSING`）、环（`NEST_CYCLE`）、深度 > 8（`NEST_DEPTH`，分支独立 `visited` 以允许共享子序列）；
   - 校验转场：若 `d['transitions']`（或 luma wipe）涉及嵌套片段或其子序列内任一片段，抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_TRANSITION_UNSUPPORTED')`；
   - 校验嵌套片段自身效果：若嵌套片段携带 `clipRasterEffects`、调色、运动/遮罩或关键帧动画，抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_CLIP_EFFECT_UNSUPPORTED')`；
   - 校验自身 `timeMap`（`speedCurveMapForClip` 或 `RetimeMap.fromClipTimeMap`），并递归校验子序列内所有启用视频片段的叶素材/流与画布约束。

2. **`composeTransform2d(Map<String, dynamic>? parent, Map<String, dynamic>? child) -> Map<String, dynamic>?`**
   - 两者均 `null` 返回 `null`；一侧为 `null` 返回另一侧规范副本；
   - 对 7 键 `(tx, ty, sx, sy, deg, ax, ay)` 构造 2×3 仿射矩阵 `M = T(ax+tx, ay+ty) · R(deg) · S(sx, sy) · T(-ax, -ay)`，计算 `M_comp = M_parent · M_child`（线性部分 `A = [[a, b], [c, d]]`，平移 `(e, f)`）；
   - 正交性校验：若 `|a*b + c*d| > 1e-6 * max(1.0, sqrt(a*a+c*c) * sqrt(b*b+d*d))`（存在切变），抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_TRANSFORM_SHEAR')`；
   - 无切变时无损分解为 7 键 `transform2d`（`anchorX: 0.0, anchorY: 0.0`，通过 `validateTransform2d`）。

3. **`resolveNestedVideoLayersAt(Map<String, dynamic> d, Q rootTime, {String? onlyRootVideoTrackId}) -> List<ResolvedNestedVideoLayer>`**
   - 每个 `ResolvedNestedVideoLayer` 包含：`isBackground`、`backgroundRGBA`、`assetId`、`streamId`、`sourceTime`、`leafClipId`、`leafLocalTime`、`pathClipIds`、`opacityQ16`、`transform2d`、`rasterEffects`、`isStillImage`。
   - 命中普通素材片段：按现有逻辑产出 1 个叶层（`leafClipId = clip['id']`、`leafLocalTime = rootTime - clipStart`）。
   - 命中嵌套片段：
     - 校验在线引脚 / 环 / 深度 / 嵌套片段效果限制；
     - 若子序列 `backgroundRGBA` alpha > 0，先在底层追加 1 个背景层（`isBackground: true`、复合 `opacityQ16`、`transform2d`）；
     - 计算 `childTime = Q.fromJson(clip['sourceRange']['start']) + clipSourceOffsetAt(clip, rootTime - clipStart, project: d)`；
     - 若 `childTime >= 0 && childTime < childDuration`，底→顶递归解析子序列全部可见视频轨，对每个子叶层复合：
       - `opacityQ16 = ((parentOpacityQ16 * childOpacityQ16) + 32768) >> 16`；
       - `transform2d = composeTransform2d(parentTransform2d, childTransform2d)`；
       - 保留 `leafClipId`、`leafLocalTime`（子片段自己的局部时间 `childTime - childClipStart`）与叶片段 `rasterEffects`；
     - 绝不向 `ProjectDocument` 写回任何展开片段。

4. **`resolveNestedProgramAudioContributions(Map<String, dynamic> d, {required bool includeEmbeddedAudioInProgramAudio}) -> List<ResolvedNestedAudioContribution>`**
   - 产出字段：`rootTrackId`、`busId`、`leafAssetId`、`leafStreamId`、`leafClipId`、`embeddedFromVideo`、`rootStart`、`rootDuration`、`leafSourceStart`、`leafSourceDuration`、`effectiveRate`（线性有理数 `Q`）、`composedGainDb`（`double`）、`isNested`、`rawLeafClip`（仅 `isNested == false` 时供原样兼容路径使用）。
   - 根序列调用 `collectProgramAudioContributions`，保留全部 `AUDIO_SOURCE_MODE_AMBIGUOUS` / `muted` / `solo` 规则；普通素材贡献原样透传（`isNested: false`，与现状逐字节一致）。
   - 嵌套片段贡献（`isNested: true`）：
     - 校验在线引脚 / 环 / 深度 / 转场；
     - 校验线性与无自动化：若该嵌套片段（或递归到的子片段）存在 `speedCurveMapForClip != null`、`timeMap['kind'] != 'linear'`、增益自动化曲线或 `_clipAudioGainCurvesByClipId` 条目，抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED')`；
     - 在子序列中按同源模式收集子贡献（`embeddedFromVideo == true` 收集子视频轨内嵌音，若子序列同时含独立音频轨报 `AUDIO_SOURCE_MODE_AMBIGUOUS`；`embeddedFromVideo == false` 收集子音频轨），逐层遵守子序列 `muted` / `solo` / `enabled`；
     - 取子区间 `[childStart, childEnd)` 与父源窗 `[nestSrcStart, nestSrcEnd)` 交集 `[ovStart, ovEnd)`，按父线性速率 `r_p` 映射回根时间线：`rootT0 = nestStart + (ovStart - nestSrcStart) / r_p`，`rootT1 = nestStart + (ovEnd - nestSrcStart) / r_p`；
     - 计算叶源窗与精确复合速率 `effectiveRate = r_p * r_child`；
     - 累加静态增益：`composedGainDb = parentAccumGainDb + nestClipGainDb + childTrackGainDb + childClipGainDb`；`rootTrackId` 与 `busId` 始终归属根轨道。

5. **`resolveNestedExportAssetRefs(Map<String, dynamic> d) -> List<ResolvedNestedExportLeaf>`**
   - 扁平化列出全部启用叶视频/音频素材引用及复合静态 `opacityQ16`/`transform2d`/`rasterEffects`，供 `exportVideo` 探测循环与 `adoptPreservedResources` 资格验证共用。

### 3.3 接入视频、音频、资源采纳与导出链路（保证 PEC）

1. **`DOC/timeline_graph.dart`**：
   - 构造函数（`116-146`）：遇到 `source['kind'] == 'sequence'` 调用 `validateNestedClipForRender`；
   - 新增 `List<TimelineVideoPoint> sampleLayersAt(Q time)`：普通工程返回 `[sampleFrame(time)]`（空隙返回 `[]`）；含嵌套片段时调用 `resolveNestedVideoLayersAt(_document, time, onlyRootVideoTrackId: trackId)` 并逐层转为 `TimelineVideoPoint`（携带 `isBackground`/`backgroundRGBA`、`leafClipId`、`leafLocalTime`、复合 `opacityQ16`/`transform2d`、`rasterEffects`）；
   - `sampleFrame(Q time)`：单层（0 或 1 个叶层）保持向后兼容；多叶层由解码调用方统一走 `sampleLayersAt(time)`。
2. **`SDK/studio_sdk.dart`（`_previewTimelineDocument` `3718-3824` 与单轨播放 `765-820`）+ `SDK/s1_native_cpu_frame_source.dart`**：
   - `_previewTimelineDocument` 与单轨播放分支均改调 `graph.sampleLayersAt(time)`：
     - 0 层 → 渲染根背景/空隙；
     - 1 层且非背景 → 保持既有 `previewAssetSource` + `_fitPreviewFrameToSequenceCanvas` 路径；
     - 多层（含子序列多视频轨或子序列背景层）→ 按底→顶顺序逐层解码（背景层纯色填充 + 复合透明度/变换；叶素材层 `previewAssetSource` + 叶调色/蒙版按 `leafLocalTime` 求值），再做标准 straight/premultiplied alpha-over 叠绘；
   - `S1NativeCpuFrameSource` 经 `previewDocumentAt` 复用该多层叠绘，并在 `singleMotionNonIdentity`（`209-230`）中对嵌套片段跳过外层二次乘透明度（避免重复相乘）。
3. **三处音频段构建统一（`SDK/product_shell_program_audio_evaluator.dart` + `SDK/studio_sdk.dart:5373-5475, 5757-5919`）**：
   - 抽取共享纯辅助函数（放在 `DOC/nest_render_projection.dart` 或 `SDK` 内部共用函数）把 `ResolvedNestedAudioContribution` 转为统一音频段字典字段：
     - `isNested == false`：完全沿用既有 `officialClipGainForAudioSegment(d, rawLeafClip)`，零回归；
     - `isNested == true`：写入 `destStart`/`sampleCount`（由 `rootStart`/`rootDuration` 经 `sampleIndex(..., 48000, Rounding.tiesToEven)`）、`decodeSampleCount`/`startSample`（由 `leafSourceDuration`/`origin + leafSourceStart`）、根 `busId`、根 `trackId`（评估器）、`'gainDb': composedGainDb`、`'timeMap': {'kind': 'linear', 'rate': effectiveRate.toJson()}`；
   - `ProductShellProgramAudioEvaluator`、`playTimeline`（`5373-5475`，消除 `5414` `singleWhere` `StateError`）与 `exportVideo`（`5757-5919`，直接遍历 `resolveNestedProgramAudioContributions` 组装 `audioSegments`，不再按根 `clip['id']` 匹配）三处全部接入，确保预览、播放、导出音频段逐字段 PEC 一致。
4. **`exportVideo` 视频循环与 `adoptPreservedResources`（`SDK/studio_sdk.dart:4715-4755, 5775-5942`）**：
   - `exportVideo` 根轨循环（`5775-5941`）：当 `clip['source']['kind'] == 'sequence'` 时，经 `resolveNestedExportAssetRefs` 校验/探测叶素材（不再 `assets[id] as Map`），跳过 `5779` 原始 `RetimeMap` 与 `5927-5940` 的 `videoGraph!.encoderSegment(...)`；
   - `adoptPreservedResources`（`4717-4755`）：当 `clip['source']['kind'] == 'sequence'` 时，改用 `resolveNestedExportAssetRefs(definition)` 对叶素材逐一做效果资格验证（不再 `singleWhere` 抛 `StateError`）。

### 3.4 不变量

- 不改 schema、`user_version`、`EditOperation`、`u3` 白名单、`open_nested.dart` 或字幕渲染代码。
- 不翻转 `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false`。
- `DOC/nest_render_projection.dart` 及所有 `studio_document` 文件不导入 `dart:io`，Web 可编译。

---

## 四、修改文件清单（仅编码阶段修改）

1. 新增 `packages/studio_document/lib/nest_render_projection.dart`（并在 `packages/studio_document/lib/studio_document.dart` 导出）。
2. `packages/studio_document/lib/s5_video_track_stack.dart`：`projectJsonWithSingleVideoTrack` 仅替换根序列视频轨。
3. `packages/studio_document/lib/timeline_graph.dart`：接纳在线嵌套校验并新增 `sampleLayersAt(Q time)`（含背景层与 `leafLocalTime`）。
4. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：仅对根序列重排首视频轨、嵌套片段避免 `singleMotionNonIdentity` 重复乘透明度。
5. `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`：改用 `resolveNestedProgramAudioContributions` 与统一嵌套音频段字段。
6. `packages/studio_sdk/lib/studio_sdk.dart`：`_previewTimelineDocument` 与单轨播放接入 `sampleLayersAt` 多叶层叠绘；`adoptPreservedResources` 接入叶素材验证；`playTimeline` 与 `exportVideo` 音频段统一遍历 `resolveNestedProgramAudioContributions`；`exportVideo` 视频循环对嵌套片段走叶素材探测并跳过 `encoderSegment`。
7. 新增 `packages/studio_document/test/nle/compound/group_b_i007_step2_nest_render_projection_20261230_test.dart`（覆盖 T1–T8 文档层与 PEC）。
8. 新增 `packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`（覆盖无原生库可运行的预览/导出音频段 PEC 一致性与叶素材解析测试）。

既有测试一律不改，只原样重跑。

---

## 五、测试与验收矩阵（T1–T8）

- **T1（单层在线复合视频采样与零回归）**：单层复合片段通过 `TimelineVideoGraph` 与 `sampleFrame` / `sampleLayersAt`，零 `REF_NOT_FOUND`；非嵌套工程输出与修改前逐值一致；子序列空隙命中不透明 `backgroundRGBA` 时产出背景层而非透明透底。
- **T2（A→B→C 多层嵌套、共享子序列与零写回）**：3 层嵌套与双父级共享同一子序列均正确解析叶素材与精确源时间，不误报 `NEST_CYCLE`，且输入 `ProjectDocument` 哈希零变化（绝不写回展开片段）。
- **T3（常速 2x/0.5x、裁短 `sourceRange.start > 0` 与 7 键 `transform2d` 复合/切变拒绝）**：2x/0.5x 与裁短起点的源时间及 `leafLocalTime` 与等价平铺时间线一致；无切变父子 7 键变换复合通过 `validateTransform2d`；父非均匀缩放 + 子非 90° 旋转切变报 `UNSUPPORTED_EDIT_TECHNIQUE`；嵌套片段自身挂光栅/调色/遮罩效果报 `UNSUPPORTED_EDIT_TECHNIQUE`。
- **T4（视频变速曲线跨层复合）**：嵌套片段挂曲线、子片段挂曲线、父常速 × 子曲线 / 父曲线 × 子常速的复合采样源时间与数学解析值逐点一致。
- **T5（节目音频跨层展开、增益累加、线性速率与曲线/自动化拒绝）**：
  - 纯音频、内嵌音频、音视频复合片段展开为叶音频段，零 `ASSET_MISSING`，归属根 `trackId`/`busId`，父/子 `muted`/`solo`/`enabled` 生效；
  - 跨层 `gainDb` 逐层累加、全线性复合 `effectiveRate` 精确输出 `linear` `timeMap`；
  - 嵌套音频含变速曲线、`piecewise` 或增益自动化时显式报 `UNSUPPORTED_EDIT_TECHNIQUE`；
  - `SDKTEST` 验证 `ProductShellProgramAudioEvaluator` / `playTimeline` / `exportVideo` 三处音频段构造结果逐字段 PEC 一致。
- **T6（多视频轨拆轨与子序列多轨叠层）**：2 条根视频轨 + 复合片段调用 `projectJsonWithSingleVideoTrack` 零 `DUPLICATE_ID` 且子序列效果保留；子序列含 2 条视频轨时 `sampleLayersAt` 按底→顶顺序返回背景层 + 2 个叶层并正确复合 Q16 透明度与 7 键变换。
- **T7（历史引脚、环、深度 > 8、转场与根字幕）**：历史引脚报 `NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED`；环报 `NEST_CYCLE`、深度 > 8 报 `NEST_DEPTH`；接触嵌套片段或子序列内转场报 `UNSUPPORTED_EDIT_TECHNIQUE`；根字幕轨在含复合片段工程中 `captionEntriesFromProjectJson` 与字幕像素覆写路径正常。
- **T8（PEC、诚实门、回归与静态检查）**：
  - 预览与导出消费同一投影，叶视频层与叶音频段逐值一致；
  - `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变；
  - 原样重跑 Step 1 文档回归、`SDKTEST/nested_writeback_no_blob_test.dart` 与 `TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（0 新增违规）；
  - `flutter analyze` 对全部 8 个修改/新增文件 0 问题；`studio_document` 新增文件无 `dart:io`。

---

## 六、诚实边界与流程守则

- 本稿为 R2，只读核查并修订规划；产品代码未修改，未推送，`/tmp/agent-repo` 保持干净。
- 本机无 `libstudio_media.so`，本步不宣称原生端到端 MP4 像素编码或 V-003 真机播放已通过验收。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码。
- 不合入 `main`。
