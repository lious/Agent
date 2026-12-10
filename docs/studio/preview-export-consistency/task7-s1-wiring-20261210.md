# Task 7 / S1 接线记录（v6 编码）

- 日期：2026-12-10 Asia/Shanghai
- 工作区：`/workspace/studio-preview-export-consistency-v6-code`
- 分支：`jiujiu/preview-export-consistency-v6-code-20261210`
- **不得宣称产品预览与导出已经一致。**

## 做了什么

1. `S1ProgramCompositor` 去掉纯色冒充；无 `nativeFrameSource` 抛 `S1_NATIVE_COMPOSE_UNAVAILABLE`。`composePixels` / `composeAsync` 支持异步 native 源。
2. 产品壳中心挂 `ProgramCompositorMonitor`（key `program-compositor-frame`）；有源时用 `scaleProgramFrameProportionally` 显示。
3. 产品 `ProfessionalWorkbenchController.enqueue` 调用 `bindExportCloneForExportStart`（create + fix + `bindExportTimelineClone`），渲染队列可显示已有标明。
4. **`S1NativeCpuFrameSource`**：读 `ProgramCompositorInput.snapshot.fixedProjectJson`；有冻结工程 JSON 时采样该文档，否则采样 live。`previewTimelineDocumentAt` 对非 live 文档不因后续 live 修改抛 `PREVIEW_PROJECT_CHANGED`。
5. **默认导出**：有 native 源时走 `encodeS1ProgramFrameSequence`；快照带导出开始时冻结的 `fixedProjectJson`；帧率用 `sequenceFrameRate`（序列帧率），不再写死 30。
6. **产品 Linux 桌面**（`apps/studio_demo`）：能加载 `libstudio_media.so` 时默认注入 `S1NativeCpuFrameSource` + `liveProgramDocument`。Web（`apps/studio_web`）不注入，不以色块冒充。
7. **`encodeS1ProgramFrameSequence`**：`dart:io` 经条件导出隔离；`studio_document` 公共 barrel 不再直接拉 `dart:io`。

## 诚实缺口

- **本机无法重建 native**（无可用的 gcc/cc1plus）。现成 `libstudio_media.so` 的 `preview_pixels` **仍把 RGBA 长边封顶在 128**。画布长边 >128 时，产品预览与导出仍不能算一致。
- S1 仍不含字幕、节目声音、多轨、变速。
- 不要把测试 double 写成产品一致。

## 测试（实跑）

见本轮提交说明。

## 导出合成改读任务固定的导出克隆（2026-12-10 15:08 之后，Asia/Shanghai）

- `bindExportCloneForExportStart` 在 `fixExportCloneForTask` 之前，把工作台 `nleDocument` 的 JSON 放进导出克隆载荷的 `projectDocument`。
- 任务固定之后，`_exportFixedProjectJson` 和 `_exportComposeSnapshot` 都从这份克隆的 `taskFixedContent` 读取 `projectDocument`，不再在固定之后另从工作台复制一份并列的工程文档。
- 新增测试 `export compose reads ProjectDocument stored in the task-fixed clone`：任务固定后改克隆的工作副本、再改工作台，导出合成快照仍是任务固定那一版。
- 实跑：`packages/studio_editor_ui/test/preview_export_consistency/` 与 `packages/studio_document/test/export_timeline_clone_test.dart` 共 19 项通过。`studio_sdk` 的两个 native 帧来源测试因本机缺少 `libsqlite3.so` 未能加载，不是这次改动的断言失败。
- 仍未一致：native `preview_pixels` 与 Dart `previewWidth` 长边仍封顶 128，本机没有 C++ 编译器，不能重建 native。克隆工作副本上的片段删除（`removeSpecifiedPaidClipsLeavingGaps`）现已同步改写嵌入的 `projectDocument`；产品里也还没有单独编辑导出克隆的入口。S1 仍不含字幕、节目声音、多轨、变速。
- **不得宣称产品预览与导出已经一致。** 未推送，未合入 main。

## 克隆工作副本片段删除同步 projectDocument（2026-12-10 15:31 之后，Asia/Shanghai）

- `removeSpecifiedPaidClipsLeavingGaps` 在改工作副本的 `clips` / `mediaVersionsByClipId` / 字幕 `timelineRange` 时，若载荷带有嵌入的 `projectDocument`，一并从各轨 `items` 去掉相同 id，其余片段 `timelineRange` 不前移；`projectDocument` 内字幕保持删除前的内容。
- 只改工作副本。`fixExportCloneForTask` 之后再删，不改已经固定的那一版（含其中的 `projectDocument`）。
- 不发明付费判定；`exportCloneTimelineFromSession` 仍把 `paid` 写成 `false`。
- 产品里仍无单独编辑导出克隆入口；不新造控件名；渲染队列标明不写成已有单独编辑入口。
- 新增测试 3 项（`export_timeline_clone_test.dart`）：删除同步 projectDocument；删除后再 fix 冻结到已删版；fix 后再删不改固定版。
- 实跑：`packages/studio_document` 的 `export_timeline_clone_test.dart` **+12**；`packages/studio_editor_ui/test/preview_export_consistency/` **+10**。
- **仍未一致：** native / Dart 预览 RGBA 长边仍封顶 128（本机无 c++/g++，不能重建 native）；S2–S6 未做；产品预览与导出仍不一致。未推送，未合入 main。
- **不得宣称产品预览与导出已经一致。**

## 中心节目预览去掉预制示意（2026-12-10 15:35 之后，Asia/Shanghai）

- 文档：`packages/studio_editor_ui/lib/desktop_workbench_shell.dart`；节：`_Preview`（产品中心预览）。
- 改前：`ProgramCompositorMonitor` 下面叠着 `DefaultWorkbenchLivePreview(session: session)`。这块示意按 `session.appliedPrefabs` 画 LUT、转场示意和字幕样式标签，不解码时间线真实媒体，也不按播放头切换工程字幕；`applyPrefab` 只写会话 `_appliedPrefabs`，不写非线编工程文档。
- 改后：中心 `_Preview` 不再挂这块示意。中心节目画面只剩 `ProgramCompositorMonitor`：有 native 源时显示合成器节目帧经合成后的等比缩小；没有 native 源时显示「节目合成器未接 native CPU 合成（真实媒体）。不以色块冒充节目帧。」；合成拒绝时显示「节目合成拒绝：<码>（诚实失败，不是节目帧）」。不用示意画面填上。
- 侧栏 `DefaultWorkbenchLivePreview(session: session, controls: true)`（关键帧/强度控件）保留。
- 对应：用户 t506u「理论上时间线上所有参与渲染的，都应该基于非线编吧」。
- 先失败测试：`packages/studio_editor_ui/test/preview_export_consistency/task7_center_preview_no_prefab_schematic_test.dart`，改代码前失败（中心列里找到 1 个 `controls: false` 的 `DefaultWorkbenchLivePreview`），改后通过。
- 仍在中心 `_Preview` 里、排在合成器监视器之后的 `MountedCastPanel(session: session)`：有已应用的角色/场景/道具预制时，会画「原创 2D 占位」图片，不是非线编工程经合成器的节目帧。本步只点名 `DefaultWorkbenchLivePreview`，没有删它，列为待确认缺口。
- **仍未一致：** 128 长边封顶；S2–S6；单独编辑导出克隆入口。未推送，未合入 main。**不得宣称产品预览与导出已经一致。**

## 中心去掉 MountedCastPanel 与「预览叠层」示意图（2026-12-10 15:38 之后，Asia/Shanghai）

- 文档：`packages/studio_editor_ui/lib/desktop_workbench_shell.dart`；节：`_Preview`。改前：`ProgramCompositorMonitor` 下面挂 `MountedCastPanel(session: session)`，应用角色/场景/道具预制时画「原创 2D 占位」图片。改后：中心不再挂该面板。侧栏 `MountedCastPanel(session: session, controls: true)`（姿态/表情控件）保留。
- 文档：`packages/studio_editor_ui/lib/phase6_workbench_panels.dart`；节：`Phase6MonitorOverlayBar`。改前：上面一行画幅/安全区选择控件，下面另有约 180×120、文字「预览叠层」的 `p6-safezone-painter` 示意图。改后：只保留画幅和安全区选择控件；示意图与 `_SafeZonePainter` 已删。
- 对应：用户 t506u「理论上时间线上所有参与渲染的，都应该基于非线编吧」。不交回用户确认。
- 先失败测试：`task7_center_preview_no_cast_or_safezone_schematic_test.dart`（+2）；改代码前两项都失败，改后通过。同步改 `phase6_workbench_assembly_test.dart` 的 6.03，不再要求 `p6-safezone-painter`。
- 实跑：`test/preview_export_consistency/` **+13**；`phase6_workbench_assembly_test.dart` **+7**。
- **仍未一致：** 128 长边封顶；S2–S6；单独编辑导出克隆入口；图片素材进时间线后产品路径仍未按图片/图片文档写入非线编并由合成器画静帧。未推送，未合入 main。**不得宣称产品预览与导出已经一致。**

## Task 9 / S3 Step 1：共用 prepareAudio 施加 officialClipGain（2026-12-10 15:42 之后，Asia/Shanghai）

- 文档：`packages/studio_document/lib/audio_mix_recipe.dart`；节：新增 `officialClipGainForAudioSegment` / `pcmInputFromAudioSegment` / `timelineStartForAudioBlock`。
- 文档：`packages/studio_media/lib/audio_pipeline.dart`；节：`_prepareAudio` 分块 `mix48k`。改前：`PcmInput` 只传 busId / samples / channels=2，不传增益。改后：经 `pcmInputFromAudioSegment` 读片段上的 `gainDb` 与 hold/linear `automation`，并用 `timelineStartForAudioBlock(segment, at)` 作为分块时间原点，使包络按片段本地时间求值。
- 文档：`packages/studio_sdk/lib/studio_sdk.dart`；节：`playTimeline` 与 `_exportVideo` 构造 audio/prepareAudio 片段处。改前：片段无增益字段。改后：`...officialClipGainForAudioSegment(d, clip)` 写入同一套字段。播放与导出共用这一条 `prepareAudioAsync`，不另做一套增益。
- 对应：计划 Task 9 Step 1；用户 t503u 继续。
- 先失败测试：`packages/studio_document/test/preview_export_consistency/s3_official_clip_gain_prepare_audio_test.dart`（+5），改前因符号不存在失败，改后通过。
- **S3 仍未完成：** Step 2 重叠混叠 / 120 秒 / 128 上限；Step 3 内嵌声音同一求值；Step 4 limiter。拒绝不算完成。
- **图片素材缺口（只记文档，不编码、不发明参数名、不送审）：** 用户 t506u / t508u 要求加到时间线上的图片素材也基于非线编并由同一个节目合成器画。工程模型里片段来源可以是图片类素材或 `imageDocuments` 引用，轨道种类仍是 video/audio/caption。现状：产品工作台把非音频片段写入非线编时一律按视频流记，没有把图片写成图片素材或图片文档来源；节目合成器也还不会画静帧图片。设计尚未写清产品路径应选哪一种已有字段写法，本步不编码、不自选参数名或控件名。
- **仍未一致：** 128 画面长边封顶；S2；S3 其余步骤；S4–S6。未推送，未合入 main。**不得宣称产品预览与导出已经一致。**

## Task 9 / S3 Step 2：重叠混音与时长/片段上限（2026-12-10 15:45 之后，Asia/Shanghai）

- 文档：`packages/studio_document/lib/audio_mix_recipe.dart`；节：`admitPrepareAudioRecipe`、`mixOverlappingAudioSegmentsToSink` / `mixOverlappingAudioSegments`。
- 文档：`packages/studio_media/lib/audio_pipeline.dart`；节：`_prepareAudio`。
- 改前：按片段顺序写 `mix.f32`，`start < cursor` 抛 `AUDIO_SEGMENT_RANGE`（重叠不能混）；`count > 120 * 48000` 抛 `AUDIO_EXPORT_DURATION_LIMIT`；`segments.length > 128` 抛 `AUDIO_SEGMENT_LIMIT`。
- 改后：先解码各段 PCM，再经 `mixOverlappingAudioSegmentsToSink` 按 1024 帧块调用**同一条** `mix48k`，重叠在总线上相加后流式写入；播放与导出仍只走 `prepareAudioAsync`。产品 120 秒帽去掉（流式写出；极端约 8 小时 `prepareAudioMaxSampleCount` 仍诚实失败）。产品 128 片段帽放宽到 8192，并保留解码立体声 f32 合计 512MB 顶（超限 `AUDIO_SEGMENT_LIMIT`）。越界 `destStart/sampleCount` 仍 `AUDIO_SEGMENT_RANGE`。
- 对应：计划 Task 9 Step 2；用户 t503u 继续；用户 t513u 基座对齐剪映/Adobe 且可扩展。
- 先失败测试：`s3_overlapping_prepare_audio_test.dart`（+10）。
- **三项结论：** 重叠混音做到；120 秒产品帽去掉（保留 8h 资源顶，失败不算把时长问题写完）；128 帽放宽到 8192 + 解码内存顶（失败不算把片段规模写完）。
- **S3 仍未完成：** Step 3 内嵌声音；Step 4 limiter。产品壳 S1 节目帧导出仍不带节目声音。
- 图片素材缺口仍只在文档，不编码、不发明参数名、不送审。
- **仍未一致。** 未推送，未合入 main。**不得宣称产品预览与导出已经一致。**

## Task 9 / S3 Step 3：内嵌声音同一求值（2026-12-10 15:48 之后，Asia/Shanghai）

- 文档：`packages/studio_document/lib/program_audio_contributions.dart`（新建）。节：`collectProgramAudioContributions`、`admitExportEmbeddedAudioMatchesProgramAudio`。
- 文档：`packages/studio_sdk/lib/studio_sdk.dart`；节：`playTimeline`、`exportVideo` / `_exportVideo`。改前：播放只收集 `kind == audio`；导出 `includeEmbeddedAudio` 可单独把视频内嵌声加入 `audioSegments`。改后：两边都按同一 `includeEmbeddedAudioInProgramAudio` 走 `collectProgramAudioContributions`；导出若勾选内嵌却未带上节目声音标志，抛 `EMBEDDED_AUDIO_EXPORT_PREVIEW_MISMATCH`；持久音频与内嵌标志并存仍 `AUDIO_SOURCE_MODE_AMBIGUOUS`。
- 文档：`packages/studio_editor_ui/lib/studio_editor_ui.dart`；节：`export-embedded-audio` 勾选与 `play-timeline`。改前：勾选只影响导出。改后：同一 `_includeEmbeddedAudio` 传给 `playTimeline` 与 `exportVideo`；文案改为 program audio for play and this export。控件 key 未改。
- **产品壳缺口（诚实）：** `ProgramCompositorMonitor` 与 `encodeS1ProgramFrameSequence` 仍不播放、不编码节目声音。S1 节目帧导出不要写成已经带上节目声音。本步对齐的是 Foundation `playTimeline` / `exportVideo` 共用求值，不是产品壳监视器已有声音出口。
- 对应：设计 2.10、4.8 内嵌声音规则；用户 t503u；用户 t513u；群要求合入 feat/studio-foundation 前须他人审查——本步不推送、不合共享分支、不合 main。
- 先失败测试：`s3_embedded_program_audio_test.dart`（+4）。
- **Step 3：** 共用收集与标志匹配已做到；产品壳节目声音出口仍缺，不算产品预览/导出声音已一致。
- 图片素材缺口仍只在文档。S3 Step 4 limiter 未做。**仍未一致。**

## S3 Step 3 回填漏洞 + Step 4 limiter（2026-12-10 约 16:00，Asia/Shanghai）

### 回填漏洞（Step 3 补丁）

- 文档：`packages/studio_document/lib/program_audio_contributions.dart`；节：`resolveExportProgramEmbeddedAudioFlag`。改前：无；`exportVideo` 用 `includeEmbeddedAudioInProgramAudio ?? includeEmbeddedAudio` 回填。改后：省略节目声音标志时按 **false**；此时若 `includeEmbeddedAudio == true`，拒 `EMBEDDED_AUDIO_EXPORT_PREVIEW_MISMATCH`。
- 文档：`packages/studio_sdk/lib/studio_sdk.dart`；节：`exportVideo`。改前：回填。改后：走 `resolveExportProgramEmbeddedAudioFlag`。
- 文档：`packages/studio_sdk/tool/audio_qualification.dart`。改前：只传 `includeEmbeddedAudio: true`。改后：同时传 `includeEmbeddedAudioInProgramAudio: true`（该工具刻意要节目声音含内嵌）。
- Foundation UI 仍把同一 `_includeEmbeddedAudio` 同时传给播放与导出，未改。
- 产品壳写死的 `includeEmbeddedAudioInProgramAudio: false` 未改成导出单方面有声。
- **内嵌与音频轨互斥：** 仍 `AUDIO_SOURCE_MODE_AMBIGUOUS`；未擅自改成叠混。现状已记录。

### Step 4 limiter

- 文档：`packages/studio_audio_dsp/lib/src/program_limiter_after_bus_mix.dart`（新建）；节：`applyProgramLimiterAfterBusMix`。改前：无共用混音后限幅入口。改后：对 interleaved 立体声 @48k，在总线混音之后按 `limiterEnabled` 调用本工作区已有 `TruePeakLimiterNode`；默认关；`defaultExportUsesLimiter` / `v024Claimed` / `i060Claimed` 恒 false。
- 文档：`packages/studio_media/lib/audio_pipeline.dart`；节：`_prepareAudio`。改前：混音写出后只报 `CLIPPING_RISK`。改后：recipe 的 `limiterChoice.enabled == true` 时对同一 `mix.f32` 做混音后限幅；播放与导出共用；不为对齐打开默认。
- 文档：`packages/studio_sdk/lib/studio_sdk.dart`；节：`playTimeline` / `exportVideo` / `_exportVideo`。改前：prepareAudio recipe 无限幅选择。改后：传入已有 `ProgramLimiterChoice`（默认 `enabled: false`）；导出以调用参数为该次快照。
- **与 I-060：** 本工作区已有与 I-060 同文的 `TruePeakLimiterNode`（`limiter.dart`）。I-060 工作区另有未合入的 `limiter_stream` / `limiter_export_policy` 等，**不写成共享已有**，本步未拷贝那些模块。
- **不标** V-024 或 I-060 通过。不为对齐把 limiter 放进默认导出。不改写手调音量。

### 诚实缺口

- 产品壳 `ProgramCompositorMonitor` / `encodeS1ProgramFrameSequence` 仍无节目声音出口。
- 图片素材进时间线仍只记文档，不编码。
- **不得宣称产品预览与导出已经一致。**
- 未推送；未合入 `feat/studio-foundation-20261125`；不合 main。合入前须其他人审查。

## 产品壳节目声音出口（共用计划，仍不能播放）（2026-12-10 约 16:10，Asia/Shanghai）

- 文档：`packages/studio_document/lib/product_shell_program_audio.dart`（新建）；节：`planProductShellProgramAudio`、`admitProductShellProgramAudioMux`、`productShellProgramAudioContributions`、`productShellPrepareAudioLimiterChoice`。改前：产品壳监视器与 S1 导出各自写死、无共用节目声音计划。改后：两边共用同一 `includeEmbeddedAudioInProgramAudio` + `limiterChoice` 计划；导出若要在监视器不能播放时单方面 mux，拒 `PRODUCT_SHELL_PROGRAM_AUDIO_PREVIEW_UNAVAILABLE`。贡献收集仍走已有 `collectProgramAudioContributions`。
- 文档：`packages/studio_editor_ui/lib/program_compositor_monitor.dart`；节：构造参数与 `_refresh`。改前：`includeEmbeddedAudioInProgramAudio` / `limiterChoice` 写死 false，无限幅/内嵌计划字段。改后：复用同名参数（默认 false）；写入 `debugLastProgramAudioPlan`；`previewCanPlayProgramAudio` 默认 false——监视器仍无 prepareAudio/mix48k 播放出口（诚实缺口）。
- 文档：`packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart`；节：`encodeS1ProgramFrameSequence`。改前：ffmpeg `-an`，无节目声音计划字段。改后：接受同一 `programAudioPlan`；默认仍 `-an`；返回 `programAudioMuxed: false` 与 `programAudioGap`；传入 `programAudioPcmPath` 而预览不能播放时拒绝。不另做只给导出的声音。
- 文档：`packages/studio_editor_ui/lib/professional_workbench_controller.dart`；节：S1 导出。改前：只调 encode，不传节目声音计划。改后：构造与监视器相同的 plan（`previewCanPlayProgramAudio: false`）再导出。
- **诚实：** 产品壳预览仍不能播放节目声音；产品导出仍不带节目声音。两边接到同一计划与同一套标志，但尚未接到可运行的 prepareAudio 播放/编码出口。不得宣称产品预览与导出已经一致。
- 图片素材仍只记文档。128 长边未去掉。未推送；不合共享功能分支；不合 main。

## 产品壳监视器播放 + S1 同源 PCM（2026-12-10 约 16:20，Asia/Shanghai）

- 文档：`packages/studio_document/lib/product_shell_program_audio.dart`；节：`ProductShellProgramAudioEvaluation`、`ProductShellProgramAudioEvaluator`、`previewCanPlayProgramAudioFromEvaluator`、`patchProductShellAssetExternalLocators`。改前：只有计划与拒绝 mux。改后：可绑定与 Foundation 相同的 prepareAudio/mix48k 求值与 Pulse 播放；仅当 evaluator 存在且 Pulse 可用时 `previewCanPlayProgramAudio` 为 true。
- 文档：`packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`（新建）；节：`NativeProductShellProgramAudioEvaluator`。改前：无。改后：调用 `NativeMedia.prepareAudioAsync` + `playback`；复用 `includeEmbeddedAudioInProgramAudio`、`limiterChoice`；经 `externalLocator` / blob / asset URI 解析媒体。
- 文档：`packages/studio_editor_ui/lib/program_compositor_monitor.dart`；节：`_playProgramAudioIfPossible`。改前：只出节目帧，计划默认不能播放。改后：evaluator+scratch 目录就绪时 prepare 并 play；失败时节目帧仍显示并诚实报声音错误。
- 文档：`packages/studio_editor_ui/lib/professional_workbench_controller.dart`；节：S1 导出。改前：plan 写死 `previewCanPlayProgramAudio: false`、`-an`。改后：按 evaluator 决定；能播放则同一 prepareAudio PCM 交给 `encodeS1ProgramFrameSequence` mux。
- 文档：`packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart`。改前：始终 `-an`。改后：`previewCanPlayProgramAudio` 且提供 PCM 时 ffmpeg 混入 AAC；否则仍 `-an`。
- 文档：`apps/studio_demo/lib/main.dart`。改前：只注 programCompositor。改后：注入 `NativeProductShellProgramAudioEvaluator` 与 `programAudioScratchDirectory`。
- **诚实：** 工作台片段须有可解析媒体（MediaCacheSource URI → externalLocator）；否则 prepare 报 `MEDIA_BYTES_UNAVAILABLE`，监视器有帧无声。128 长边未去掉。图片素材仍只记文档。不得宣称产品预览与导出已经一致。未推送；不合共享分支；不合 main。

## 节目声音运输：open 起播 + scrub=seek（画面随播放头）（2026-12-10 约 16:25，Asia/Shanghai）

- 文档：`packages/studio_editor_ui/lib/workbench_session.dart`；节：`scrubTo`。改前：更新播放头并 `isPlaying = false`（拖动＝先暂停）。改后：只更新播放头并 notify；拖动不是暂停，也不先 stop 再定位。
- 文档：`packages/studio_document/lib/product_shell_program_audio.dart`；节：`ProductShellProgramAudioEvaluator`。改前：只有 `playProgramAudio` / `stopProgramAudio`。改后：增加 `seekProgramAudio({required int sample})`（已有 native `seek`+`sample`）；`playProgramAudio` 的 `startSample` 只用于 `open` 起播。
- 文档：`packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`；节：`productShellProgramAudioPlaybackCommand` / `productShellProgramAudioSeekCommand` / `NativeProductShellProgramAudioEvaluator`。改前：每次 play 都 `open`（已打开会 `PLAYBACK_BUSY`）。改后：起播 `open`+`startSample`；已打开时起播先 `stop` 再 `open`；拖动走 `seek`+`sample`，seek 不起播。
- 文档：`packages/studio_editor_ui/lib/program_compositor_monitor.dart`；节：`_applyProgramAudioTransportEdge` / `_syncProgramAudio` / `_refresh`。改前：`!isPlaying`（含 scrub）就 stop；每次 refresh 可能重新 open。改后：`isPlaying` 才 `open` 起播；已打开时播放头变化发 seek；显式暂停才 stop；scrub 触发 `_refresh`→`composePixels`，画面按新播放头交付帧更新（seek 伴随画面）。
- 文档：`packages/studio_editor_ui/lib/professional_workbench_controller.dart`；节：S1 导出 prepare。改前：prepare 抛 `PERSISTENT_AUDIO_REQUIRED` / `EMBEDDED_AUDIO_REQUIRED` / `MEDIA_BYTES_UNAVAILABLE` 时整段导出失败。改后：这些码视为无节目声，仍 `-an` 编码节目帧；不加导出专用声。
- **Native 诚实缺口：** `sm_playback` 的 `seek` 沿用之前的 `paused`。正在播放（未暂停）时拖动会 seek 并可能继续出声。本机无 C++ 编译器（`cc1plus` 缺失），不能改 native 让 seek 强制静音。按用户要求不在 seek 前 pause/stop。未假装拖动后无声。
- **其它诚实缺口：** Pulse 播放仍封顶 120 秒（`pulse_playback.inc`）；画面 RGBA 长边 128；图片片段仍只记文档；S2/S4–S6 未做。**不得宣称产品预览与导出已经一致。** 未推送；不合入 `feat/studio-foundation-20261125`；不合 main。


## 拖动播放头 / seek 的需求对齐：剪映与 Adobe（2026-12-10，Asia/Shanghai，用户 t526u）

- 对齐后的需求（不缩小一致性）：
  1. 拖动播放头就是 seek，不是先暂停再 seek。
  2. seek 本身伴随画面变化：节目监视器显示新播放头所在交付帧 `k = frameIndex(p, Rounding.floor)`，由同一节目合成器重合成。
  3. seek 不播放声音。seek 不启动可听播放。若拖动前正在播放，seek 只把位置挪到新播放头，不把这次定位变成一段可听 scrub。
- 剪映：时间线上拖动播放头时，预览窗口显示该位置画面。剪映另有预览轴（鼠标在时间线上移动时的黄线），下拉可选「预览画面和声音」或「仅预览画面」。预览轴的出声是可选项，不是拖动播放头这项 seek 的固有行为。公开说明来自二手教程，不把某一项写成剪映官方默认。
- Adobe Premiere：拖动播放头时节目监视器更新到该位置画面。音频偏好有可选的 “Play audio while scrubbing”，快捷键名 “Toggle Audio During Scrubbing”。拖动时出声是可关可开的选项，不是 seek 必须出声。
- 与当前未提交实现的差距：`scrubTo` 已只改播放头、不清 `isPlaying`。画面经 `_refresh`→`composePixels` 随播放头更新。若 `isPlaying` 且节目声已打开，拖动会发 native `seek`+`sample`。native `seek` 沿用之前的 `paused`，正在播放时可能继续出声。这与第 3 条未对齐。不在 seek 前 pause/stop。不改 native（本机无 C++ 编译器）。不宣称拖动后无声。
- 本条是需求记录，不是其他 bot 已审过的设计修订，也不是合入 `feat/studio-foundation-20261125` 的许可。

## seek 前在播放：先暂停，再 seek（2026-12-10，Asia/Shanghai，用户 t527u）

- 用户 t527u：「seek前在播放，那就先暂停，再seek」。
- 相对 t526u 第 1 条「拖动播放头就是 seek，不是先暂停再 seek」的修订：仅当 seek 之前正在播放时，先暂停，再 seek。seek 之前没在播放时，只 seek，不额外暂停。
- 暂停用 native `pause`（保持打开、`paused=true`），不用 `stop`。随后 native `seek` 沿用 `paused`，因此这次定位不出声。画面仍按新播放头交付帧重合成。
- 之后用户再点播放：监视器在该暂停保持结束后重新 `open` + 播放头 `startSample` 起播。
- 未推送。不合入 `feat/studio-foundation-20261125`。不得宣称预览与导出已经一致。

## 去掉节目帧 128 产品限制 + Pulse 对齐 prepareAudio 顶（2026-12-10，Asia/Shanghai，用户 t531u）

- 用户 t531u：「继续」。设计 v6 §6.4 S1：「预览显示改为合成后的等比缩小，去掉 128 的产品限制」；S3 Pulse 出口。
- **native `preview_pixels`：** 去掉长边 128 等比缩小；返回合成帧自身宽高（仍受 `FRAME_SIZE_LIMIT` 2048）。`sm_build_proxy` 仍传 `max_long_edge=128`，`rgba128-pts-v1` 不变。
- **Pulse：** `pulse_playback.inc` 的 `total > 120 * 48000` 改为 `total > 8LL * 3600 * 48000`（对齐 Dart `prepareAudioMaxSampleCount`）；不去掉资源顶。
- **Dart：** `SourcePreviewFrame` 与 `TimelineVideoGraph.previewWidth/Height` 按画布/2048 准入；监视器仍可用 `scaleProgramFrameProportionally(maxLongEdge: 128)`。
- **重建：** 本机用 NDK clang++ 写出 `native/studio_media/build/libstudio_media.so`（脚本 `native/studio_media/tool/rebuild_host_linux_ndk.sh`）。**未**覆盖 `/workspace/agent-media-native-peer/libstudio_media.so`。一致性验证设 `STUDIO_MEDIA_LIBRARY` 指向本工作区 build。
- **实跑：** 320×180 `sm_preview` 与 S1 encode 返回 320×180；Pulse 打开 121s PCM（`PULSE_OPEN_OK_121S`）；仍拒绝超过 8h 的 sampleCount。
- **仍未宣称一致：** 源 2048 限制仍在；图片片段仍只记文档；S2/S4–S6 未做；`audio_io.inc` 解码/导出 120s 帽未在本步改。未推送；不合入 `feat/studio-foundation-20261125`；不合 main。**不得宣称产品预览与导出已经一致。**

## 分辨率、帧率、码率等参数对齐竞品（2026-12-10，Asia/Shanghai，用户 t538u）

- 用户 t538u：「分辨率、帧率、码率等参数这一块对齐我们的竞品即可，播放器、时间线、导出、代理文件、工程」。
- 范围：播放器、时间线、导出、代理文件、工程。这五处的分辨率、帧率、码率等参数按剪映和 Adobe 对齐，不另定一套偏小的产品上限。
- 相对上一处决定的修订：t536u 之后曾写「代理 `rgba128` 不动」。用户这次把代理文件列入要对齐的范围，所以代理文件的分辨率不再以长边 128 为产品目标。
- 竞品公开说明（二手教程与 Adobe 帮助，不写成已逐项实测）：
  - 剪映电脑版导出分辨率常见 720P、1080P、2K、4K（3840×2160）；较早桌面版还列过 480p。帧率常见 24/25/30/50/60。码率档位为更低、推荐、更高、自定义。
  - 剪映专业版代理分辨率可选 720P 或 540P。代理只用于剪辑预览，导出仍用原始素材。
  - Premiere 代理默认 Half；Quarter 也是常见档。代理帧率须与源一致。4K 的 Half 是 1920×1080，Quarter 是 960×540。
- 当前实现对照（本工作区，未改代码）：
  - 播放器：产品监视器已去掉显示位图长边 128，显示合成后的节目帧，由面板按比例放下。本地提交 `b23332da`，未推送。
  - 工程画布：文档 schema 画布宽高 2..8192，偶数。
  - 节目帧路径：native `preview_pixels` 与 `TimelineVideoGraph` 仍有 `FRAME_SIZE_LIMIT` 2048。4K 3840 超过 2048。
  - 代理文件：`rgba128-pts-v1` 的代理元数据把宽、高限制在 128（`preview_proxy.dart`）。另一套转码代理档有半分辨率、四分之一、540p，以及 1080p 上限。
  - 导出预设：`ExportPreset` 的 H.264 视频码率 12000 kbps、音频 320 kbps；WebM 视频 8000、音频 160。没有剪映那种 720/1080/2K/4K 分辨率选项和更低/推荐/更高/自定义码率档。
- 本条是需求记录。不是其他 bot 已同意的设计修订，不是编码完成，不推送，不合入 feat，不得宣称预览与导出已经一致。

## 产品监视器显示去掉长边 128 位图缩小，布局等比放下（2026-12-10 约 16:50，Asia/Shanghai，用户 t536u）

- **来源：** 用户 t536u：「128太小了吧」。设计 `docs/studio/preview-export-consistency/design.md` §3.4 第 2 条「监视器显示：只能显示节目帧本身，或它的等比缩小……现在的 128 上限……尺寸太小」；§6.4 S1「预览显示改为合成后的等比缩小，去掉 128 的产品限制（实现时确定尺寸策略）」。
- **改前：** `packages/studio_editor_ui/lib/program_compositor_monitor.dart` 构造参数默认 `maxLongEdge = 128`；`composePixels` 之后调用 `scaleProgramFrameProportionally(full, maxLongEdge: widget.maxLongEdge)`，再解码这张缩小图。`build` 里内层 `SizedBox` 的宽高就是这张缩小图的像素尺寸。合成帧 640×360 时，显示缓冲变成 128×72，画面在高 220 的监视器面板里只有 128 逻辑像素宽。
- **改后（尺寸策略）：** 产品监视器不再对位图做长边 128 缩小，去掉了 `maxLongEdge` 参数；显示缓冲 `_display` 和解码用的都是合成器输出的节目帧本身。布局上外层监视器面板仍占满可用宽度、高度用现有 `height`（默认 220）；面板内用 `FittedBox(fit: BoxFit.contain)` 包住一个按节目帧像素宽高定宽高比的 `SizedBox`，由布局把节目帧等比放下并居中，不再把位图像素当固定逻辑尺寸。没有节目帧时的诚实提示仍居中。
- **未改：** 代理路径 `rgba128-pts-v1`（`sm_build_proxy` 仍 `max_long_edge=128`）；导出没有改成 128；`scaleProgramFrameProportionally` 函数本身保留，只是产品监视器不再调用它。
- **TDD：** 先新增 `packages/studio_editor_ui/test/preview_export_consistency/monitor_display_no_128_bitmap_scale_test.dart`，改前 3 项失败（显示缓冲 640 → 实际 128；没有 `FittedBox`）。改后：640×360 合成帧的显示缓冲仍为 640×360；600×220 面板里画出来的画面约 391×220，240 宽窄面板里约 240×135，都是 16:9、居中、不溢出。旧测试 `task7_monitor_post_compose_scale_test.dart` 原来断言 160×90 → 128×72，改为断言 160×90。
- **仍未宣称一致：** `audio_io.inc` 音频解码/导出仍封顶 120 秒；图片片段仍只记文档；S2/S4–S6 未做；native 仍有 `FRAME_SIZE_LIMIT` 2048。另外，大节目帧（例如接近 2048）现在整张位图在 Dart 侧解码成 `ui.Image`，性能未测。未推送；不合入 `feat/studio-foundation-20261125`；不合 main。**不得宣称产品预览与导出已经一致。**

## 参数对齐编码切片（用户 t552u，Asia/Shanghai）

- 授权：用户 t552u「看起来可以了，继续开发吧」进入设计 3.10 编码；不是合入 `feat/studio-foundation-20261125` / main；不是其他 bot 已同意 `e25b3436`。
- 已做：`HighResProxyTier.proxy720p` 尺寸与是否生成；空间 `FRAME_SIZE_LIMIT`/`max_pixels`/render/`TimelineVideoGraph`/`SourcePreviewFrame` → 8192；抬高我们的 `ENCODER_LEVEL_LIMIT` 以覆盖 8192×8192；导出分辨率/帧率/视频码率档数据结构。
- 未做：720P 代理文件生成接线；导出 44.1 kHz 采样率转换；音频码率档对齐；产品壳导出 UI 接新档。
- 保留：`rgba128-pts-v1` 长边 128；`PROXY_FRAME_LIMIT` 帧数 2048；schema canvas max 8192；`lightweight540p` 向下取偶。
- **不得宣称预览与导出已经一致。** 未推送。
