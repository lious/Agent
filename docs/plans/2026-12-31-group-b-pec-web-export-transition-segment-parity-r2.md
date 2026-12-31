# 组 B #1（PEC）：Web 预览（`sm_preview`）与 Web 导出（`sm_export`）单轨全 9 类原生转场、文档级不透明度/变换/光栅效果与禁用片段双端对齐（R2）

- **状态**：R2 规划稿（回应跨端 R1 必改项与非阻塞提醒，将 Web 预览漏传的 7 类转场与 `secondary.rasterEffects` 一并闭合；待字幕导出、音频、跨端、美术设计 **4/4 审核同意**后方可编码）
- **目标分支**：`feat/studio-foundation-20261125`（严禁合入 `main`）
- **基线提交**：`origin/feat/studio-foundation-20261125` = `c612cf00249c9f3c8dd69a7dc72c0c43e413bc9e`（父提交 `bcd3f3a0`，新增 R1 规划稿）；`origin/main` = `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。修订前已 `git fetch`，`/tmp/agent-repo` 工作树保持只读、未改动。
- **规划文件路径**：`docs/plans/2026-12-31-group-b-pec-web-export-transition-segment-parity-r2.md`（草稿暂存 `/workspace/agent-planning-drafts/2026-12-31-group-b-pec-web-export-transition-segment-parity-r2.md`，未推送、未送审）
- **跨账号零重叠核验**（只读核对 `bcd3f3a0` 的 `docs/plans/HANDOFF.md`）：另一账号主攻组 B #2/#3 商业化 UI polish（M/X/A/C 系列）、快捷键线、预览画布交互线与 i18n 线；其未完成项为 Slice X40（`packages/studio_peer_io/lib/compute_live_failover_runner.dart` 及测试，代码 `357b59c7` 待修订）。本账号其他进行中项：组 A #4（`professional_workbench_controller.dart` 本地 AI 与调度段、`effect_dependency_cascade.dart`）、i18n 第二刀（规划待跨端）。本切片只改 `apps/studio_web/lib/wasm_program_compositor.dart` 并新增 1 个 Web 测试文件，与上述全部认领文件**零重叠**。
- **依赖与平台守卫**：零 `pubspec.yaml` 改动，零新增依赖，零新增 `dart:io`；不改 `studio_document`、`studio_sdk`、`studio_web_media`、native/wasm 构建、任何 UI 文案。`TimelineVideoGraph.compileDissolves` 已由 `packages/studio_document/lib/studio_document.dart:7` 导出，`wasm_program_compositor.dart` 已 `import 'package:studio_document/studio_document.dart'`，无需新增 import。

---

## R2 修订说明（回应 R1 审核意见）

R1（`c612cf00`）获音频、美术设计、字幕导出 3/4 同意，跨端指出 **1 项必改**：
1. **（必改，跨端）补齐 Web 预览 `wasmPreviewDocumentAt`（`:168-192`）漏传的 7 类原生转场与 `secondary.rasterEffects`**：现网 `wasmPreviewDocumentAt` 仅向 `sm_preview` 写入 `secondary`/`mixQ16`/`lumaWipe`，漏传 `push`/`slide`/`wipe`/`dipToColor`/`irisWipe`/`clockWipe`/`zoom` 与右腿 `secondary.rasterEffects`（导致该 7 类转场在 Web 预览退化为 `mixQ16 == 0` 仅显示左腿）。R2 在同一文件 `apps/studio_web/lib/wasm_program_compositor.dart:168-192` 按桌面 `studio_sdk.dart:1164-1204` 同一契约补齐全部 9 类转场字段与 `secondary.rasterEffects`，实现 **Web 预览与 Web 导出双端对齐**，并在 T2 同时捕获并断言 `sm_preview` 与 `sm_export` 配方一致。
2. **（采纳非阻塞提醒，跨端）**：
   - 单段补齐（`:414-421`）若段内含 `opacityFramesQ16` 或 `transformFrames`，同步以末项补齐至 `frameCount`，避免触发原生 `OPACITY_SCHEDULE_RANGE`/`TRANSFORM_SCHEDULE_RANGE`（纳入 T5）；
   - `byClip` 挂载明确保留现有 `snapshot.mediaBinUriByAssetId` 回退路径（`:344-346`）；
   - 禁用片段挂启用 `Push` 等转场时由 `compileDissolves` 以 `GRAPH_SOURCE_REQUIRED` Fail-Closed（纳入 T4）；
   - §6 假 host 明确补齐 `previewSync`（返回 JSON 字符串）与 `exportSync`（返回 JSON 字符串）、`readBytes`（返回非空 `Uint8Array`）及非空媒体字节。

---

## §1 现状盘点（精确文件与行号，只读实查 `bcd3f3a0`）

### 1.1 Web 预览基准

- `apps/studio_web/lib/wasm_program_compositor.dart:48-73` `tryCreateWasmProgramCompositor` 把 `S1NativeCpuFrameSource` 作为 `nativeFrameSource`，解码走 `wasmPreviewDocumentAt`（`:76-198`）。
- 单轨普通（无专业非恒等调色/蒙版/调节/倒放定格）转场：`S1NativeCpuFrameSource` 经 `previewDocumentAt` 采样，`wasmPreviewDocumentAt:154-191` 目前**只写入了 9 类中的 2 类**（`secondary`/`mixQ16` 叠化与 `lumaWipe`），**漏传了其余 7 类原生转场（`push`/`slide`/`wipe`/`dipToColor`/`irisWipe`/`clockWipe`/`zoom`）以及右腿 `secondary.rasterEffects`**；这 7 类在 `timeline_graph.dart:741-992` 采样时 `mixQ16 == 0`，原生 `sm_preview`（`studio_media.cpp:1780-1781`）据此退化为 0% 叠化（只显示左腿）。本切片在同文件一并补齐 `wasmPreviewDocumentAt` 的全部 9 类转场字段与 `secondary.rasterEffects`。
- `wasmPreviewDocumentAt` 同时传递 `opacityQ16`（`:181`）、`transform2d`（`:182`）、`rasterEffects`（`:183`）；`TimelineVideoGraph.sample` 对 `enabled == false` 片段跳过（`packages/studio_document/lib/timeline_graph.dart:999`），对 `studio.fx/speedCurve` 经 `clipSourceOffsetAt` 求源时间（`:1022`）。
- 单视频轨被静音（`muted == true`）时，`s1_native_cpu_frame_source.dart:257-285` 因 `visibleVideoTracks` 为空直接返回序列背景填充。

### 1.2 Web 导出（`registerWasmEncodeS1Override`，`:212-490`）逐片段拼段，未映射以下内容

| # | 位置 | 现状 | 与 Web 预览的差异 |
| --- | --- | --- | --- |
| G1 | `:340-392` 逐片段生成 `segments` | 只写 `path/startFrame/frameCount/sourceStart/streamIndex: 0`，完全不读 `transitions[]` 与 8 类 `effects[]` 转场 | 文件头注释 `:206-207` 自述「Dissolve/luma secondary on export segment recipe not yet mapped」。转场两端片段时间线区间相邻不重叠，导出**静默成功但输出硬切**，预览为转场画面 |
| G2 | `:386-388` | 仅当 `clip['opacityQ16'] is int` 才写不透明度；schema 中片段不透明度存于 `opacity` 效果（`clipOpacityQ16`，`effect_registry.dart:9-25`），`opacityQ16` 不是片段字段 | 文档级静态与关键帧不透明度在导出中被静默丢弃 |
| G3 | `:378-390` | 不写 `transform2d` / `transformFrames` | 文档级 2D 变换（静态与关键帧）导出丢失 |
| G4 | `:378-390` | 不写 `rasterEffects`（crop / colorBasic） | 文档级裁切与基础调色导出丢失 |
| G5 | `:346-348` | 只过滤 `source != null`，不过滤 `enabled == false` | 禁用片段仍被导出；若与启用片段同区间还会误报 `SEGMENT_OVERLAP_OR_RANGE` |
| G6 | `:329-336` | 只检查 `timeMap` 为 linear 且 `rate == 1` | 启用的 `studio.fx/speedCurve` 若平均速率为 1，`timeMap.rate` 亦为 1，导出按线性 1x 取样，预览按曲线取样，静默分歧 |
| G7 | `:302-311` | 不看轨道 `muted`/`solo` | 单视频轨静音时预览输出背景，导出仍输出该轨画面 |

### 1.3 可复用的既有编译器

`packages/studio_document/lib/timeline_graph.dart:373-715` `TimelineVideoGraph.compileDissolves(Map<String, Map<String, dynamic>> byClip)`：

1. 以片段边界 + 全部 9 类转场窗口边界切分区间（`:379-470`），逐区间 `sample(time)`。
2. `node()`（`:471-497`）输出 `path`、`streamIndex`、`sourceStart = p.sourceTime`（区间起点源时间，含转场手柄区）、`transform2d`/`transformFrames`（`transformScheduleRange` + `transformRecipeFields`，恒等时省略）、`rasterEffects`、静态 `opacityQ16` 或逐帧 `opacityFramesQ16`。
3. 有 `secondary` 时输出右腿节点，并按类型输出 `zoom`/`clockWipe`/`irisWipe`/`dipToColor`/`wipe`/`slide`/`push`/`lumaWipe` 的逐帧 `progress`，或叠化 `mixFramesQ16`（`:700-711`，`dissolveMixQ16` `:1034-1037`）。
4. `sample` 跳过 `enabled == false` 片段（`:999`），间隙区间 `point.isGap` 直接跳过（不产出段）。
5. 构造 `TimelineVideoGraph` 会执行 `requireLocalEditingWritable`（`:104`），其中 `requireDissolveProfile`（`local_admission.dart:429-446`）拒绝 `audioEqualPower`、非 linear curve、`missingHandlePolicy != 'reject'`，与预览同一准入。
6. 该编译器即桌面 Foundation 旧原生整段渲染分支所用配方（`studio_sdk.dart:6417-6419`），字段契约与 `sm_export` 一致：native `render` 接受段级 `secondary`（键 `path/sourceStart/streamIndex` 加可选变换/不透明度/光栅）、`mixFramesQ16` 长度须等于段帧数且取值 0..65536（`native/studio_media/src/studio_media.cpp:2130-2212`），wasm 构建同一份 `studio_media.cpp`。

---

## §2 目标、非目标、依赖与零 `dart:io` 边界

### 2.1 目标（In Scope）

1. **G1（预览 + 导出双端对齐）**：
   - Web 预览 `wasmPreviewDocumentAt`（`:168-192`）补齐其余 7 类原生转场（`push`/`slide`/`wipe`/`dipToColor`/`irisWipe`/`clockWipe`/`zoom` 各调用 `?.toRecipe()`，且仅当 8 类非叠化转场全为 `null` 时传 `mixQ16`）与右腿 `secondary.rasterEffects`（与桌面 `studio_sdk.dart:1164-1204` 完全一致）；
   - Web 导出 `registerWasmEncodeS1Override` 单视频轨全部 9 类原生转场按 `compileDissolves` 生成含 `secondary` 与逐帧进度/混合的段，使 `sm_preview` 与 `sm_export` 输出同一转场画面。
2. **G2–G4**：同一编译结果带上文档级不透明度（静态/关键帧）、2D 变换（静态/关键帧）、`rasterEffects`（crop/colorBasic）。
3. **G5**：禁用片段不再进入导出段。
4. **G6**：启用的 `studio.fx/speedCurve` 在 Web 导出显式拒绝 `WEB_WASM_EXPORT_RETIME_NOT_MAPPED`（`sm_export` 段只能线性推进源时间，无法表达曲线）。
5. **G7**：唯一视频轨不可见（`muted`，或存在 solo 规则导致不可见）时显式拒绝 `UNSUPPORTED_EDIT_TECHNIQUE` / `WEB_WASM_EXPORT_HIDDEN_VIDEO_TRACK_UNSUPPORTED`，不再静默导出隐藏画面（预览输出背景，`sm_export` 无法生成纯背景段，故诚实拒绝而非伪装一致）。
6. 无转场、无不透明度/变换/光栅、无禁用片段、轨道可见的既有工程：导出段与现网逐字段一致（见 §3.4 兼容性）。

### 2.2 明确非目标（Out of Scope，100% 保持 Fail-Closed）

- 5 项 Web 导出专业守卫保持不动：`CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED`（`:243-249`）、`CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED`（`:251-265`）、`CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED`（`:267-281`）、`CLIP_RETIME_WEB_EXPORT_UNSUPPORTED`（`:283-295`）、`CAPTION_BURN_WEB_EXPORT_UNSUPPORTED`（`:297-299`）。wasm 未导出可供 Dart 喂入已合成 RGBA 帧的编码入口（`native/studio_media/wasm/build.sh:60` 仅导出 `sm_preview`/`sm_export`/`sm_decode_audio` 等），纯 Dart 无法闭合，且本机无 wasm 产物、无 emcc，不能重建。
- 多视频轨 `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED`（`:306`）、嵌套 `WEB_WASM_EXPORT_NEST_UNSUPPORTED`（`:324`）、非 1x/非线性 `timeMap` `WEB_WASM_EXPORT_RETIME_NOT_MAPPED`、间隙 `WEB_WASM_EXPORT_TIMELINE_GAP`、时长不足 `WEB_WASM_EXPORT_DURATION_SHORT` 保持。
- Web 预览多轨缺少 coverage 采样器（wasm 未导出 `sm_preview_layer_coverage`）导致的 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`，以及含专业效果的单轨转场预览拒绝，保持。
- `audioEqualPower`：schema 有定义但本地准入拒绝（`TRANSITION_PROFILE_UNSUPPORTED`），节目音频与混音页均不渲染；属于新增功能 + 准入/冲突扫描/UI 多处联动，且与组 A #4 正在改动的 `professional_workbench_controller.dart` 冲突，不在本切片。
- 嵌套序列专业效果 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`、上轨调节图层 `Push`/`Slide`/`Zoom` `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED` 保持。
- 不改字幕轨、桌面导出、节目音频、混音页；永久诚实锁（`AUTO_CLOSE_NOT_INVENTED`、`permanentHonestyLocks`、`SPEED_NEST_RUNTIME_CLOSED`、旧文档级禁用开关、`PITCH_PRESERVE_RUNTIME_CLOSED`、`d3-motion-curve-banner` 回归子串、`motion-fx-honesty-badge` `Semantics(liveRegion: true)`）零触碰。

### 2.3 依赖与平台

- 纯 Dart，Web 安全；`studio_document` 已被 `studio_web` 依赖。
- 本机无 `studio_media` wasm 产物，无法做真实 wasm 像素比对；验证以「送入 `sm_export` 的配方」与 `compileDissolves` 逐字段相等为准（Chrome 中用记录型假 host 捕获配方），并在文档中如实标注未做 wasm 像素级 0-LSB 比对。

---

## §3 精确技术设计

### 3.0 补齐 Web 预览转场与右腿光栅字段（`wasm_program_compositor.dart:168-192`）

按桌面 `packages/studio_sdk/lib/studio_sdk.dart:1164-1204` 同一契约更新 `wasmPreviewDocumentAt`：

1. `secondaryRecipe` 补充右腿光栅效果：
   `if (secondary.rasterEffects != null) 'rasterEffects': secondary.rasterEffects,`
2. 判定非叠化转场标志：
   `final hasNonDissolve = point.lumaWipe != null || point.push != null || point.slide != null || point.wipe != null || point.dipToColor != null || point.irisWipe != null || point.clockWipe != null || point.zoom != null;`
3. `recipe` 中将 `mixQ16` 条件改为 `if (secondaryRecipe != null && !hasNonDissolve) 'mixQ16': point.mixQ16,`，并并列写入全部 8 类非叠化转场字段：
   `'lumaWipe': ?point.lumaWipe?.toRecipe()`, `'push': ?point.push?.toRecipe()`, `'slide': ?point.slide?.toRecipe()`, `'wipe': ?point.wipe?.toRecipe()`, `'dipToColor': ?point.dipToColor?.toRecipe()`, `'irisWipe': ?point.irisWipe?.toRecipe()`, `'clockWipe': ?point.clockWipe?.toRecipe()`, `'zoom': ?point.zoom?.toRecipe()`。

### 3.1 替换段构建（`wasm_program_compositor.dart:338-392`）

保留 `:302-336` 的单轨、嵌套、`timeMap` 检查，顺序不变。其后：

1. **G7 可见性**：`final seq0 = json['sequences'][0] as Map;`，若 `!visibleVideoTrackIds(Map<String, dynamic>.from(seq0)).contains(tracks.first['id'])`，抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'WEB_WASM_EXPORT_HIDDEN_VIDEO_TRACK_UNSUPPORTED')`。
2. **构造图**：`final graph = TimelineVideoGraph(doc, allowSourceCanvasMismatch: true, ignoreCaptionsForSampling: true);`（与 `wasmPreviewDocumentAt:83-87` 同一组参数；字幕是否烧录已由 `:297` 守卫决定）。准入失败（如 `audioEqualPower` → `TRANSITION_PROFILE_UNSUPPORTED`）原样抛出，与预览一致。
3. **G6 曲线拒绝**：对 `clips` 中 `enabled != false` 的片段，若 `speedCurveMapForClip(json, clip) != null`，抛 `StudioException('WEB_WASM_EXPORT_RETIME_NOT_MAPPED')`。
4. **挂载媒体并建立 `byClip`**：沿用现有 URI 解析（含 `resolveAssetUri(assetId) ?? snapshot.mediaBinUriByAssetId[assetId]` 回退，`:344-346`）与字节快照逻辑（`:349-360`），对 `enabled != false` 且 `source` 为 asset 的片段 `WasmStudioMedia.mountBytes(virtIn, bytes)`，`byClip[clipId] = {'path': virtIn, 'streamIndex': 0}`。URI 缺失仍抛 `WEB_WASM_MEDIA_URI_MISSING`，字节缺失仍抛 `WEB_WASM_MEDIA_BYTES_MISSING`。禁用片段不要求媒体存在（预览也不采样它）。
5. **编译**：`final segments = graph.compileDissolves(byClip);`。若为空抛 `S1_EMPTY_TRACK`。

### 3.2 保留的后置检查（`:394-423`）

- 保留排序、`begin < lastEnd` → `SEGMENT_OVERLAP_OR_RANGE`、`begin > lastEnd` → `WEB_WASM_EXPORT_TIMELINE_GAP`、单段从 0 起且短于 `frameCount` 时延长到 `frameCount` 的补齐（若该段含 `opacityFramesQ16` 或 `transformFrames` 数组，同步以末帧值补齐至 `frameCount`，避免触发原生 `OPACITY_SCHEDULE_RANGE`/`TRANSFORM_SCHEDULE_RANGE`）、否则 `WEB_WASM_EXPORT_DURATION_SHORT`。
- 编译段按边界连续切分，转场窗口内部不会产生重叠；间隙（含禁用片段留下的空档、片头空隙）表现为空洞并被 `WEB_WASM_EXPORT_TIMELINE_GAP` 拒绝，与现网对空隙的诚实拒绝一致。

### 3.3 数学与边界

- 叠化：区间内第 `f` 帧 `mix = dissolveMixQ16(time_f - (cut - before), before + after)`，与预览 `sample` 的 `dissolveMixQ16(time - begin, length)` 同一函数。
- 其他 8 类：逐帧 `progress` 由各自 `*TransitionProgress` 计算，native `sm_export` 按同一进度函数合成。
- 手柄：左腿在切点之后、右腿在切点之前的源时间由 `sample` 给出（`clipSourceOffsetAt`），段 `sourceStart` 取区间首帧源时间，段内按 1x 线性推进；本切片已限定 linear 1x 且无 speedCurve，故与预览逐帧源时间一致。
- 转场首尾帧：进度 0 / 1 时输出等于对应单腿画面；与预览一致。
- 关键帧不透明度/变换：`opacityFramesQ16` / `transformFrames` 长度等于段帧数，native 校验长度匹配。

### 3.4 向后兼容不变量

对无转场、无 opacity/transform/crop/colorBasic 效果、无禁用片段、轨道可见的工程，`compileDissolves` 每个片段区间输出一段：`startFrame`/`frameCount` 与现网按 `timelineRange` 计算一致（均为 `frameIndex(..., tiesToEven)`），`sourceStart = sourceRange.start`，`streamIndex = 0`，恒等变换省略，`clipOpacityQ16 == 65536` 时 `node()` 仍写 `'opacityQ16': 65536`。现网在该情况下不写 `opacityQ16`，native 默认 65536，语义相同；测试按「除显式 65536 不透明度外逐字段相等」断言。

### 3.5 监视器比对

`:427-431` 仍用 `compositor.composePixels` 取第 0 帧与 `sm_export` 预编码样本比对；第 0 帧落在转场窗口内时，该比对将首次真正覆盖转场画面。

---

## §4 Fail-Closed 守卫矩阵

| 场景 | 位置 | 结果 | 本切片 |
| --- | --- | --- | --- |
| 非恒等专业调色 / 动效蒙版 / 调节图层 / 倒放定格 | `:243-295` | 对应 `*_WEB_EXPORT_UNSUPPORTED` | 保持 |
| 字幕烧录 | `:297-299` | `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` | 保持 |
| 多视频轨 | `:306` | `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED` | 保持 |
| 嵌套序列片段 | `:324` | `WEB_WASM_EXPORT_NEST_UNSUPPORTED` | 保持 |
| 非 linear 或非 1x `timeMap` | `:335` | `WEB_WASM_EXPORT_RETIME_NOT_MAPPED` | 保持 |
| 启用 `studio.fx/speedCurve` | 新增，紧随 `:336` | `WEB_WASM_EXPORT_RETIME_NOT_MAPPED` | **新增拒绝** |
| 唯一视频轨不可见 | 新增 | `UNSUPPORTED_EDIT_TECHNIQUE` / `WEB_WASM_EXPORT_HIDDEN_VIDEO_TRACK_UNSUPPORTED` | **新增拒绝** |
| `audioEqualPower` 等非准入转场 | `TimelineVideoGraph` 构造 | `TRANSITION_PROFILE_UNSUPPORTED` | 与预览一致 |
| 动画光栅 | `compileDissolves` → `clipRasterEffects` | `RASTER_ANIMATION_NOT_IMPLEMENTED` | 与预览一致 |
| 媒体 URI / 字节缺失 | 挂载阶段 | `WEB_WASM_MEDIA_URI_MISSING` / `WEB_WASM_MEDIA_BYTES_MISSING` | 保持 |
| 空隙 / 重叠 / 时长不足 | `:398-423` | `WEB_WASM_EXPORT_TIMELINE_GAP` / `SEGMENT_OVERLAP_OR_RANGE` / `WEB_WASM_EXPORT_DURATION_SHORT` | 保持 |

---

## §5 UI 诚实文案与既有测试断言同步清单

### 5.1 UI 文案

- 零 UI 改动。`professional_workbench_panels.dart:683`（`d3-motion-curve-banner`）与 `:741`、`motion_fx_inspector_panel.dart:113`、`professional_workbench_controller.dart:2792/2797` 只声明 Web 导出在含非恒等动效/蒙版/调节图层、倒放/定格或曲线时显式拒绝，本切片不改变这些事实；没有任何文案声称 Web 导出不支持转场。

### 5.2 既有测试（全仓检索 `wasm_program_compositor` 与 Web 导出错误码）

| 测试文件 | 相关断言 | 处理 |
| --- | --- | --- |
| `apps/studio_web/test/wasm_program_compositor_wiring_test.dart:22-35` | 源码含 `preEncoderMatchMonitorComposePixels`、`composePixels`、`S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED`、`WEB_WASM_EXPORT_TIMELINE_GAP`、`WEB_WASM_EXPORT_RETIME_NOT_MAPPED`，不含 `dart:io`、`VideoEncoder`、`package:studio_sdk/studio_sdk.dart` | 全部保留 |
| `apps/studio_web/test/native_transition_grade_motion_web_guard_20261231_test.dart:233-300` | 5 项专业/字幕守卫错误码；含调色/蒙版的单轨转场预览 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE` | 守卫顺序不变，保持通过 |
| `apps/studio_web/test/clip_retime_web_export_guard_20261231_test.dart` | `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED` | 保持 |
| `apps/studio_web/test/clip_adjustment_layer_web_export_guard_20261231_test.dart` | `CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED` | 保持 |
| `apps/studio_web/test/group_b_caption_pec_20261228_test.dart:6-10` | `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` 与 burn 条件源码串 | 保持 |
| `packages/studio_editor_ui/test/group_b_step1_color_grade_pec_20261228_test.dart:578-586` | 源码含 `CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED`、`ClipColorGradeSpec.fromProfessionalClipConfig` 等 | 保持 |
| `packages/studio_editor_ui/test/group_b_audio_pec_20261228_test.dart:313-330` | wasm compositor 不引入 `dart:io` | 保持 |
| `packages/studio_sdk/test/preview_export_consistency/s1_product_yuv420_convert_wiring_test.dart:40-56` | 不含 `rgbaToYuv420:` | 保持 |

未发现任何测试断言 Web 导出转场为硬切或断言段内容，因此无需修改既有测试。

---

## §6 验证矩阵（T1–T8）

新增 `apps/studio_web/test/group_b_pec_web_export_transition_segment_parity_20261231_test.dart`（`@TestOn('browser')`），安装记录型 `studioMediaWasmHost` 假 host：`abiVersion() => 1`、`create() => 1`、`mountBytes`/`unmountPath`/`close` 空实现、`previewSync(h, ns, recipeJson)` 记录 `sm_preview` 配方并返回 JSON 字符串（含有效 `width`/`height`/`rgba` 供 `:427` 监视器比对及预览断言）、`exportSync(h, ns, recipeJson)` 记录 `sm_export` 配方并返回 JSON 字符串、`readBytes` 返回非空 `Uint8Array`；非空媒体字节写入 `webExportByteSnapshotStore`。

| 编号 | 内容 |
| --- | --- |
| T1 | 单轨叠化：捕获的 `segments` 含转场窗口段，`secondary` 与 `mixFramesQ16` 与同一文档 `TimelineVideoGraph.compileDissolves` 结果逐字段相等；非转场段无 `secondary` |
| T2 | 全部 8 类效果转场（LumaWipe、Push、Slide、Wipe、DipToColor、IrisWipe、ClockWipe、Zoom）+ 右腿 `secondary.rasterEffects`：同时捕获并断言 `wasmPreviewDocumentAt` 送入 `sm_preview` 的单帧配方（含对应 `toRecipe()`、无 `mixQ16`、含 `secondary.rasterEffects`）与 `sm_export` 段配方（含对应键与逐帧 `progress`，且与 `compileDissolves` 逐字段相等）双端对齐 |
| T3 | 文档级静态与关键帧不透明度 → `opacityQ16` / `opacityFramesQ16`；静态与关键帧 `transform2d` → `transform2d` / `transformFrames`；crop/colorBasic → `rasterEffects` |
| T4 | 禁用片段不出现在段中；被禁用片段覆盖的区间按空隙拒绝 `WEB_WASM_EXPORT_TIMELINE_GAP`（若其后无内容则按既有时长规则）；禁用片段挂启用 `Push` 等转场时以 `GRAPH_SOURCE_REQUIRED` Fail-Closed |
| T5 | 兼容性：无转场、无效果工程的段与现网字段一致（允许新增显式 `opacityQ16: 65536`）；单段从 0 起短于序列时补齐到 `frameCount`（含关键帧 `opacityFramesQ16`/`transformFrames` 同步补齐至 `frameCount`） |
| T6 | Fail-Closed：启用 speedCurve（平均速率 1）→ `WEB_WASM_EXPORT_RETIME_NOT_MAPPED`；单轨 muted → `UNSUPPORTED_EDIT_TECHNIQUE`；5 项专业/字幕守卫、多轨、嵌套、非 1x `timeMap` 错误码不变 |
| T7 | 回归：`apps/studio_web` 既有 Web 守卫测试（Chrome）、`wasm_program_compositor_wiring_test.dart`、`studio_document` 中 `compileDissolves` 相关 preview_export_consistency 测试（g18–g25）、`studio_editor_ui` `u3_workbench_coverage_and_bypass_guard_20261224_test.dart` |
| T8 | `dart analyze` / `flutter analyze`（`apps/studio_web`、`packages/studio_document`）0 新增问题；确认 `wasm_program_compositor.dart` 无 `dart:io` |

说明：真实 wasm 像素级 Web 预览 == Web 导出 0-LSB 比对需要 `studio_media` wasm 产物，本机不具备；以配方与桌面同源编译器 `compileDissolves` 逐字段相等作为可执行的一致性证据，并在完成记录中如实写明。

---

## §7 改动文件与回滚

### 7.1 文件清单

1. `apps/studio_web/lib/wasm_program_compositor.dart`（补齐 `wasmPreviewDocumentAt:168-192` 的 7 类转场与 `secondary.rasterEffects`；替换 `registerWasmEncodeS1Override` 段构建 `:338-392`；新增 G6/G7 检查与单段关键帧数组补齐）
2. `apps/studio_web/test/group_b_pec_web_export_transition_segment_parity_20261231_test.dart`（新增）

共 2 个文件。零 `pubspec.yaml`、零 `studio_document`、零 UI、零 native/wasm。

### 7.2 回滚

无 schema、依赖或持久化格式变更；`git revert` 实现提交即可恢复现网逐片段拼段行为。
