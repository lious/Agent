# 时间线预览 ↔ 导出一致性差距清单

- 核对时间：2026-12-08 17:28 CST（Asia/Shanghai）
- 范围：整条时间线（不只字幕）
- 约束：只读核对；未改产品代码；未推送；未合入 main；未动用户 Mac；全量测试用例编写仍暂停
- 本文件路径：`/workspace/studio-preview-export-consistency/inventory.md`（**未**提交进共享仓库）

## 1. 基线与工作区

| 位置 | 提交 | 说明 |
| --- | --- | --- |
| 共享检出 `/workspace/agent-foundation-20261125` | `a48eea1ad4b33358fec9970479f29253fc97365e`（`a48eea1a`） | 分支 `feat/studio-foundation-20261125`；下文「共享已有」均指此提交 |
| `/workspace/studio-jiujiu-wiring` | `dc589c27` | 未合入：7.2 接线、导出右栏/任务条、queue freshness |
| `/workspace/studio-art-reachability-20261208` | 用户点名 `108828f3`（当前 HEAD `212b4f0d`，含 slice2 导出右栏） | 未合入：美术可达性 / 导出右栏壳层 |
| `/workspace/studio-caption-motion-impl` | `bcaefb49` | 未合入：`caption_motion.dart` 数据层 + `CaptionMotionSampler` |
| `/workspace/studio-i060-limiter-20261208` | `b1ab8e1e` | 未合入：limiter 本地资格化；`defaultExportUsesLimiter=false` |
| `/workspace/studio-collab-logic` | `ec30b9e9` | 未合入：协作订阅/推送；**与预览/导出像素路径无关** |

**未合入内容不得当成共享分支已有。** 下表「未合入补充」单独标明来源。

## 2. 预览面与导出面（先分清路径）

产品壳里实际存在多条「看起来像预览」和「看起来像导出」的路径，**不是同一条管线**：

### 预览面 A — 桌面工作台中心预览（产品壳主路径）

- 入口：`DesktopWorkbenchShell` → `_Preview` → `DefaultWorkbenchLivePreview`
- 证据：`packages/studio_editor_ui/lib/desktop_workbench_shell.dart`（约 720–741 行）
- 画什么：预制 LUT / 转场 / 字幕样式的 **CustomPaint 参考图 + Flutter Opacity/Scale + LiveCaptionOverlay 静态文字**；**不解码时间线真实帧**
- 同源组件：`WorkbenchProgramMonitor`（四区 `StudioWorkbenchShell`）同样用 `LiveFilterPreviewCanvas` / `LiveTransitionPreviewCanvas` + `LiveCaptionOverlay`（`studio_workbench_monitor.dart` 86–134）

### 预览面 B — FoundationApp 时间线帧预览（命令工作台 / 演示 App）

- 入口：`FoundationApp` → `_requestTimelineVideo` → `workspace.renderTimelineFromAudioClock()` → `RawImage`
- 证据：`packages/studio_editor_ui/lib/studio_editor_ui.dart`（约 261–321、2060）；`packages/studio_sdk/lib/studio_sdk.dart`（约 1107–1175）
- 画什么：`TimelineVideoGraph.sampleFrame` + 必要时 `previewAssetSource`（透明度 / 变换 / raster / dissolve·luma wipe）
- 限制：`TimelineVideoGraph` 构造时若 `captions` 非空直接抛 `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`（`packages/studio_document/lib/timeline_graph.dart` 约 38–40）；**单视频轨**（`tracks.single`）；注释写明不是完整多轨 RenderGraph

### 导出处 X — 工作台导出队列（产品壳主路径）

- 入口：专业控制器 `enqueue` / `runQueuedJob` → `FfmpegRenderExecutor.execute`
- 证据：`professional_workbench_controller.dart` 1242–1387；`studio_media_cache_io.dart` 307–575
- 写什么：真实媒体 **trim/concat**（`rate!=1` 在 `resolveRenderInputs` 被 **skip**；execute 路径再拒非 1.0）；可选 Phase 36 **finisher bake** `-filter_complex`；**默认不走** `TimelineFiltergraphCompiler` 的 xfade/LUT/volume/字幕烧录图（该编译器有 `executePlan`，但工作台默认 enqueue 不用它）
- 花字烧录：`planCaptionBurnin()` 明确「未运行 FFmpeg」（约 6603）
- 啾啾接线未合入补充：`studio-jiujiu-wiring@dc589c27` 的 `export_rail_taskbar.dart` 注释写 **No caption-burn entry**，只接 queue enqueue/run

### 导出处 Y — SDK `StudioWorkspace.exportVideo`（Foundation / 测试主路径）

- 入口：`studio_sdk.dart` `_exportVideo` → 多数路径 `encodeS1ProgramFrameSequence`（空 captureFrames、needsRemap、多轨、rate≠1、源≠画布、still、工程字幕门控）；仅 rate=1 单轨尺寸匹配且非空 captureFrames 无 remap 时仍 `_media!.renderAsync` + 单轨 `TimelineVideoGraph.encoderSegment` / `compileDissolves`
- 证据：约 2433–2920（门控 `simpleS1UncompressedEncode`）；captureFrames+needsRemap 专测 `capture_frames_remap_from_encode_s1_test`
- 写什么：S1/encodeS1 节目帧序列（多轨 source-over 叠轨）；单轨 native render 路径保留；音频经 `prepareAudioAsync` / 与 encodeS1 同 PCM mux
- 硬拒绝（冻结/未改断言）：产品字幕 burn 相关仍可能 `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED` / 既有 `S1_CAPTIONS_UNSUPPORTED` 测。**不是** `rate != 1` 一律 `RETIME_RENDER_NOT_IMPLEMENTED`（恒定 linear rate≠1 与 piecewise 已准入；未知 kind / 倒放 / 定格仍拒）。多轨：export/预览叠轨已通；`TimelineVideoGraph`/`admitS5ProgramScope` 仍拒多轨（adopt 等）

### 侧车字幕导出（非 MP4）

- `exportCaptions` → SRT/VTT/ASS 侧车；Foundation UI 文案写明 **「no MP4 text rendering」**（`studio_editor_ui.dart` 约 2584、2794）

---

## 3. 分项核对

判定约定：

- **一致**：用户在主预览面看到的效果，会出现在对应主导出结果里（允许代码路径不同但结果等价）。
- **结果不同**：预览有 / 导出无，或导出有 / 预览无，或两者语义明显不同。
- **代码路径不同但结果相同**：仅当有证据表明两端对同一文档状态产出等价结果。
- **无法判断**：代码读不到闭环，或依赖未打开的 native/真机行为。

主对照默认：**预览面 A ↔ 导出处 X**（桌面工作台）。Foundation 路径（B↔Y）在备注里单独写。

### 3.1 剪辑与裁切（trim / split / 时间线范围）

| 字段 | 内容 |
| --- | --- |
| 预览怎么画 | **A**：中心预览不播真实 clip 时间线，只显示预制/叠字参考；时间线编辑在 `ProTimelineEditor` / session clips，监视器**看不到**裁切后的画面内容。**B**：按 `timelineRange`/`sourceRange` 采帧，能反映剪辑落点。 |
| 导出怎么写 | **X**：`resolveRenderInputs` 用 `sourceInUs`/`durationUs` 做 FFmpeg `-ss/-t` 或 concat inpoint/outpoint。**Y**：segments 来自 graph 的 source/timeline 映射。 |
| 是否一致 | **结果不同（相对 A）**；**B↔Y 在无字幕、rate=1 时大体可一致**（同属 TimelineVideoGraph 语义）。 |
| 证据 | `desktop_workbench_shell.dart` `_Preview`；`professional_workbench_controller.dart` 1191–1239；`studio_media_cache_io.dart` 513–536；`timeline_graph.dart`；`studio_sdk.dart` `_exportVideo` |
| 不一致原因 | 产品壳监视器未接真实时间线帧；导出才做真实裁切拼接。 |

### 3.2 变速（constant rate / speed curve）

| 字段 | 内容 |
| --- | --- |
| 预览怎么画 | **A**：不表现真实变速画面。**B/Y**：`rate != 1` 时 export 直接 `RETIME_RENDER_NOT_IMPLEMENTED`；playback graph 同样要求 rate=1（`timeline_graph` / export 循环）。 |
| 导出怎么写 | **X**：`resolveRenderInputs` **跳过** `rate!=1` clip；execute 再拒非 1.0。Filtergraph **编译器**支持 `setpts`/`atempo`，但默认导出未挂。speedCurve 在 unsupported 列表。 |
| 是否一致 | **结果不同**（预览 A 无表现；导出 X 静默丢变速 clip / 或失败）。相对「用户在时间线上设了变速却期望导出带上」→ **不一致**。 |
| 证据 | `professional_workbench_controller.dart` 1198–1199；`studio_media_cache_io.dart` 437–442；`timeline_filtergraph.dart` 83–115、386–420；`studio_sdk.dart` 2528–2529 |
| 不一致原因 | 默认导出路径未编译变速；SDK 路径明确未实现。 |

### 3.3 变换（transform2d：位移/缩放/旋转）

| 字段 | 内容 |
| --- | --- |
| 预览怎么画 | **A**：对 **参考 LUT/转场画布** 做 Flutter `Transform.translate/rotate/scale`（`studio_workbench_monitor.dart` 113–122；`evaluateLiveFrame`）。不是对真实素材。**B**：`previewAssetSource(..., transform2d:)` 进 native 配方。 |
| 导出怎么写 | **X**：concat/trim **不含** clip transform；finisher bake 是另套 motion/color/delivery 预设，不是时间线 transform 关键帧。**Y**：`encoderSegment` / render recipe 含 transform 日程。 |
| 是否一致 | **A↔X：结果不同**。**B↔Y：代码路径不同但可同结果**（均走 graph 的 transform；需 native adapter）。 |
| 证据 | `studio_workbench_monitor.dart`；`studio_workbench_models.dart` `evaluateLiveFrame`；`studio_sdk.dart` 1134–1147、2634；`timeline_graph.dart` `encoderSegment` |
| 不一致原因 | 产品壳预览变换打在演示画布上；工作台 FFmpeg 导出未读时间线 transform。 |

### 3.4 透明度与关键帧（opacity）

| 字段 | 内容 |
| --- | --- |
| 预览怎么画 | **A**：Flutter `Opacity` 包着参考画布。**B**：`opacityQ16` 进 `previewAssetSource`。 |
| 导出怎么写 | **X**：不写 opacity 日程。**Y**：`opacityFramesQ16` / `opacityQ16` 进 render。 |
| 是否一致 | **A↔X：结果不同**。**B↔Y：可同结果**（同 graph）。 |
| 证据 | 同上 + `timeline_graph.dart` opacity 日程字段 |
| 不一致原因 | 同 3.3：壳层预览 ≠ 工作台 FFmpeg 语义。 |

### 3.5 转场（dissolve / luma wipe / 其他）

| 字段 | 内容 |
| --- | --- |
| 预览怎么画 | **A**：`LiveTransitionPreviewCanvas` 画 **合成示意图**（progress/softness/invert），不是两段真实素材 xfade。**B**：dissolve/luma 经 graph secondary + mix / lumaWipe 合成预览帧。 |
| 导出怎么写 | **X**：多段默认 **concat demuxer**，无 xfade；`compileFiltergraphPreview` 只更新状态字串，不执行。Filtergraph 编译器虽支持 dissolve→`xfade`，默认 enqueue 不用。**Y**：`compileDissolves` / luma wipe 进 `renderAsync`。 |
| 是否一致 | **A↔X：结果不同**（预览有示意，导出硬切拼接）。**B↔Y：可同结果**（已有测试如 `dissolve`/`luma_wipe_render_test`）。 |
| 证据 | `live_transition_preview.dart`；`professional_workbench_controller.dart` 2747–2795；`studio_media_cache_io.dart` 524；`studio_sdk.dart` 2681–2683 |
| 不一致原因 | 工作台默认导出未接 filtergraph 转场；壳层转场预览是示意层。 |

### 3.6 滤镜 / 调色 / 特效

| 字段 | 内容 |
| --- | --- |
| 预览怎么画 | **A**：`LiveFilterPreviewCanvas` 对 **官方参考色板** 做 LUT 三线性取样（`live_filter_preview.dart` 注释写明），不是时间线画面。**B**：`rasterEffects` / `colorBasic` 可进 `previewAssetSource`（`static-raster-linear709-v1`）。 |
| 导出怎么写 | **X**：可选 **finisher bake**（motion/color/delivery 预设拼进 filter_complex），与时间线 clip 上的 LUT/colorBasic **不是同一数据源**；默认 bake 图可为空。Filtergraph 的 `lut3d`/`eq` 仅在 compiler/executePlan 路径。**Y**：raster/color 经 graph→native render。 |
| 是否一致 | **A↔X：结果不同**（参考图 LUT ≠ 导出 bake/未 bake）。**B↔Y：对已准入 raster 可同结果**；LUT 预制资源是否与 export bake 对齐 → **无法从壳层保证一致**。 |
| 证据 | `live_filter_preview.dart`；`professional_workbench_controller.dart` finisherBake*（约 524–540、9449+）；`timeline_filtergraph.dart` 394–402；`studio_sdk.dart` preview/export raster 字段 |
| 不一致原因 | 预览是预制示意；工作台导出要么无滤镜，要么用另一套 finisher 预设。 |

### 3.7 叠加层（多轨视频 / PIP / 上层图形）

| 字段 | 内容 |
| --- | --- |
| 预览怎么画 | **A**：Stack 仅有滤镜/转场示意 + 字幕 overlay + safe guide，**无多轨合成**。**B**：`TimelineVideoGraph` 注释与实现均为 **admitted single-video-track**（`tracks.single`）。 |
| 导出怎么写 | **X**：inputs 按 clip 排序 concat，**无 z-order 叠加合成**。**Y**：同 single-track graph。 |
| 是否一致 | **预览与导出对「多轨叠加」均未实现 → 相对「无叠加」双方都没有，但不能称为「已具备一致叠加能力」**。若用户时间线上有多视频轨期望叠加 → **结果不同/缺口**。 |
| 证据 | `timeline_graph.dart` 文件头与 tracks.single；`resolveRenderInputs`；monitor Stack |
| 不一致原因 | 产品尚未实现多轨视频合成；预览也不假装叠好了真实轨。 |

### 3.8 音频音量与淡入淡出

| 字段 | 内容 |
| --- | --- |
| 预览怎么画 | **A**：监视器基本 **无真实时间线音频监听闭环**（gain 只在 `evaluateLiveFrame.gainDb` / 关键帧 UI 数值）。Foundation 有 AudioBus 播放时钟，但 UI 文案强调 offline mix / 非 device clock。 |
| 导出怎么写 | **Y**：`prepareAudioAsync` 用 **bus 图**（master `gainDb`/mute 生效，测试 `audio_export_test` 验证 -6dB）；**clip 级** `compileOfficialMixInputs`（含 `officialClipGain`）**仅出现在 document 测试**，`exportVideo` 的 `PcmInput` **未带 clip gainDb**。淡入淡出：bookend afade / filtergraph `afade` 存在于 DSP/compiler，**默认 exportVideo / FfmpegRenderExecutor.execute 未自动挂上**；专业台 `plan` 类音频多为规划态。**X**：默认 concat/拷音频轨语义，不跑官方 bus mix；limiter 未合入且 `defaultExportUsesLimiter=false`（`studio-i060-limiter-20261208`）。 |
| 是否一致 | **母线 gain：B 听感预览 vs Y 导出** → 有测试支撑可 **接近一致**，但壳层 A 听不到。**Clip gain / 淡化：结果不同或未接线**。**Limiter：预览/导出默认都不上**（未合入策略也声明默认关闭）。 |
| 证据 | `audio_pipeline.dart` 88–94；`audio_mix_recipe.dart`；`rg compileOfficialMixInputs` 仅 test；`bookend_afade_*`；limiter `defaultExportUsesLimiter => false` |
| 不一致原因 | 壳层无真实混音预览；clip gain 配方未接入 exportVideo；淡化/limiter 未进默认导出。 |

### 3.9 静态字幕

| 字段 | 内容 |
| --- | --- |
| 预览怎么画 | **A**：`LiveCaptionOverlay` 用 `CaptionStylePreset` + **固定/预览字符串** 画 Flutter Text（`live_caption_overlay.dart`；monitor 128–134）。**不是**按时间码切换 cue 的完整字幕轨播放器。**B**：有 captions 时 graph **拒绝**构建 → 时间线帧预览也起不来。 |
| 导出怎么写 | **X**：MP4 **不烧字幕**；花字 burnin 仅 plan。**Y**：captions 非空 **拒绝导出**。侧车：`exportCaptions` SRT/VTT/ASS。Filtergraph 虽有 `subtitles=` 烧录能力，默认工作台导出未传 `subtitlePath`。 |
| 是否一致 | **结果不同**：监视器可看见静态叠字，工作台导出 MP4 **没有**对应烧录；SDK 有字幕时甚至无法导出。 |
| 证据 | `live_caption_overlay.dart`；`studio_sdk.dart` 2470–2471；`planCaptionBurnin`「未运行 FFmpeg」；`timeline_filtergraph.dart` 489–495；jiujiu `export_rail_taskbar.dart`「No caption-burn entry」 |
| 不一致原因 | 预览是 UI 叠字；导出政策拒绝烧录 / 未接线。 |

### 3.10 字幕动效

| 字段 | 内容 |
| --- | --- |
| 预览怎么画 | **A**：`LiveCaptionOverlay` **无** `CaptionMotionSampler` 调用（共享分支甚至 **没有** `caption_motion.dart`）。**未合入** `studio-caption-motion-impl@bcaefb49`：数据层 + `CaptionMotionSampler.sample`，文件头写明 **Does not implement burn-in, UI wiring, or product-shell persistence**。 |
| 导出怎么写 | 共享与未合入均 **无** 动效→MP4/ASS 动画烧录闭环。 |
| 是否一致 | **结果不同**（预览无动效采样；导出无动效）。两端都「没有动效」≠ 产品已做到预览导出一致。 |
| 证据 | 共享无该文件；`caption_motion.dart` 头注释；monitor 只用 `LiveCaptionOverlay` |
| 不一致原因 | 动效仅在独立工作区数据层；未接监视器、未接导出。 |

### 3.11 字幕烧录开关（burnIn vs sidecar）

| 字段 | 内容 |
| --- | --- |
| 预览怎么画 | 无与 s7 `captions:burnIn\|sidecarSrt` 绑定的监视器开关驱动真实烧录预览。 |
| 导出怎么写 | 规格/addenda 仍提 burnIn\|sidecar；实现上：**侧车可用**；**MP4 burnIn 未打开**（prefab `burnInOpened => false`；system font probe `burnInOpened = false`；工作台 plan-only；SDK 直接拒绝有字幕的视频导出）。 |
| 是否一致 | **结果不同 / 开关未落地**：预览叠字不能代表「打开烧录后的导出」。 |
| 证据 | `docs/addenda/marker-sidecar-v1.md` 提及 s7 枚举；`caption_style_presets.dart` `burnInOpened`；`studio_editor_ui.dart`「MP4 text burn-in remain refused」 |
| 不一致原因 | 烧录产品开关与执行路径未接通。 |

---

## 4. 字幕导出三项声称 — 独立核实

字幕导出声称：

1. **监视器字幕是静态叠加** → **属实**。证据：`LiveCaptionOverlay` 为 Stateless 样式+文本；monitor 传入 `captionPreviewText`；无时间码驱动的 cue 切换、无 Sampler。
2. **动效采样器没接到监视器** → **属实**。共享分支无 `CaptionMotionSampler`；独立实现明确未做 UI wiring；monitor/DefaultWorkbenchLivePreview 无 sampler 引用。
3. **工作台导出不把字幕烧进 MP4** → **属实**。`planCaptionBurnin`「未运行 FFmpeg」；默认 `FfmpegRenderExecutor.execute` 无 subtitlePath；jiujiu 导出栏无 burn entry；SDK 有字幕则拒绝 `exportVideo`。侧车导出 ≠ 烧进 MP4。

---

## 5. 汇总表

### 一致项（在限定路径下）

- **Foundation 预览 B ↔ SDK 导出 Y**：在 **无字幕、rate=1、单视频轨、已准入的 opacity/transform/raster/dissolve·luma wipe、母线音频 gain/mute** 条件下，可视为 **代码路径不同但结果可对齐**（同 `TimelineVideoGraph` / native render）。这是命令工作台/测试路径，**不是**桌面壳中心监视器。
- **无特效的 trim/concat**：工作台导出 X 能写出真实裁切拼接；预览 A **看不到**，故不算「预览导出一致」，只算导出自身能裁。

### 不一致项（结果不同）

- 桌面壳监视器（A）整体：**示意画布 ≠ 导出像素**
- 变速（默认导出丢弃/拒绝）
- 变换 / 透明度关键帧（A 示意 vs X 不写；且 A 不打在真素材上）
- 转场（A 示意 vs X 硬切）
- 滤镜/调色（A 参考 LUT vs X 空 bake 或另一套 finisher）
- 多轨叠加（双方未实现，相对用户期望为缺口）
- Clip gain / 淡化 / limiter 默认导出
- 静态字幕（监视器有叠字，MP4 无烧录；有字幕时 SDK 导出失败）
- 字幕动效（预览无、导出无，且未接线）
- 烧录开关未落地

### 无法判断项

- Native `renderAsync` 与 FFmpeg filtergraph 对 **同一** dissolve/LUT 是否像素级一致（未做像素 diff）
- 桌面壳是否在某些入口仍嵌入 FoundationApp 时间线 RawImage（主 `_Preview` 路径未见；其他抽屉/调试入口 **未逐一穷尽**）
- 未合入美术 HEAD `212b4f0d` 相对 `108828f3` 是否另接真实监视器帧（本核对以点名提交与当前导出栏为准：仍为壳层/右栏，未见 TimelineVideoGraph 接入中心预览）
- Web 端节目监视器与桌面是否完全同构（本次以共享 Linux/Dart 包为主）

---

## 6. 建议分工（仅建议，不派活）

| 责任域 | 建议承担 | 理由 |
| --- | --- | --- |
| 字幕静态预览 ↔ 烧录/侧车策略、动效采样进监视器与导出、burnIn 开关 | **字幕导出** | 已有 overlay / ASS 侧车 / burnin planner / motion 数据层线索 |
| 中心监视器视觉语言、示意层 vs 真帧的产品呈现、导出右栏壳 | **美术**（art reachability） | 壳层与右栏在其工作区演进 |
| 母线/clip gain、淡化、limiter 进预览听感与默认导出 | **音频** | DSP/limiter/bookend 在音频包；I-060 未合入 |
| 把 TimelineVideoGraph（或 filtergraph executePlan）接到工作台预览与默认导出，使剪辑/变换/透明度/转场/滤镜同一文档语义 | **啾啾接线** | 导出队列/右栏/session 接线是其切片；当前 enqueue≠graph |
| 多轨叠加合成、完整 speed curve | 需规格补全后由 **啾啾接线 + 核心 NLE/SDK** 共背 | graph 仍 single-track；speedCurve unsupported |
| 协作 | **不涉及**本清单像素一致性 | `studio-collab-logic` 无关 |

---

## 7. 对用户原话的直接结论

用户问：「目前不是播放器预览与导出效果完全一致的吗？」

**不是。** 在共享分支 `a48eea1a` 上：

- 桌面工作台中心「预览」主要是 **LUT/转场/字幕样式示意**，不是导出用的时间线合成器；
- 工作台导出主要是 **FFmpeg 裁切拼接 ± 可选 finisher bake**，未接字幕烧录，也未导出监视器上那套示意变换；
- Foundation/SDK 路径在无字幕等约束下，对部分已准入视频效果 **可以** 预览/导出对齐，但 **不是** 用户正在用的桌面壳主路径，且 **字幕一旦存在，预览图与导出都被政策拒绝**。

因此「时间线的预览和导出保持一致」作为基础能力，**现在还不是**；需要按上表缺口做成同一语义管线后再宣称一致。
