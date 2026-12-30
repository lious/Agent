# 组 B 规划：I-007 变速嵌套 + 复合嵌套 Step 2 — 嵌套序列预览与导出渲染投影（G8，R6）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R6，待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **前版基线**：
  - R1：`docs/plans/group-b-i007-speed-compound-nesting-step2-20261230.md`（`c8bd10e9765d9fe2f7c78909effaf51942ea87fe`，180 行）
  - R2：`docs/plans/group-b-i007-speed-compound-nesting-step2-20261230-r2.md`（`7e53834ef3180f1d6f4f6a6433cb0814527daa92`，199 行，音频已同意，美术设计/字幕导出/跨端共提 8 项修订）
  - R3：`docs/plans/group-b-i007-speed-compound-nesting-step2-20261230-r3.md`（`e0bf4b08ea46096b7205a6249479f4a108b7518b`，201 行，音频/美术设计/跨端 3/4 已同意，字幕导出指出 Web `wasmPreviewDocumentAt` 1 处必改）
  - R4：`docs/plans/group-b-i007-speed-compound-nesting-step2-20261230-r4.md`（`f77a74532033a6ae10484b945e6c7753bacdca62`，214 行，音频/美术设计/跨端 3/4 已同意，字幕导出指出 WASM 未导出 `sm_preview_layer_coverage`）
  - R5：`docs/plans/group-b-i007-speed-compound-nesting-step2-20261230-r5.md`（`56dd837a7cd36e8b20ba17312302183a6fdcdff4`，221 行，音频/美术设计/跨端 3/4 已同意，字幕导出指出 Web 单背景层漏算父 `opacityQ16`/`transform2d`）
- **源码基线**：远端 `feat/studio-foundation-20261125` 顶端 `56dd837a7cd36e8b20ba17312302183a6fdcdff4`（产品代码同 `3e2c40388961072a3aa4de6b64955f60e52acc05`）。`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。下文行号均按该基线核对。
- **路径缩写**：`DOC` = `packages/studio_document/lib`，`SDK` = `packages/studio_sdk/lib`，`UI` = `packages/studio_editor_ui/lib`，`DOCTEST` = `packages/studio_document/test`，`SDKTEST` = `packages/studio_sdk/test`，`TEST` = `packages/studio_editor_ui/test`。
- **核查环境说明**：本机无 `libstudio_media.so`，文档层与纯采样投影已在 `/workspace/i007-step2-audit` 副本实测，原生编码/播放链路为源码逐行核对，`/tmp/agent-repo` 保持干净。

### R5 → R6 修订对照（仅闭环字幕导出 R5 唯一必改项 + 0..1→0..255 像素换算提醒）

1. **（字幕导出必改 #1）Web 单背景层正确应用 `opacityQ16` 并显式拒绝非空 `transform2d`（§3.3 #5、§4 #7）**：当 `layers.length == 1 && layers.first.isBackground` 时，不再直接忽略父级效果填满纯色——若 `layers.first.transform2d != null`，显式抛出 `const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'WEB_WASM_PREVIEW_NEST_BACKGROUND_TRANSFORM_UNSUPPORTED')`；否则复用 `parseOpaqueSequenceBackgroundRgba` / `opaqueProgramBackgroundRgba`（`s5_video_track_stack.dart:57-92`）将 `0..1` 浮点 `backgroundRGBA` 转为 `0..255` 整数，再按 `layers.first.opacityQ16` 合成到不透明黑底（`r = (r * opacityQ16 + 32768) >> 16`，`g`/`b` 同理，`alpha = 255`），不解引用空 `assetId!` 且与桌面单背景层像素一致。

### R4 → R5 修订对照（仅闭环字幕导出 R4 唯一必改项 + 3 处排版/签名提醒）

1. **（字幕导出必改 #1）Web 预览多层嵌套显式拒绝（§3.3 #5、§4 #7）**：因 WASM 构建仅导出 `sm_preview`、未导出 `sm_preview_layer_coverage`（`packages/studio_web_media/lib/wasm_studio_media.dart:65-66`、`native/studio_media/wasm/build.sh:60`），`sm_preview` 会把透明度/变换/裁切直接合成在黑底上且 alpha 置 255，无法在 Web 侧实现与桌面一致的多层直通 alpha 叠绘。因此 `wasmPreviewDocumentAt` 改调 `graph.sampleLayersAt(time)` 后：
   - `layers.isEmpty` → 返回不透明黑 `SourcePreviewFrame`；
   - `layers.length == 1 && layers.first.isBackground` → 返回纯色 `backgroundRGBA` `SourcePreviewFrame`（绝不解引用 `assetId!`）；
   - `layers.length == 1 && !layers.first.isBackground` → 走既有单点 `WasmStudioMedia.preview(recipe)` 分支；
   - `layers.length > 1` → 显式抛出 `const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'WEB_WASM_PREVIEW_NEST_MULTILAYER_UNSUPPORTED')`（不产生黑底遮盖的失真画面，将 WASM `sm_preview_layer_coverage` 绑定留给独立 WASM 切片）。
2. **（3 处非阻塞顺手修正）**：`StudioException` 第二参数改为 `String`（`'WEB_WASM_EXPORT_NEST_UNSUPPORTED'` / `'WEB_WASM_PREVIEW_NEST_MULTILAYER_UNSUPPORTED'`，符合 `studio_contracts.dart:5-7`）；`registerWasmEncodeS1Override` 的嵌套检测放在 `243-249` 行 `RetimeMap` 循环**之前**；§3.3 #5 移回 §3.3 末尾（§3.4 之前）；文末版本标注更新为 R5。

### R2 → R3 修订对照（逐条闭环美术设计、字幕导出、跨端与音频提醒）

1. **（美术设计必改 #1 + 跨端必改 #4）`composeTransform2d` 传入画布像素宽高，在像素空间复合归一化锚点（§3.2 #2）**：对齐 `native/studio_media/src/studio_media.cpp:527, 535, 547-549` 与 `s5_still_alpha_effects.dart:186-219`，签名改为 `composeTransform2d(parent, child, {required double canvasWidth, required double canvasHeight})`，先换算 `axPx = anchorX * canvasWidth`、`ayPx = anchorY * canvasHeight`，构造 `M = T(axPx + tx, ayPx + ty) · R(deg) · S(sx, sy) · T(-axPx, -ayPx)`，正交校验拒绝切变（`NEST_TRANSFORM_SHEAR`），无损分解到 `anchorX: 0.0, anchorY: 0.0`（精确像素 `tx`/`ty`），并在 T3 补 1920×1080 `anchor=(0.5, 0.5)` 中心不变断言。
2. **（字幕导出必改 #1）统一嵌套片段允许的效果白名单，不误拒 `studio.fx/speedCurve` 与音频 `gain`（§2.1、§3.2 #1）**：视频嵌套片段允许静态 `opacity`、静态 7 键 `transform2d` 与 `studio.fx/speedCurve`；音频嵌套片段允许静态 `gain`（直接读取 `gain` 效果，不经 `officialClipGain` 误拒视频效果）。仅其余嵌套自身效果（光栅/调色/遮罩/运动/关键帧动画）报 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_CLIP_EFFECT_UNSUPPORTED`）。
3. **（字幕导出必改 #2 + 跨端必改 #1）明确 `isBackground` 与 `isGap` 区分、多层 `sampleFrame` 返回语义与外层防二次处理（§3.3 #1/#2）**：
   - `TimelineVideoPoint`（`DOC/timeline_graph.dart:47`）新增 `isBackground`、`backgroundRGBA`、`leafLocalTime`、`isNestedResolved`，并定义 **`isGap => assetId == null && !isBackground`**，保证纯背景层不被 `s1_native_cpu_frame_source.dart:315-320, 655-656` 当空隙跳过；
   - `sampleFrame(time)` 在 `sampleLayersAt(time)` 非空时返回顶层 `layers.last`（带 `isNestedResolved: true`，绝不返回 `isGap == true`）；解码入口（`_previewTimelineDocument`、单轨播放）统一遍历 `sampleLayersAt(time)` 底→顶叠绘，其中 `_fitPreviewFrameToSequenceCanvas` 显式传 `padAlpha: 0`；
   - `S1NativeCpuFrameSource`（`209-230, 274-282, 330-361, 655-656, 1773-1807`）对 `point.isNestedResolved == true` 跳过外层二次调色/运动遮罩/透明度处理。
4. **（跨端必改 #3）父透明度 `< 1` 叠加多层子序列显式拒绝，避免 75% 合成错误（§3.2 #3）**：当嵌套片段 `parentOpacityQ16 < 65536` 且该时刻解析出 **> 1 层**（含「不透明背景层 + 叶层」或「多条子视频轨」）时，因准确组透明度需离屏 Render-to-Texture（留给 Step 3），Step 2 显式抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`）；父 100% 不透明或仅单叶层时透明度乘法精确无误差。
5. **（跨端必改 #2）明确 `clipId = leafClipId`、`leafLocalTime` 透传与快照级效果拒绝（§3.3 #1/#2）**：
   - `TimelineVideoPoint.clipId` 显式设为 `layer.leafClipId`，`SDK/studio_sdk.dart:2332-2333, 2537` 的关键帧遮罩函数接收可选 `localTimeOverride` 并传入 `layer.leafLocalTime`；
   - 对 `NormalizedTimelineSnapshot` 上的快照级效果（`clipColorGrades` / `clipMotionMasks`，`program_compositor_contract.dart:124, 128`），`S1NativeCpuFrameSource` 在调用 `previewDocumentAt` 前检查 `layer.pathClipIds`（含父与所有叶），若存在非空条目则显式抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_SNAPSHOT_EFFECT_UNSUPPORTED`），绝不静默丢弃或用错误根时间求值。
6. **（跨端必改 #5）`adoptPreservedResources` 嵌套分支提前至早退判断之前（§3.3 #4）**：在 `SDK/studio_sdk.dart:4721-4729` 的 `if (opacity == 65536 && transform == null && raster == null) continue;` **之前**处理 `clip['source']['kind'] == 'sequence'`，按 `onlyNestClipId: clip['id']` 展开校验全部带效果的叶素材，不漏检「父无效果、仅子有效果」。
7. **（四方非阻塞项全部合入）**：`composedGainDb` 去掉不存在的 `childTrackGainDb`（仅累加各层嵌套片段静态 `gainDb` + 叶片段静态 `gainDb`）并按 `mix48k` 区间 `clamp(-96.0, 12.0)`；`projectJsonWithSingleVideoTrack`（`s5_video_track_stack.dart:333-347`）保留子序列效果转场供校验；`ResolvedNestedVideoLayer` 补 `sourceVersion`；`exportVideo` 旧根轨循环不再生成 `audioSegments`（全部由统一 `resolveNestedProgramAudioContributions` 循环生成）。

---

## 一、现状核查（按 `7e53834e` / `3e2c4038`）

### 1.1 嵌套片段在预览、音频、资源采纳与导出链路上的 5 处断裂点

| # | 位置 | 现状失败 | 根因 |
| --- | --- | --- | --- |
| R1（视频采样与解码） | `DOC/timeline_graph.dart:65, 116-127`、`SDK/studio_sdk.dart:765-820, 3718-3824` | 构造 `TimelineVideoGraph` 抛 `REF_NOT_FOUND`；`_previewTimelineDocument` 与单轨播放仅消费单个 `TimelineVideoPoint`。 | 只读 `sequences[0]` 查 `assets`，无跨层时间/透明度/变换投影，无多叶层叠绘。 |
| R2（多视频轨拆轨） | `DOC/s5_video_track_stack.dart:137-156, 333-347` + `SDK/s1_native_cpu_frame_source.dart:636-646` | 根序列多视频轨 + 子序列报 `DUPLICATE_ID at /sequences/tracks`；拆轨同时误删子序列效果转场。 | `projectJsonWithSingleVideoTrack` 与首视频轨重排遍历了全部 `sequences` 而非仅根序列。 |
| R3（节目音频三处） | `SDK/product_shell_program_audio_evaluator.dart:83, 135-138`、`SDK/studio_sdk.dart:5373, 5414-5416`、`SDK/studio_sdk.dart:5757, 5832-5919` | 分别抛 `ASSET_MISSING`、`StateError`（`singleWhere`），或导出按根 `clip['id']` 匹配不到子片段导致静默无声。 | 三处均只读根序列并用根 `clip['source']['id']` 查 `assets` / 按根 `clip['id']` 组装 `audioSegments`。 |
| R4（导出片段循环） | `SDK/studio_sdk.dart:5779, 5786-5789, 5927-5940` | 多视频轨导出 `assets[id] as Map` 抛 `TypeError`；单视频轨还会调 `videoGraph!.encoderSegment(clip['id'], ...)`。 | 假定每个根片段直接对应单个 asset 与单个 encoderSegment。 |
| R5（资源采纳资格） | `SDK/studio_sdk.dart:4717-4732`（`adoptPreservedResources`） | `TimelineVideoGraph` 放行嵌套后，带效果的视频嵌套片段在 `4730` 行 `singleWhere` 抛 `StateError`；父无效果仅子有效果会被 `4727-4729` 早退漏检。 | 直接用根轨道 `clip['source']['id']` 查 `definition['assets']` 且未前置展开嵌套片段。 |

### 1.2 字幕与诚实门边界

- **字幕（无需改产品代码）**：字幕仅存于根字幕轨（`DOC/local_admission.dart:283-285, 304-306`、`DOC/validator.dart:377`），由预览（`program_compositor_monitor.dart:538`）与导出（`studio_sdk.dart:6087`）在视频合成后叠绘。T7 补回归测试。
- **诚实门保持不变**：`SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false`（`DOC/speed_mapping_display.dart:16, 51, 52, 151-153`、`DOC/track_edit_availability_display.dart:57` 及相关冻结测试与证据契约）本步**不翻转**。

---

## 二、Step 2 范围

### 2.1 本步交付

1. 修复 `projectJsonWithSingleVideoTrack` 与 `S1NativeCpuFrameSource` 仅作用于根序列，保留子序列轨道与效果转场（修 R2）。
2. 新增纯只读文档层投影 `DOC/nest_render_projection.dart`（零 `dart:io`，100% Web 可编译，绝不写回 `ProjectDocument`）：
   - 在线引脚校验：历史引脚报 `NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED`，版本缺失报 `SOURCE_VERSION_MISSING`，环报 `NEST_CYCLE`，深度 > 8 报 `NEST_DEPTH`，嵌套片段及子序列内转场报 `UNSUPPORTED_EDIT_TECHNIQUE`；
   - 允许的嵌套片段自身效果白名单：视频嵌套允许静态 `opacity`、静态 7 键 `transform2d`、`studio.fx/speedCurve`；音频嵌套允许静态 `gain`。其余嵌套自身效果显式报 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_CLIP_EFFECT_UNSUPPORTED`）；
   - 视频投影：支持单层 / A→B→C 多层 / 共享子序列 / 子序列多视频轨叠层 / 子序列不透明 `backgroundRGBA` 背景层 / 常速与变速曲线跨层复合（`clipSourceOffsetAt(clip, timelineLocal, {project})`）/ 裁短（`sourceRange.start > 0`）/ 像素空间 7 键 `transform2d` 复合（切变报 `NEST_TRANSFORM_SHEAR`）/ 叶片段按 `leafClipId` + `leafLocalTime` 求值；父透明度 `< 1` 且子序列解析出 > 1 层时显式报 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`；
   - 音频投影：支持全线性常速的纯音频 / 内嵌音频 / 音视频复合片段，逐层遵守 `muted` / `solo` / `enabled`，归属根 `trackId`/`busId`，逐层累加静态 `gainDb` 并 `clamp(-96.0, 12.0)`，输出精确复合线性 `effectiveRate`；任意祖先或子片段含曲线/`piecewise`/增益自动化时显式报 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`。
3. 完整接入 `DOC/timeline_graph.dart`、`SDK/s1_native_cpu_frame_source.dart`、`SDK/product_shell_program_audio_evaluator.dart` 与 `SDK/studio_sdk.dart`（`_previewTimelineDocument`、单轨播放、`adoptPreservedResources`、`playTimeline` 音频、`exportVideo` 音频段与素材探测），预览与导出 PEC 逐字段一致，非嵌套工程输出与现状逐值一致。

### 2.2 留给 Step 3 及以后

- 历史引脚（`retainedSources`）经由已校验快照字节的画面与音频渲染；
- 离屏 Render-to-Texture（支持父透明度 `< 1` 叠多层子序列、嵌套片段自身调色/蒙版/光栅效果、快照级 `clipColorGrades`/`clipMotionMasks`、2D 切变矩阵）；
- 嵌套音频跨层变速曲线（二次曲线复合）与增益自动化重采样；
- 原生 `libstudio_media.so` 真机预览与 MP4 导出端到端像素/PCM 校验，及据此评审 `nestRuntimeOpened`。

---

## 三、目标设计

### 3.1 修复多视频轨拆轨与重排（`DOC/s5_video_track_stack.dart:137-156, 333-347`、`SDK/s1_native_cpu_frame_source.dart:636-646`）

- `projectJsonWithSingleVideoTrack`：确定 `rootId = d['rootSequenceId'] as String? ?? (sequences.first as Map)['id'] as String`，仅当 `seq['id'] == rootId` 时替换视频轨为 `[videoTrack]`，其余子序列 `tracks` 原样深拷贝保留；`333-347` 过滤效果转场时保留所属片段仍在 `keptClipIds`（含子序列片段）内的效果转场，避免多轨根序列绕过子序列转场拒绝。
- `s1_native_cpu_frame_source.dart:636-646`：首视频轨移到索引 0 仅对根序列执行。

### 3.2 新增 `DOC/nest_render_projection.dart`（由 `DOC/studio_document.dart` 导出）

导出常量：
```dart
const nestHistoricalPinRenderUnsupported =
    'NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED';
```

提供五个纯只读 API：

1. **`validateNestedClipForRender(Map<String, dynamic> d, Map clip, {required bool allowSourceCanvasMismatch, required Map<String, Map> assetsById, required Map canvas})`**
   - 校验在线引脚（历史引脚抛 `StudioException(nestHistoricalPinRenderUnsupported, clipId)`，缺失抛 `SOURCE_VERSION_MISSING`）、环（`NEST_CYCLE`）、深度 > 8（`NEST_DEPTH`，分支独立 `visited`）；
   - 校验转场：若 `d['transitions']`（或全部效果转场类型）涉及嵌套片段或其子序列内任一片段，抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_TRANSITION_UNSUPPORTED')`；
   - 校验嵌套片段自身效果白名单：视频嵌套片段仅允许静态 `opacity`、静态 7 键 `transform2d` 与 `studio.fx/speedCurve`；音频嵌套片段仅允许静态 `gain`。遇到其余效果或带关键帧动画的 `opacity`/`transform2d` 时，抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_CLIP_EFFECT_UNSUPPORTED')`；
   - 校验自身 `timeMap`（`speedCurveMapForClip` 或 `RetimeMap.fromClipTimeMap`），并递归校验子序列内所有启用视频片段的叶素材/流与画布约束。

2. **`composeTransform2d(Map<String, dynamic>? parent, Map<String, dynamic>? child, {required double canvasWidth, required double canvasHeight}) -> Map<String, dynamic>?`**
   - 两者均 `null` 返回 `null`；一侧为 `null` 返回另一侧规范副本；
   - 对 7 键 `(tx, ty, sx, sy, deg, ax, ay)` 先换算像素锚点 `axPx = ax * canvasWidth`、`ayPx = ay * canvasHeight`，构造像素空间 2×3 仿射矩阵 `M = T(axPx + tx, ayPx + ty) · R(deg) · S(sx, sy) · T(-axPx, -ayPx)`，计算 `M_comp = M_parent · M_child`（线性部分 `A = [[a, b], [c, d]]`，像素平移 `(e, f)`）；
   - 正交性校验：若 `|a*b + c*d| > 1e-6 * max(1.0, sqrt(a*a+c*c) * sqrt(b*b+d*d))`，抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_TRANSFORM_SHEAR')`；
   - 无切变时无损分解为 7 键 `transform2d`（`anchorX: 0.0, anchorY: 0.0`，精确像素 `translateX: e, translateY: f`，通过 `validateTransform2d`）。

3. **`resolveNestedVideoLayersAt(Map<String, dynamic> d, Q rootTime, {String? onlyRootVideoTrackId}) -> List<ResolvedNestedVideoLayer>`**
   - 每个 `ResolvedNestedVideoLayer` 包含：`isBackground`、`backgroundRGBA`、`assetId`、`sourceVersion`、`streamId`、`sourceTime`、`leafClipId`、`leafLocalTime`、`pathClipIds`、`opacityQ16`、`transform2d`、`rasterEffects`、`isStillImage`。
   - 命中普通素材片段：按现有逻辑产出 1 个叶层（`leafClipId = clip['id']`、`leafLocalTime = rootTime - clipStart`）。
   - 命中嵌套片段：
     - 校验在线引脚 / 环 / 深度 / 嵌套片段效果白名单；
     - 收集该嵌套片段在本时刻产生的所有子层 `subLayers`：
       - 若子序列 `backgroundRGBA` alpha > 0，先追加 1 个背景层（`isBackground: true`、`backgroundRGBA`、初始 `opacityQ16 = 65536`、`transform2d = null`）；
       - 计算 `childTime = Q.fromJson(clip['sourceRange']['start']) + clipSourceOffsetAt(clip, rootTime - clipStart, project: d)`；
       - 若 `childTime >= 0 && childTime < childDuration`，底→顶递归解析子序列全部可见视频轨加入 `subLayers`；
     - **组透明度精确守卫**：若 `parentOpacityQ16 < 65536 && subLayers.length > 1`，抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED')`；
     - 对 `subLayers` 中每一层复合 `opacityQ16 = ((parentOpacityQ16 * childOpacityQ16) + 32768) >> 16` 与 `transform2d = composeTransform2d(parentTransform2d, childTransform2d, canvasWidth: cw, canvasHeight: ch)`，保留 `leafClipId`、`leafLocalTime`（`childTime - childClipStart`）与叶片段 `rasterEffects`；
     - 绝不向 `ProjectDocument` 写回任何展开片段。

4. **`resolveNestedProgramAudioContributions(Map<String, dynamic> d, {required bool includeEmbeddedAudioInProgramAudio}) -> List<ResolvedNestedAudioContribution>`**
   - 产出字段：`rootTrackId`、`busId`、`leafAssetId`、`leafStreamId`、`leafClipId`、`embeddedFromVideo`、`rootStart`、`rootDuration`、`leafSourceStart`、`leafSourceDuration`、`effectiveRate`（线性有理数 `Q`）、`composedGainDb`（`double`，已 `clamp(-96.0, 12.0)`）、`isNested`、`rawLeafClip`。
   - 根序列调用 `collectProgramAudioContributions`，普通素材贡献原样透传（`isNested: false`，零回归）。
   - 嵌套片段贡献（`isNested: true`）：
     - 校验在线引脚 / 环 / 深度 / 转场；
     - 校验全线性与无自动化：若任意祖先嵌套片段或子片段含 `speedCurveMapForClip != null`、`timeMap['kind'] != 'linear'`、增益自动化或 `_clipAudioGainCurvesByClipId`，抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED')`；
     - 按同源模式收集子贡献（`embeddedFromVideo == true` 收集子视频轨内嵌音，若子序列同时含独立音频轨报 `AUDIO_SOURCE_MODE_AMBIGUOUS`；`embeddedFromVideo == false` 收集子音频轨），逐层遵守子序列 `muted` / `solo` / `enabled`；
     - 取交集 `[ovStart, ovEnd)` 按父线性速率 `r_p` 映射回根时间线 `[rootT0, rootT1)`，计算叶源窗与 `effectiveRate = r_p * r_child`；
     - 累加静态增益：仅从各层嵌套片段与叶片段直接读取静态 `gain` 效果（不经 `officialClipGain` 误拒视频效果，不读不存在的轨道 `gainDb`），总和 `clamp(-96.0, 12.0)`；`rootTrackId` 与 `busId` 归属根轨道。

5. **`resolveNestedExportAssetRefs(Map<String, dynamic> d, {String? onlyNestClipId}) -> List<ResolvedNestedExportLeaf>`**
   - 按需（全工程或仅指定 `onlyNestClipId`）扁平化列出启用的叶视频/音频素材引用及复合静态 `opacityQ16`/`transform2d`/`rasterEffects`，供 `exportVideo` 与 `adoptPreservedResources` 共用。

### 3.3 接入视频、音频、资源采纳与导出链路（保证 PEC）

1. **`DOC/timeline_graph.dart`**：
   - `TimelineVideoPoint`（`47` 行）：新增 `isBackground`（默认 `false`）、`backgroundRGBA`、`leafLocalTime`、`isNestedResolved`（默认 `false`），并将 **`isGap` 改为 `assetId == null && !isBackground`**；嵌套叶层的 `clipId` 显式设为 `layer.leafClipId`；
   - 构造函数（`116-146`）：`source['kind'] == 'sequence'` 调用 `validateNestedClipForRender`；
   - 新增 `List<TimelineVideoPoint> sampleLayersAt(Q time)`：普通工程返回 `[sampleFrame(time)]`（空隙返回 `[]`）；含嵌套片段时调用 `resolveNestedVideoLayersAt(_document, time, onlyRootVideoTrackId: trackId)` 逐层转 `TimelineVideoPoint`（带 `isNestedResolved: true`）；
   - `sampleFrame(Q time)`：对嵌套片段返回 `layers.isEmpty ? gap : layers.last`（保持 `isGap == false`）。
2. **`SDK/studio_sdk.dart`（`_previewTimelineDocument` `3718-3824`、单轨播放 `765-820`、关键帧遮罩 `2332-2333, 2537`）+ `SDK/s1_native_cpu_frame_source.dart`**：
   - `_previewTimelineDocument` 与单轨播放分支统一改调 `graph.sampleLayersAt(time)`：
     - 0 层 → 渲染根背景/空隙；
     - 1 层且 `!isBackground` → 沿用既有 `previewAssetSource` + `_fitPreviewFrameToSequenceCanvas` 路径（叶遮罩关键帧传 `localTimeOverride: point.leafLocalTime`）；
     - 多层或含 `isBackground` → 按底→顶顺序逐层解码（背景层纯色填充 + 复合透明度/变换；叶素材层 `previewAssetSource` + `_fitPreviewFrameToSequenceCanvas(..., padAlpha: 0)` + 叶遮罩传 `localTimeOverride: point.leafLocalTime`），逐层 alpha-over 叠绘；
   - `S1NativeCpuFrameSource`：
     - 调用 `previewDocumentAt` 前检查当前活跃嵌套层 `pathClipIds` 是否存在非空 `snapshot.clipColorGrades` / `snapshot.clipMotionMasks`，存在则显式抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_SNAPSHOT_EFFECT_UNSUPPORTED`）；
     - 对 `point.isNestedResolved == true` 跳过外层 `singleMotionNonIdentity` / `_gradeClipRgba` / `_applyClipMotionMaskRgba` / 透明度二次处理（`209-230, 274-282, 330-361, 1773-1807`）；`315-320` 与 `655-656` 因 `isGap => assetId == null && !isBackground` 不再跳过子序列背景层。
3. **三处音频段构建统一（`SDK/product_shell_program_audio_evaluator.dart` + `SDK/studio_sdk.dart:5373-5475, 5757-5919`）**：
   - 共享纯函数 `nestedAudioSegmentFields(d, contribution)`：`isNested == false` 沿用 `officialClipGainForAudioSegment(d, rawLeafClip)`（零回归）；`isNested == true` 写入根 `busId`/根 `trackId`、`'gainDb': composedGainDb`、`'timeMap': {'kind': 'linear', 'rate': effectiveRate.toJson()}`；
   - `ProductShellProgramAudioEvaluator`、`playTimeline`（`5373-5475`，消除 `5414` `singleWhere` `StateError`）与 `exportVideo`（`5757-5919`，直接遍历 `resolveNestedProgramAudioContributions` 组装全部 `audioSegments`，旧根轨循环不再重复生成 `audioSegments`）三处全部接入，逐字段 PEC 一致。
4. **`exportVideo` 视频循环与 `adoptPreservedResources`（`SDK/studio_sdk.dart:4715-4755, 5775-5942`）**：
   - `exportVideo` 根轨视频循环（`5775-5941`）：`clip['source']['kind'] == 'sequence'` 时通过 `resolveNestedExportAssetRefs(d, onlyNestClipId: clip['id'])` 校验/探测叶素材（不再 `assets[id] as Map`），跳过 `5779` 原始 `RetimeMap` 与 `5927-5940` 的 `videoGraph!.encoderSegment(...)`；
   - `adoptPreservedResources`（`4717-4755`）：在 `4721-4729` 早退判断**之前**判断 `clip['source']['kind'] == 'sequence'`，调用 `resolveNestedExportAssetRefs(definition, onlyNestClipId: clip['id'])` 对每个带效果的叶素材做资格验证（不再 `singleWhere` 抛 `StateError`，也不漏检「父无效果、仅子有效果」）。

5. **Web 预览与导出对齐（`apps/studio_web/lib/wasm_program_compositor.dart:57-151, 241-262`）**：
   - `wasmPreviewDocumentAt` 改调 `final layers = graph.sampleLayersAt(time);`：
     - `layers.isEmpty`：返回与现有 gap 一致的不透明黑 `SourcePreviewFrame`；
     - `layers.length == 1 && layers.first.isBackground`：若 `layers.first.transform2d != null` 显式抛 `const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'WEB_WASM_PREVIEW_NEST_BACKGROUND_TRANSFORM_UNSUPPORTED')`；否则复用 `parseOpaqueSequenceBackgroundRgba`（`0..1` → `0..255`）并按 `layers.first.opacityQ16` 合成到不透明黑底（`r/g/b = (c * opacityQ16 + 32768) >> 16, a = 255`）填充 `SourcePreviewFrame`（绝不解引用空 `assetId!`）；
     - `layers.length == 1 && !layers.first.isBackground`：走既有单点 `WasmStudioMedia.preview(recipe)` 分支（非嵌套与单层嵌套零回归）；
     - `layers.length > 1`：因 WASM 尚未导出 `sm_preview_layer_coverage`（`native/studio_media/wasm/build.sh:60`），`sm_preview` 会把透明度/变换/裁切压平到黑底（alpha=255），故显式抛出 `const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'WEB_WASM_PREVIEW_NEST_MULTILAYER_UNSUPPORTED')`；
   - `registerWasmEncodeS1Override`：在 `243-249` 行 `RetimeMap` 循环**之前**检查根视频片段，若存在 `source['kind'] == 'sequence'`，显式抛出 `const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'WEB_WASM_EXPORT_NEST_UNSUPPORTED')`（不落入 `WEB_WASM_EXPORT_RETIME_NOT_MAPPED` 或 `WEB_WASM_MEDIA_URI_MISSING`）。

### 3.4 不变量

- 不改 schema、`user_version`、`EditOperation`、`u3` 白名单、`open_nested.dart` 或字幕渲染代码。
- 不翻转 `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false`。
- `DOC/nest_render_projection.dart` 及所有 `studio_document` 文件不导入 `dart:io`，Web 可编译。

---

## 四、修改文件清单（仅编码阶段修改）

1. 新增 `packages/studio_document/lib/nest_render_projection.dart`（并在 `packages/studio_document/lib/studio_document.dart` 导出）。
2. `packages/studio_document/lib/s5_video_track_stack.dart`：`projectJsonWithSingleVideoTrack` 仅替换根序列视频轨并保留子序列效果转场。
3. `packages/studio_document/lib/timeline_graph.dart`：`TimelineVideoPoint` 补 `isBackground`/`backgroundRGBA`/`leafLocalTime`/`isNestedResolved` 与 `isGap => assetId == null && !isBackground`，接纳在线嵌套校验并新增 `sampleLayersAt(Q time)`。
4. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：仅根序列重排首视频轨、快照级效果拒绝、对 `isNestedResolved` 跳过外层二次处理。
5. `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`：改用 `resolveNestedProgramAudioContributions` 与统一嵌套音频段字段。
6. `packages/studio_sdk/lib/studio_sdk.dart`：`_previewTimelineDocument` 与单轨播放接入 `sampleLayersAt`（含 `padAlpha: 0` 与 `localTimeOverride`）；`adoptPreservedResources` 前置嵌套分支；`playTimeline` 与 `exportVideo` 音频段统一遍历 `resolveNestedProgramAudioContributions`；`exportVideo` 视频循环走叶素材探测并跳过 `encoderSegment` 与旧重复音频段生成。
7. `apps/studio_web/lib/wasm_program_compositor.dart`：`wasmPreviewDocumentAt` 改用 `sampleLayersAt`（单背景层应用 `opacityQ16` 合成黑底、带 `transform2d` 显式报 `WEB_WASM_PREVIEW_NEST_BACKGROUND_TRANSFORM_UNSUPPORTED`、绝不解引用空 `assetId!`，多层显式报 `WEB_WASM_PREVIEW_NEST_MULTILAYER_UNSUPPORTED`）；`registerWasmEncodeS1Override` 在 `RetimeMap` 循环前对嵌套片段显式报 `WEB_WASM_EXPORT_NEST_UNSUPPORTED`。
8. 新增 `packages/studio_document/test/nle/compound/group_b_i007_step2_nest_render_projection_20261230_test.dart`（覆盖 T1–T8 文档层与 PEC）。
9. 新增 `packages/studio_sdk/test/group_b_i007_step2_nest_render_sdk_20261230_test.dart`（覆盖无原生库可运行的预览/导出音频段 PEC 一致性与叶素材解析测试）。

既有测试一律不改，只原样重跑。

---

## 五、测试与验收矩阵（T1–T8）

- **T1（单层在线复合视频采样、背景层与零回归）**：单层复合通过 `TimelineVideoGraph` 与 `sampleFrame` / `sampleLayersAt`，零 `REF_NOT_FOUND`；非嵌套工程逐值一致；子序列空隙命中不透明 `backgroundRGBA` 时产出 `isBackground == true && isGap == false` 背景层。
- **T2（A→B→C 多层嵌套、共享子序列与零写回）**：3 层嵌套与双父级共享子序列准确解析叶素材与精确源时间，不误报 `NEST_CYCLE`，输入 `ProjectDocument` 哈希零变化。
- **T3（常速 2x/0.5x、裁短、`transform2d` 像素空间复合/切变拒绝与效果边界）**：
  - 2x/0.5x 与 `sourceRange.start > 0` 的源时间及 `leafLocalTime` 与等价平铺时间线一致；
  - 1920×1080 画布下 `anchor=(0.5, 0.5)` 复合缩放/旋转后像素中心 `(960, 540)` 不变且通过 `validateTransform2d`；
  - 父非均匀缩放 + 子非 90° 旋转切变报 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_TRANSFORM_SHEAR`）；
  - 父透明度 `< 1` 叠加多层子序列（含背景层+叶层）报 `NEST_PARENT_OPACITY_MULTILAYER_UNSUPPORTED`；
  - 视频嵌套片段挂 `studio.fx/speedCurve` 放行，挂光栅/调色/遮罩报 `NEST_CLIP_EFFECT_UNSUPPORTED`。
- **T4（视频变速曲线跨层复合）**：嵌套片段挂曲线、子片段挂曲线、父常速 × 子曲线 / 父曲线 × 子常速的复合采样源时间与数学解析值逐点一致。
- **T5（节目音频跨层展开、增益累加、线性速率与曲线/自动化拒绝）**：
  - 纯音频、内嵌音频、音视频复合片段展开为叶音频段，零 `ASSET_MISSING`，归属根 `trackId`/`busId`，父/子 `muted`/`solo`/`enabled` 生效；
  - 跨层静态 `gainDb` 累加并 `clamp(-96.0, 12.0)`，全线性复合 `effectiveRate` 输出 `linear` `timeMap`；
  - 嵌套音频含变速曲线、`piecewise` 或增益自动化报 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`；
  - `SDKTEST` 验证 `ProductShellProgramAudioEvaluator` / `playTimeline` / `exportVideo` 三处音频段逐字段 PEC 一致。
- **T6（多视频轨拆轨与子序列多轨叠层）**：2 条根视频轨 + 复合片段调用 `projectJsonWithSingleVideoTrack` 零 `DUPLICATE_ID` 且保留子序列效果与子序列效果转场；子序列含 2 条视频轨时 `sampleLayersAt` 按底→顶顺序返回背景层 + 2 个叶层（`clipId == leafClipId`）。
- **T7（历史引脚、环、深度 > 8、转场、根字幕与 `adoptPreservedResources`）**：历史引脚报 `NEST_HISTORICAL_PIN_RENDER_UNSUPPORTED`；环报 `NEST_CYCLE`、深度 > 8 报 `NEST_DEPTH`；接触嵌套或子序列内转场报 `NEST_TRANSITION_UNSUPPORTED`；父无效果仅子有效果时 `resolveNestedExportAssetRefs` 正确产出叶素材；根字幕轨 `captionEntriesFromProjectJson` 正常产出。
- **T8（PEC、诚实门、回归与静态检查）**：
  - 预览与导出消费同一投影，叶视频层与叶音频段逐值一致；
  - `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变；
  - 原样重跑 Step 1 文档回归、`SDKTEST/nested_writeback_no_blob_test.dart` 与 `TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（0 新增违规）；
  - `flutter analyze` 对全部 9 个修改/新增文件（含 `apps/studio_web/lib/wasm_program_compositor.dart`）0 问题；`studio_document` 新增文件无 `dart:io`。

---

## 六、诚实边界与流程守则

- 本稿为 R6，只读核查并修订规划；产品代码未修改，未推送，`/tmp/agent-repo` 保持干净。
- 本机无 `libstudio_media.so`，本步不宣称原生端到端 MP4 像素编码或 V-003 真机播放已通过验收。
- `SPEED_NEST_RUNTIME_CLOSED`、`nestRuntimeOpened == false`、`inChildPersistOpened == false` 保持不变。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码。
- 不合入 `main`。
