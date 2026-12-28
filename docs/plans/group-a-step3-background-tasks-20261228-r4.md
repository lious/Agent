# 规划草案 R4：组 A 补缺·第三步（统一后台任务与失效）

- **版本**：R4。取代 R3。R3 已推到远端 `68af5295`。字幕导出、音频和美术设计同意 R3。跨端不同意 R3：第七节第 2 条仍写队列中有尚未结束的用户导出时挡住后台派生任务，没有排除 `paused`，与第 3.3 节和 T20 不一致。本版把这一条改成只有已排队或正在运行的用户导出挡住新的后台派生任务，`paused` 不阻挡。第 3.3 节里同一句「尚未结束」也改成已排队或正在运行，避免再被读成包含暂停。
- **R3 相对 R2**：R2 已推到远端 `cef78302`。美术设计、字幕导出和跨端同意 R2。音频不同意 R2：带 `prefabId` 打开草稿时，`bindDraft` 在 `applyPrefab` 后提前返回，R2 没有要求防止重复取消的标记也在这次提前返回之前记下。本版补上这一点。字幕导出另有一条不阻塞说明：导出状态还有 `paused`，R2 只写了已排队和正在运行时挡住后台派生任务。本版写明 `paused` 不算作阻挡。R2 对其余审核意见的改正全部保留。
- **R2 相对初稿**：音频、字幕导出和美术设计不同意初稿。音频指出三点：防饥饿只加有效权重、不能跨过优先级层级；最高层内后台派生任务等待后可能超过仍在等待的用户导出和用户归档；`bindDraft` 在带 `prefabId` 时会提前返回。字幕导出另外指出：导出由 D7 `RenderQueueManager` 执行，调度权重 110 本身不会让导出先于最高层后台任务运行。字幕导出和美术设计也指出防饥饿会越过用户导出和归档。跨端也不同意初稿，并指出跨设备交接面板在解包成功后直接调用 `restoreProjectJson`，不经过 `bindDraft`。本版逐条改正。
- **日期**：2026-12-28（Asia/Shanghai，UTC+8）
- **起草**：啾啾
- **状态**：**待字幕导出、音频、跨端、美术设计审核**（须 4/4 审核同意后才能编码）
- **分支**：`feat/studio-foundation-20261125`（**不合并 `main`**）。规划文稿与代码一样推到该分支。未获 4/4 前不编码。不改 `apps/studio_demo/analysis_options.yaml`。
- **母方案**：`docs/plans/group-a-gaps-20261228-r7.md`（已批准母方案第四章、第五章第三步、第六章 T20–T23）
- **代码基线**：`/tmp/agent-repo`，分支 `feat/studio-foundation-20261125`，代码提交 `d8ce6abb`（含已推送的第一步与第二步；当前本地 HEAD `f3f587a6` 仅追加第二步推送记录）
- **证据口径**：以下当前行为与行号均来自 `d8ce6abb` 静态源码阅读，未改动产品代码，未运行测试。

路径缩写：`UI/` = `packages/studio_editor_ui/lib/`；`WS` = `UI/workbench_session.dart`；`PWC` = `UI/professional_workbench_controller.dart`；`SCHED/` = `packages/studio_media_cache/lib/src/scheduler/`。

---

## 一、目标与用户问题对照

本步落实 R7 第五章「组 A 补缺·第三步：统一后台任务和失效」，直接回答组 A 后台任务的 6 项问题：

| 用户问题 | 当前状态（`d8ce6abb`） | 第三步提议 |
| --- | --- | --- |
| 1. 哪些功能接入后台任务 | 已有调度器和协调器，但生产代码未调用 `registerRunner`，仅测试注册；波形、预渲染、导出、代理、归档各走各的 | 以 `session.backgroundScheduler` + `BackgroundTaskCoordinator` 为统一入口接入收纳/探测、缩略图、波形、代理、预渲染、字幕交付、归档；导出保留 D7 `RenderQueueManager` 唯一执行，由任务中心镜像并转发控制；未实现的 AI/ASR 只标不可用 |
| 2. 效果叠加顺序 | 预览/合成与过滤图各有实现，后台调度尚未建立与效果链一致的依赖与指纹分层 | 按 R7 4.2 提议顺序作为调度依赖依据；编码前与现有合成器逐项核对，不改变现有画面效果 |
| 3. 任务互斥规则 | 已有 `ResourcePool` 与 `writeLocks`，但波形和缩略图另走 `DerivedMediaLimiter`，预渲染/归档/导入未走调度锁 | 统一资源槽、同键单写者、同指纹去重、同工程保存串行、归档读固定快照；缩略图和波形只取一次许可，避免双重占用或死锁 |
| 4. 谁先运行 | `exportRender` 权重 40 低于 `sourceProbe`(100)/`smartPreRender`(90)，`projectArchive` 在 `projectBackgroundProxy` 层，无饥饿提升 | 依赖未就绪不跑；前台编辑/播放优先；用户发起的导出和归档提升优先级；同级按类型权重 → 离播放头距离 → 入队顺序 → 任务 id；长等待低优先级任务按固定规则逐步提升 |
| 5. 改动前序效果是否重跑 | `invalidation.dart` 仅 7 个粗粒度 `ChangeDomain`，`videoEffect` 误令 `highResProxy` 过期；`WS` 单一 `backgroundContentFingerprint()` 缺轨道/专业配置/关键帧值；`toggleMuteSelected` 与轨道静音/独奏不触发 `notifyProjectChanged` | 按 R7 4.4 拆分失效矩阵与按任务类型计算指纹：修正高分代理不因画面效果过期；补齐片段静音、音频轨/视频轨/字幕轨静音独奏失效；过期结果不覆写当前状态；撤销按指纹复用缓存；上游重跑时下游重连依赖 |
| 6. 界面是否显示进度与管理任务 | 已有任务中心、管线面板和导出侧栏，支持暂停/恢复/清理/重跑/重试/取消；但缺少不确定进度、部分等待原因、示例隔离、导出暂停/恢复转发与切工程隔离 | 复用现有任务中心与管线面板（无弹窗、触控 ≥ 48 dp）；真实进度/不确定进度与等待原因齐全；默认只显示真实任务，示例模式显式标注「示例」；切工程取消或隔离旧工程任务 |

---

## 二、当前代码行为（`d8ce6abb` 实查）

### 2.1 调度器、协调器与资源池

- `SCHED/background_scheduler.dart:865-965`：`BackgroundMediaJobScheduler._rebalance()` 已支持重试退避、DAG `dependsOn` 检查、全局并发、`ResourcePool` 资源槽与 `writeLocks`、磁盘预算检查。但若从未调用 `applySignals`，`_signals == null` 会直接返回，作业不会进入运行态。
- `SCHED/background_job.dart:513-545`：`compareBackgroundMediaJobs` 排序为：`MediaJobPriority` → `BackgroundTaskKind.priorityWeight` → `distanceToPlayheadMs` → `enqueuedSeq` → `jobId`。目前没有低优先级等待过久的提升（anti-starvation）机制。
- `SCHED/task_kind.dart:130-147`：`exportRender` 默认优先级为 `playheadDirtyPrerender`，但 `priorityWeight = 40`，低于同层的 `sourceProbe(100)` 与 `smartPreRender(90)`；`projectArchive` 默认优先级为 `projectBackgroundProxy`、`priorityWeight = 42`。
- `SCHED/resource_pool.dart:30-56`：默认容量为 `cpuDecodeEncode = 2`（导出期间 `1`）、`gpuOrNeural = 1`、`diskIo = 2`、`exportExclusive = 1`，导出激活时暂停 `projectBackgroundProxy` 和 `remotePrerender`（`EXPORT_ACTIVE_DEGRADED`）。
- `SCHED/task_coordinator.dart:143`：定义了 `registerRunner(kind, runner)`，但在 `packages/` 生产代码中**零调用**（仅 `packages/studio_editor_ui/test/background_task_b4_e2e_workbench_test.dart` 调用）。
- `SCHED/background_scheduler.dart:169`：有 `addDependency`，但尚无上游重跑产生新 `jobId` 时把下游 `dependsOn` 改指向新任务的接口。

### 2.2 各功能的实际执行路径

- **缩略图与波形**：`packages/studio_media_cache/lib/studio_media_cache_io.dart:40-100` 提供 `DerivedMediaLimiter`（缩略图 2、波形 2、合计 4）。`FfmpegFilmstripExtractor`（`studio_media_cache_io.dart:155-183`）直接调用 `limiter.acquireFilmstrip()`，未接入工作台调度器；`FfmpegWaveformPeakExtractor`（`studio_media_cache_io.dart:325-337`）内部自建独立 `BackgroundMediaJobScheduler`，未注入 `session.backgroundScheduler`。
- **高分代理**：`FfmpegProxyGenerator`（`studio_media_cache_io.dart:735-767`）只读取源媒体并做等比缩放 `scale=trunc(iw/$divisor/2)*2:trunc(ih/$divisor/2)*2`；`FfmpegProxyTranscoder`（`packages/studio_media_cache/lib/src/io/ffmpeg_proxy_transcoder.dart:11-67`）通过 `proxyVideoFilter(plan)` 仅做缩放，不应用时间线上的变换、蒙版、调色或 LUT。`UI/media_bin_panel.dart:394-455` 导入/重连/代理生成直接调 `probe`、`_collectIfConfigured` 和 `ProxyMediaManager`，未向 `backgroundScheduler` 登记任务。
- **智能预渲染**：`WS:2039-2135` 的 `runDirtyPreRenders()` 在统一调度器之外串行调用 `preRenderExecutor.renderSegment`，完成后直接写回整组 `preRenderSegments`（`WS:2135`），无工程 id / 任务代次 / 输入指纹写回校验。不可用时保持 `stale`（`WS:2060-2099`），空时间线显示空态（`WS:1864-1873`）。
- **导出队列**：`PWC` 持有 D7 `RenderQueueManager`，`UI/background_task_center_panel.dart:17-33` 已把导出队列映射进 `TaskCenterSummary`，并在 `668, 691-692, 707-708` 转发了重新入队、重试、取消；`PWC:1007-1014` 已有 `pauseRenderJob` / `resumeRenderJob`，但任务中心与 `TaskCenterItem` 尚未暴露单个导出任务的暂停/恢复转发。
- **归档**：`UI/streaming_archive_panel.dart:62-110` 直接调用 `WorkbenchArchivePort.pack/unpack` 并用页内 `_ArchiveUiPhase` 显示进度与取消，未向统一调度器登记 `BackgroundTaskKind.projectArchive` 任务。
- **宿主执行器注入**：`apps/studio_demo/lib/main.dart:305-370` 注入了 `NativeWorkbenchArchivePort`、`FfmpegProxyGenerator`、`FfmpegFilmstripExtractor`、`FfmpegWaveformPeakExtractor`、`FfmpegRenderExecutor`、`FfmpegProxyTranscoder`、`FfmpegPreRenderExecutor`，但未向 `BackgroundTaskCoordinator` 注册对应 `BackgroundTaskRunner`；`apps/studio_web/lib/main.dart:164-172, 382` 注入的是 `UnavailableProxyTranscoder`、`UnavailablePreRenderExecutor`、`LocalRuntimeUnavailableRunner`。

### 2.3 当前失效与指纹缺口

- `SCHED/invalidation.dart:8-33, 75-109`：现有 `ChangeDomain` 只有 7 个值（`sourceMedia`、`clipRange`、`videoEffect`、`audioGain`、`audioSourceOrStem`、`captionTextOrStyle`、`upstreamAiOutput`）：
  - `ChangeDomain.videoEffect` 错误地令 `BackgroundTaskKind.highResProxy` 过期（`invalidation.dart:96-100`）。
  - `ChangeDomain.clipRange` 未包含按片段区间取样的 `filmstrip`（`invalidation.dart:93-95`）。
  - 未区分片段静音、音频轨静音/独奏、视频轨静音/独奏、字幕轨静音/独奏四类变更，也未区分画面预渲染、含音频预渲染与字幕叠加预览。
- `WS:864-883`：`backgroundContentFingerprint()` 仅拼接片段基础字段、`prefabs`、`keyframes.length`（只有数量，没有具体关键帧值）和 `previewStrength`，未按任务类型计算，也不包含 `tracks` 静音/独奏、`professional`、媒体源哈希或字幕旁路。
- `WS:1881-1901`：`syncPreRenderSegmentsFromTimeline` 把 `clip.gainDb`、`clip.muted` 和 `visualPro`（含 `captions`/`captionStyle`）混在同一个 `TimelinePreRenderSegment` 指纹里，且不含轨道 `muted`/`solo`。
- `PWC:3549-3589`：`fingerprintFor(preset)` 的 `clips` 列表中未显式包含 `gainDb`、`muted`；虽然包含 `session.toProjectJson()`（`WS:3434` 含 `professional`），但 `toggleMuteSelected`（`WS:3089-3105`）和 `setTrackMuteSolo`（`UI/professional_nle_adapter.dart:532` → `WS:628` `commitProfessional`）均未调用 `notifyProjectChanged`。
- `WS:628-660, 2669-2702`：`commitProfessional`、`applyPanelSession`、`cancelPanelSession` 目前都不调用 `notifyProjectChanged`；全仓 `notifyProjectChanged` 仅在 `WS` 9 处调用（`990, 1255, 1395, 1540, 3061, 3320, 3889, 4205, 4232`）。
- 轨道可见性现有实现（`packages/studio_document/lib/visual_track_visibility.dart:13-81`、`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:94, 123`）：
  - `visibleVideoTrackIds`：仅在 `kind == 'video'` 轨道内计算，`muted` 优先于 `solo`，任一视频轨 `solo` 时只显示 `solo` 的视频轨。
  - `isCaptionTrackVisible`：仅在 `kind == 'caption'` 轨道内计算，`muted` 优先于 `solo`，字幕轨独奏不连带隐藏视频轨或音频轨。

### 2.4 界面与工程切换现状

- `UI/export_rail_taskbar.dart:599-728`：已有任务中心与管线视图切换，触控目标均采用 `EditingBayTokens.minTouch`（48 dp），无弹窗。
- `UI/proxy_prerender_workbench_bar.dart:400-404` & `WS:1598-1648`：「示例作业」按钮会向 `session.backgroundScheduler` 注入 3 条演示作业并写死电量/温度/8 GiB 预算；任务中心当前未按真实/演示模式隔离列表，也未给演示作业加「示例」标记。
- `UI/desktop_workbench_shell.dart:184-191`：切草稿 `_onDraftsChanged()` 只更新布局控制器，未取消或隔离旧工程在 `backgroundScheduler` 中运行/排队的后台任务。

---

## 三、提议方案

### 3.1 统一接入范围与依赖图

以每个工作台会话的 `session.backgroundScheduler` 与 `PWC.backgroundCoordinator` 为统一调度入口；原生端在 `apps/studio_demo/lib/main.dart` 注册真实执行器，Web 端对无本地执行器的任务继续显式标明不可用（不伪造成功）。

| 功能 | 接入方式 | 依赖 |
| --- | --- | --- |
| 素材导入收纳、源探测 | 在协调器注册真实执行器（`sourceProbe`）；导入收纳与源探测顺序登记 | 无 |
| 缩略图（`filmstrip`） | 注册真实执行器，保留 D1 采样规则与取消语义 | 源探测或已有有效源 |
| 波形（`waveform`） | `FfmpegWaveformPeakExtractor` 支持注入共享 `BackgroundMediaJobScheduler`；未注入时保留独立实例供单测 | 源探测或已有有效源 |
| 高分代理（`highResProxy`） | 注册真实执行器（`FfmpegProxyTranscoder` / `FfmpegProxyGenerator`），媒体库与代理栏通过统一入口登记 | 源探测 |
| 智能预渲染（`smartPreRender`） | 每个脏区段登记任务，按需区分画面预渲染与含音频预渲染指纹；取消直接绕过调度器写回 `preRenderSegments` | 对应源；若开启优先代理且代理已登记，则等待该代理或显式回退原件 |
| 字幕叠加预览与字幕交付（`captionDelivery`） | 字幕交付登记为用户发起的任务；字幕叠加预览缓存纳入统一失效与指纹管理 | 已提交的字幕与所需字体 |
| 导出（`exportRender`） | 保留 D7 `RenderQueueManager` 为唯一执行者；任务中心镜像其状态，并把暂停、恢复、取消、重试、过期重排转发给它；同时把 D7 队列中已排队或正在运行的用户导出同步给调度器，期间不启动新的后台派生任务 | 导出快照所需资源 |
| 归档（`projectArchive`） | `StreamingArchivePanel` 发起打包/解包时向统一调度器登记任务，转发真实进度与取消令牌 | 已提交快照 |
| ASR、翻译、AI 分轨、抠像等 | 保持只显示不可用及原因，不创建虚假运行任务 | 需要本地模型/执行器，本步不接入 |

### 3.2 效果叠加顺序与合成器核对

调度依赖与缓存层级以 R7 4.2 提议顺序为基准：

1. 源媒体解码与片段裁剪、变速（`RetimeMap` / `timeMap`）。
2. 片段基础变换、裁切、蒙版。
3. 片段调色与片段效果，按片段内 `effectIds` 顺序。
4. 轨道叠加与转场（参考 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:334-400` 现有多视频轨升序 source-over 与转场采样）。
5. 序列 LUT。
6. 字幕叠加预览（`S1ProgramCompositor.coverageForCaption` 重绘，受 `isCaptionTrackVisible` 控制；字幕烧录目前 `WS:2465` `captionBurnExecutionWired = false`，导出仍标明不支持烧录）。

音频独立一条链：源音频 → 片段增益与关键帧（及片段静音）→ 轨道混音（含各轨静音与节目声音跨轨独奏）→ 与视频一起导出。D5 中尚未接入节目声音导出的混音页 `data['mixer']` 推子、声像、均衡、压缩、门限与时间线离线混音，继续标明未接入，**不写入**已生效导出能力。

> **编码前核对要求**：编码前须与 `s1_native_cpu_frame_source.dart` 及 `timeline_filtergraph.dart` 实际合成顺序逐项核对；若现有合成顺序与上述提议不同，以现有合成顺序为准并提交审核，不在本步改变画面效果。

### 3.3 优先级、饥饿提升与互斥规则

1. **谁先运行**：
   - 依赖（`dependsOn`）未完成或上游已失败/取消的任务不可运行，进入阻塞态并显示上游原因。
   - 前台编辑与播放优先：播放期间通过 `applySignals(isPlaying: true)` 暂停/降低后台并发（现有 `IdleThrottlePolicy`）。
   - **用户主动发起的导出优先于后台派生任务**：`exportRender` 与 `sourceProbe`、`smartPreRender` 同在最高层 `playheadDirtyPrerender`，但 `exportRender` 的 `priorityWeight = 40`，低于 `sourceProbe` 的 100 和 `smartPreRender` 的 90。本步把镜像用的 `exportRender` 有效权重定为 110，只用于任务中心排序展示。D7 `RenderQueueManager` 仍是导出的唯一执行者，调度器不执行导出。用户导出的优先不靠这个权重实现：只要 D7 队列里有用户发起且已排队或正在运行的导出，调度器就不启动新的后台派生任务，包括最高层的 `sourceProbe` 和 `smartPreRender`。已经在运行的后台派生任务在当前这一段结束后不再继续下一段，直到该导出结束或取消。状态为 `paused` 的用户导出不阻挡：暂停导出后，后台派生任务可以按原规则启动。暂停的导出恢复后回到 `queued`，此时重新挡住新的后台派生任务。导出结束或取消后，被挡住的后台任务按原规则继续。
   - **归档提升**：用户发起的 `projectArchive` 当前默认层级是较低的 `projectBackgroundProxy`，层级比较先于权重。本步把用户发起的归档提升到最高层 `playheadDirtyPrerender`，有效权重定为 105，低于用户导出的 110，高于同层 `sourceProbe` 的 100。同一时间只允许一个归档写入，写入锁键为 `archive:write`。
   - 其余后台任务保持现有顺序：源探测 → 播放头附近预渲染 → 缩略图与波形 → 高分代理 → 其他后台任务；同级按离播放头距离升序 → 入队顺序 → 任务 id。
   - **防饥饿**：只作用于可运行任务，不包括依赖阻塞、手动暂停或导出期间强制降级的任务。从进入可运行状态起等待满 120 秒后，该任务进入防饥饿档。防饥饿档排在所有未进入该档的任务之前，包括更高 `MediaJobPriority` 层级上仍未等待满 120 秒的任务。同一防饥饿档内，先按进入可运行状态的时间，早的在前；时间相同再按任务 id。这样较低层级的可运行任务不会一直排在最高层任务后面。
   - **用户导出和用户归档不被越过**：仍在等待的用户发起导出，以及仍在等待的用户发起归档，只要已经可运行，就排在防饥饿档和其他后台派生任务之前。后台派生任务即使等待超过 120 秒，也不能排到它们前面。用户导出仍排在用户归档之前。用户导出或用户归档若自身依赖未完成、被手动暂停，则不参与这一优先，此时防饥饿档按上一条排序。
   - T20 断言：较低层级的可运行任务在等待满 120 秒后，会先于尚未等待满 120 秒的最高层后台任务执行；等待超过 120 秒的 `sourceProbe` 和 `smartPreRender` 仍排在可运行且仍在等待的用户导出、用户归档之后。
2. **资源互斥**：
   - 沿用 `ResourcePoolConfig.defaults`：CPU 编解码 2（导出期间 1）、GPU/神经网络 1、磁盘 IO 2、导出独占 1。
   - **缩略图与波形单次许可**：接入统一调度器后，缩略图与波形由调度器（或单一共享门控）统一获取一次许可；当两者已走工作台共享调度器时，不再在 `FfmpegFilmstripExtractor` / `FfmpegWaveformPeakExtractor` 内部重复阻塞等待第二套限流锁，避免双重占用或死锁。未注入共享调度器的独立单测仍保留 `DerivedMediaLimiter` 约束。
   - 用户发起的导出在 D7 队列中排队或运行时，向调度器同步该状态。调度器不启动新的后台派生任务，包括 `sourceProbe` 和 `smartPreRender`；已在运行的后台派生任务完成当前一段后暂停。现有导出活跃信号只挡住 `projectBackgroundProxy` 和 `remotePrerender`，本步把这个范围扩到全部后台派生任务。播放时降低后台并发。
3. **写入互斥与去重**：
   - 同一缓存键（`writeLocks`）只允许一个写入者；相同指纹的活动任务自动合并去重（保留现有 `_merge` 优先级提升语义）。
   - 同一工程的草稿保存串行。
   - 归档读取启动时固定的已提交快照，期间允许用户继续编辑时间线，但归档内容不随后续编辑改变。

### 3.4 失效矩阵、指纹与重跑规则（严格对齐 R7 4.4）

#### 3.4.1 失效矩阵

| 变更 | 需要失效的任务 / 缓存 | 不需要重跑 |
| --- | --- | --- |
| 替换或重连源媒体 | 该素材的源探测、缩略图、波形、高分代理、相关预渲染；导出和字幕交付按实际依赖标过期 | 其他素材 |
| 裁剪、移动、分割、变速 | 受影响区段的预渲染；按片段区间取样的缩略图；导出标过期 | 按源文件生成的原始波形和高分代理 |
| 修改前序画面效果（变换、蒙版、调色、LUT） | 从该效果起的后续画面缓存和画面预渲染（及含该画面的导出） | 源缩略图（若为原始帧）、原始波形、**高分代理** |
| 修改后序效果 | 只重跑该效果及其后序 | 该效果之前的缓存 |
| 音频增益、混音 | 含音频的预渲染和导出 | 原始波形数据（界面绘制时反映增益）、画面预渲染与画面缓存 |
| **片段静音** | **含音频的预渲染和导出过期**（片段静音只跳过声音，不跳过画面） | **画面预渲染、画面缓存、原始波形数据** |
| **音频轨静音/独奏** | **含音频的预渲染和导出过期** | **画面预渲染、画面缓存、原始波形数据** |
| **视频轨静音/独奏** | **画面预渲染和相关画面缓存过期；含音频的预渲染和导出也过期**（节目声音独奏可跨轨影响可听音频；画面可见性只在视频轨内按 `visibleVideoTrackIds` 生效） | 原始波形数据、高分代理 |
| **字幕轨静音/独奏** | **字幕叠加预览过期；含音频的预渲染和导出也过期**（字幕可见性按 `isCaptionTrackVisible` 仅在字幕轨内生效，不连带隐藏视频轨或音频轨） | 画面预渲染、原始波形数据、高分代理 |
| 字幕文本或样式 | 字幕交付、字幕叠加预览（当前不烧录字幕，不触发视频导出重导；若将来支持烧录再影响导出） | 当前不烧录字幕时的视频预渲染、原始波形、高分代理 |
| 播放头、选择、缩放 | 无 | 全部 |

#### 3.4.2 关键修正与规则

1. **跨轨独奏作用域**：跨轨独奏只作用于节目声音（program audio）。画面独奏只在视频轨内生效（`visibleVideoTrackIds`），字幕独奏只在字幕轨内生效（`isCaptionTrackVisible`）。
2. **高分代理最终规则**：修正 `SCHED/invalidation.dart:96-100`，使 `ChangeDomain.videoEffect` 不再令 `BackgroundTaskKind.highResProxy` 过期；高分代理仅在 `sourceMedia`（替换或重连源媒体）时过期。
3. **按任务类型计算指纹**：将 `WS.backgroundContentFingerprint()` 改为按任务/缓存类型计算，仅包含该任务实际依赖的数据：
   - **关键帧**：包含每个关键帧的具体值（channel、time、value、interpolation），而不只是 `keyframes.length`。
   - **画面预渲染与相关画面缓存指纹**：包含源媒体哈希、片段区间/变速/变换/蒙版/效果/序列 LUT，以及**视频轨的静音和独奏**；**不包含**片段静音、音频轨静音/独奏、字幕轨静音/独奏或纯音频增益。
   - **字幕叠加预览指纹**：包含已提交字幕内容/样式、字体引用以及**字幕轨的静音和独奏**。
   - **含音频的预渲染与导出指纹**：包含**片段静音**、**各轨（音频/视频/字幕轨）静音和独奏**，以及实际会进入该音频结果的混音参数（不含未接入节目声音导出的 `data['mixer']` 离线字段）。
4. **补齐 `notifyProjectChanged` 触发点**：
   - `WS.toggleMuteSelected()` 触发片段静音变更域（仅失效含音频预渲染与导出）。
   - `WS.commitProfessional()` 在轨道 `muted`/`solo` 变化时，按轨道类型分别触发音频轨/视频轨/字幕轨静音独奏变更域；在视觉/字幕/音频参数提交时触发对应变更域（取代当前完全不通知）。
   - **面板预览与提交隔离**：`commitProfessionalPanelPreview`（面板会话中实时拖动预览）不排队后台任务；`applyPanelSession()` 仅在净变化非空时按最终净变化统一触发一次失效；`cancelPanelSession()` 不产生新的持久后台任务。
5. **分成本层级重跑策略**（保留现有 `InvalidationPolicy` 共识）：
   - 轻量任务（源探测、缩略图、波形、播放头附近预渲染、字幕交付）：自动取消在跑任务并重新排队（若新指纹命中已有缓存则直接复用）。
   - 中等成本任务（高分代理等）：标为 `stale`，由用户一键重跑（`autoRescheduleMediumOnIdle = false`）。
   - 导出任务：只标 `stale`（工程已改，需重新入队），**绝不自动重跑**。
6. **代次隔离与防旧结果覆盖**：每个后台任务在入队/启动时记录 `projectId`、任务代次（`generation` / `projectRevision`）与输入指纹。任务完成时，只把产物写入对应指纹的缓存槽；若当前工程已切换、或当前内容指纹已变化，绝不覆盖当前 `preRenderSegments` 或界面状态。
7. **撤销/重做复用缓存**：撤销或重做后按任务类型重算当前指纹；命中已完成的缓存产物时直接清除 `stale` 并复用，不重复运行。
8. **DAG 上游失败与重连**：上游任务失败或取消时，下游进入 `blockedByDependency` 并展示明确的上游阻塞原因，不伪造成功。上游重跑产生新 `jobId` 时，调度器将所有引用旧上游 id 的下游 `dependsOn` 改指向新 `jobId` 并重新评估状态。

### 3.5 界面与工程切换

- **复用现有面板**：继续使用 `UI/export_rail_taskbar.dart`、`UI/background_task_center_panel.dart`、`UI/background_task_pipeline_panel.dart`，不新增弹窗；移动端从同一任务栏进入，所有交互按钮保持 ≥ 48×48 dp。
- **真实进度与等待原因**：有明确百分比时显示确定进度条；无法得知百分比（如探测/未知时长阶段）时显示不确定进度条。统一以中文展示等待原因：等待依赖（含上游任务名/状态）、等待资源（含资源槽名）、播放中暂停、导出降级暂停、磁盘预算不足、执行器不可用。
- **任务管理与导出转发**：支持单个任务取消、失败重试、过期一键重跑、暂停全部/恢复全部、清理已完成。导出任务的暂停、恢复、取消、重试、过期重新入队统一转发到 D7 `RenderQueueManager`。
- **默认真实列表与示例隔离**：默认任务列表只显示真实任务；`UI/proxy_prerender_workbench_bar.dart` 的「示例作业」仅在显式演示模式下出现，且演示任务携带明显「示例」标签，不与真实任务混淆。
- **切工程隔离**：切换草稿/工程时，取消或隔离旧工程在 `backgroundScheduler` 中未完成的任务，清理当前会话的活跃 UI 视图绑定，旧工程异步回调即使晚到也不得写入新工程状态。`bindDraft` 在 `boundDraftId` 已经换成新草稿后，取消旧任务、递增代次，并记下防止随后同步恢复再次取消的标记；这三件事都发生在 `prefabId != null` 时 `applyPrefab` 之后的提前返回之前。成功把另一份工程载入当前会话、且没有经过 `bindDraft` 的 `restoreProjectJson`，同样取消或隔离旧工程任务并递增代次；返回 false 时不取消、不递增。打开草稿时先 `bindDraft` 再同步 `restoreProjectJson`，这次恢复看到标记后不再取消、不再递增。`restoreProjectJsonUndoable` 恢复自动保存快照时不取消任务、不递增代次。

---

## 四、文件边界

以 R7 4.6 为底。本步提议把同目录三个辅助文件纳入边界，因为导出和归档的种类权重、排序比较和任务中心展示分别定义在这些文件里。纳入与否由本次四方审核决定：

| 目录 / 文件 | 本步允许改动范围 |
| --- | --- |
| `packages/studio_media_cache/lib/src/scheduler/background_scheduler.dart` | 依赖重连（上游重跑改指新 `jobId`）、用户导出/归档优先级提升与防饥饿提升、工程隔离与代次校验、等待原因细化 |
| `packages/studio_media_cache/lib/src/scheduler/task_coordinator.dart` | 真实执行器生命周期、工程 id/代次/指纹完成校验、上游重跑触发下游重连、不确定进度上报 |
| `packages/studio_media_cache/lib/src/scheduler/project_invalidation_bridge.dart` | 按任务类型指纹重算与撤销复用、扩展后的 `ChangeDomain` 传播、D7 导出过期同步 |
| `packages/studio_media_cache/lib/src/scheduler/invalidation.dart` | 修正 `videoEffect` 不令 `highResProxy` 过期；补齐片段静音、音频轨/视频轨/字幕轨静音独奏失效及按片段取样缩略图失效 |
| `packages/studio_media_cache/lib/src/scheduler/task_kind.dart` | 仅调整用户发起的导出和归档的有效权重所依赖的种类定义；不改其他种类的默认权重 |
| `packages/studio_media_cache/lib/src/scheduler/background_job.dart` | 仅增加工程 id、代次、不确定进度，以及排序时使用的有效权重；不改已持久化任务的种类 |
| `packages/studio_media_cache/lib/src/scheduler/task_center_view_model.dart` | 仅映射等待原因、导出单任务暂停和恢复、不确定进度，以及「示例」标记 |
| `packages/studio_media_cache/lib/studio_media_cache_io.dart`、`packages/studio_media_cache/lib/studio_media_cache.dart` | 波形提取器支持注入共享调度器；缩略图与波形接入统一调度器时只获取一次许可 |
| `UI/workbench_session.dart`、`UI/professional_workbench_controller.dart` | 统一提交后通知（含 `toggleMuteSelected`、轨道静音/独奏、面板 apply/cancel）、按任务类型指纹（画面/音频/字幕叠加分离）、注册执行器、预渲染接入调度器与防覆盖、切工程隔离、导出活跃态同步 |
| `UI/media_bin_panel.dart` | 导入收纳/源探测与高分代理任务向统一调度器登记 |
| `UI/background_task_center_panel.dart`、`UI/background_task_pipeline_panel.dart`、`UI/export_rail_taskbar.dart`、`UI/proxy_prerender_workbench_bar.dart` | 真实/不确定进度、等待原因中文展示、导出暂停/恢复/取消/重试转发、示例模式隔离与「示例」标记、不可用原因展示 |
| `UI/streaming_archive_panel.dart`、`apps/studio_demo/lib/main.dart` | 归档任务向统一调度器登记并转发进度/取消；原生宿主注册真实 `BackgroundTaskRunner` |

Web 端（`apps/studio_web/lib/main.dart`）未提供的原生执行器继续保持不可用提示，不伪造执行结果。

---

## 五、定向测试（审核 4/4 通过并编码后执行）

遵循 R7 第五章与第六章要求：先写失败测试，再编码，再运行定向测试及回归。

| 编号 | 覆盖场景 | 关键断言 |
| --- | --- | --- |
| **T20 后台依赖与优先级** | DAG 上游/下游任务、用户导出 vs 后台派生任务、归档任务、同级离播放头距离与入队顺序、长等待低优先级任务 | 下游不早于上游启动；D7 队列中有已排队或正在运行的用户导出时，不启动新的 `sourceProbe`/`smartPreRender` 等后台派生任务；用户导出为 `paused` 时不因此挡住后台派生任务；同级顺序确定；较低层级的可运行任务等待满 120 秒后进入防饥饿档并获得执行；等待超过 120 秒的后台派生任务仍排在可运行且仍在等待的用户导出和用户归档之后，相等也不允许越过 |
| **T21 后台互斥与去重** | CPU/GPU/磁盘 IO/导出独占并发、缩略图+波形统一许可、同缓存键并发写、同指纹重复入队、双归档并发、导出中低优先级降级、播放中降级 | 并发不超过资源上限且无双重锁死锁；同一缓存键无并发写；重复指纹合并；同时只跑一个归档写入；导出与播放期间低优先级按规则暂停/降级 |
| **T22 失效与重跑** | 逐项覆盖 R7 4.4 失效矩阵：源媒体替换/重连、裁剪/移动/分割/变速、前序/后序画面效果（含高分代理不过期）、音频增益、**片段静音**、**音频轨静音/独奏**、**视频轨静音/独奏**、**字幕轨静音/独奏**、字幕文本/样式、播放头/选择/缩放；面板预览/应用/取消；撤销/重做缓存复用；过期任务晚到完成；上游失败与重跑重连；切工程 | 片段静音与音频轨静音/独奏仅令含音频预渲染和导出过期，不令画面预渲染/画面缓存/原始波形过期；视频轨静音/独奏令画面预渲染/画面缓存及含音频预渲染/导出过期，不令原始波形/高分代理过期；字幕轨静音/独奏令字幕叠加预览及含音频预渲染/导出过期，不令画面预渲染/原始波形/高分代理过期；前序画面效果不令高分代理过期；面板预览不排队大量任务，应用仅失效一次，取消无新持久任务；撤销命中缓存复用；旧工程或旧指纹任务晚到不覆盖当前状态；带模板的 `bindDraft` 在提前返回前已取消旧任务；解包成功且未经过 `bindDraft` 的 `restoreProjectJson` 取消旧任务并递增代次；解包失败不递增；打开草稿时先 `bindDraft` 再恢复，不取消两次；带模板打开草稿时，`bindDraft` 在提前返回前已记下防止重复取消的标记，紧接着的同步恢复不再取消、也不再递增代次；自动保存快照恢复不取消任务；导出仅标过期不自动重跑；上游重跑后下游依赖改指新任务 |
| **T23 任务中心 Widget 测试** | 桌面宽度与紧凑/移动宽度（含 ≥ 48 dp 触控目标） | 显示确定/不确定进度与各类等待原因；取消、重试、过期重跑、暂停全部/恢复全部、导出操作转发均可用；默认列表不含示例作业，演示模式显式标「示例」；不可用功能（ASR/AI/Web 端无执行器）标明原因 |

编码完成后同时重跑第一步撤销测试、第二步资源收纳与归档测试，以及 D1–D8 回归测试。

---

## 六、不在本步范围

- ASR、翻译、AI 分轨、AI 抠像/擦除/超分/降噪/跟踪/TTS/本地音乐生成的真实模型接入与下载。
- 字幕烧录（`captionBurnExecutionWired` 保持 `false`）、硬件编解码、预览与导出完全一致（PEC）、HDR 实屏。
- 把混音页 `data['mixer']` 离线参数接入节目声音导出（继续标明未接入）。
- 组 A 第四步 Agent 路由改造（只读查询、视觉轨静音独奏路由、粘贴、嵌套写回）。
- 全量测试（组 A 第 5 项、组 B 第 4 项继续保持**暂停**）。
- 云同步、云渲染、合入 `main`、修改 `apps/studio_demo/analysis_options.yaml` 或 `docs/plans/HANDOFF.md`。

---

## 七、本次请四方审核的决定

1. 第三步边界在 R7 4.6 之外增加 `SCHED/task_kind.dart`、`SCHED/background_job.dart` 和 `SCHED/task_center_view_model.dart`，改动范围以第四节表格为限。
2. 镜像用的用户导出有效权重为 110，只用于任务中心展示。用户导出优先靠 D7 队列状态实现：只有已排队或正在运行的用户导出挡住新的后台派生任务，包括 sourceProbe 和 smartPreRender。状态为 `paused` 的用户导出不阻挡，后台派生任务可以按原规则启动。暂停的导出恢复后回到 `queued`，重新挡住新的后台派生任务。用户发起的归档进入调度器，有效权重为 105。防饥饿改为：可运行任务等待满 120 秒后进入防饥饿档，该档排在尚未进入该档的任务之前，从而可以跨过优先级层级。仍在等待且可运行的用户导出和用户归档排在防饥饿档之前，后台派生任务不能越过它们。
3. 切换草稿的会话入口是 `WS.bindDraft`（`workbench_session.dart:4115`），由 `studio_desktop_shell_app.dart` 调用。旧工程任务的取消和代次递增放在 `bindDraft` 内，并且必须发生在 `prefabId != null` 时调用 `applyPrefab` 后的提前返回之前，只要 `boundDraftId` 已经换成新草稿。防止随后的同步 `restoreProjectJson` 再次取消的标记，也必须在这次提前返回之前记下，不能写在函数末尾。
4. 跨设备交接面板 `cross_device_project_handoff_panel.dart` 的 `_applyPendingUnpacked`（约 192 行）在解包成功后直接调用 `session.restoreProjectJson`，不调用 `bindDraft`。成功载入另一份工程内容时，同样取消或隔离旧工程任务并递增代次。这次取消和递增做在 `workbench_session.dart` 的 `restoreProjectJson` 内，不改交接面板。`restoreProjectJson` 返回 false 时不递增、不取消。
5. 打开草稿时，`studio_desktop_shell_app.dart` 先 `bindDraft`，再在同一次同步调用里 `restoreProjectJson`。`bindDraft` 记下这次打开已经取消过旧任务。只要 `boundDraftId` 已经换成新草稿，这个标记必须在 `prefabId != null` 调用 `applyPrefab` 后的提前返回之前记下，带模板和不带模板的打开都要记下。标记在当前同步调用结束后的微任务里清掉。因此紧接着的同步 `restoreProjectJson` 不再取消，也不再递增代次。如果这次打开没有恢复工程，标记也会在微任务里清掉，之后的解包载入仍会取消旧任务。
6. `professional_workbench_controller.dart` 通过 `restoreProjectJsonUndoable` 恢复自动保存快照。这是同一工程的快照恢复，不取消后台任务，也不递增代次。
7. 不改 `desktop_workbench_shell.dart`、`studio_desktop_shell_app.dart` 和 `cross_device_project_handoff_panel.dart`。若编码时发现还有别的载入路径，先停下来补充边界再审。
8. 编码前以 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 和 `packages/studio_media_cache/lib/timeline_filtergraph.dart` 核对第 3.2 节顺序。若现有合成顺序不同，以现有合成顺序为准并先报审，不改变画面效果。
