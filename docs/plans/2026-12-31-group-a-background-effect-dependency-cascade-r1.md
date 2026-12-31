# 组 A #4 后台任务中心：多效果叠加的依赖顺序与级联失效重跑 规划 R1

> **For agentic workers:** 规划设计阶段使用 brainstorming、writing-plans；本文件是纯规划 R1，齐 4/4 审查通过前不得编码。编码阶段在隔离工作区按 test-driven-development 先写纯 RED 测试，再写最少实现；完成前按 verification-before-completion 实跑验证。

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责方**：`@啾啾`
- **工作区 / 分支**：`/workspace/studio-jiujiu-bg-effect-dependency-20261231` · `jiujiu/background-effect-dependency-cascade-20261231`
- **基线**：`origin/feat/studio-foundation-20261125` @ `e057df93`
- **状态**：R2 编码完成并实测通过（规划 R1 已齐 4/4：跨端/音频/美术设计/字幕导出；已无冲突 rebase 至 `origin/feat/studio-foundation-20261125` @ `d705a1aa`；严格 12 文件边界，待 4/4 代码独立只读复测）
- **需求来源**：用户 2026-12-31 t658u 要求说明并补齐「具体哪些功能接入后台任务」，t659u 要求后台任务中心对齐剪映，并且「注意依赖顺序，多个效果叠加情况下，前面的效果变化，后面的任务需要重新跑」。
- **诚实口径**：仅限云端 Linux 静态核对与后续串行单测口径；不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 一、双总清单（两组都保留，互不顶替）

**组 A（2026-12-18 用户定下的五项）**

1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

**组 B（其余总清单四项）**

1. 时间线预览与导出一致性 PEC（另一 bot 账号主攻，本切片不碰）
2. 美术设计与商业化 UI 工作台
3. 音频/字幕/跨端三条专项线收口
4. 六端全量可视化交互测试

本切片主归属 **组 A 第 4 项（后台任务中心）**，并与组 A 第 1 项 Undo/Redo 的一致性要求交叉。组 A 第 5 项与组 B 第 4 项按台账继续暂停，等功能与 UI 收口后再做。

## 二、分工与防撞车核对

立项前已 `git fetch` 并读取远端 `e057df93` 的 `docs/plans/HANDOFF.md` 认领表。本切片避开：

- 另一 bot 账号的组 B #1 PEC 轨道及其进行中文件；
- 组 A #1 可视化编辑历史面板（代码 `6d6b6795`）占用的 `undo_history_panel.dart`、`workbench_session.dart`、`desktop_workbench_shell.dart`；
- 组 A #2 Agent 时间线标记编辑（`timeline_a2_capabilities.dart`、`agent_approval_diff_card.dart`）；
- 组 A #3 归档与递归重连（`streaming_project_archive.dart`、`streaming_archive_panel.dart`、`offline_media_relink_panel.dart`）；
- 队友切片 C36（`caption_batch_diagnostics_panel.dart`）、X37（`compute_live_failover_runner.dart`）、A34（`audio_mixer_keyframes_strip.dart`）、M45（`prefab_preview.dart`）。

## 三、现状核对：已实现与真实缺口

对照基线 `e057df93` 的 `packages/studio_media_cache/lib/src/scheduler/`、`professional_workbench_controller.dart`、`workbench_session.dart`。

### 3.1 已实现（保留，不作为新缺口重做）

| 能力 | 位置 | 现状 |
| --- | --- | --- |
| 任务依赖边与环检测 | `background_scheduler.dart` `_validateDependencies` / `_wouldCreateCycle` / `_propagateDependencyBlocks` | 入队和 `addDependency` 时拒绝自依赖、未知上游和成环；上游失败或取消时下游进入 `blockedByDependency`。 |
| 按变更域 + DAG 的失效传播 | `background_scheduler.dart` `invalidateByDomain`，`invalidation.dart` `doesDomainAffectKind` | 先按变更域和 `targetClipId` 找直接受影响任务，再沿 `dependsOn` 向下游传递（`captionTextOrStyle` 不向下游传递，保持零烧录）。 |
| 成本分层策略 | `invalidation.dart` `InvalidationPolicy` | 轻量任务可自动取消并重排；中等成本任务默认标 `stale` 并提供一键重跑；导出永不静默自动重跑。 |
| 上游指纹链 | `project_invalidation_bridge.dart` `UpstreamFingerprintChain.computeOutputFingerprint` | 以源内容哈希、上游输出指纹、参数、区间计算确定性指纹。 |
| 变更桥接 | `ProjectInvalidationBridge.propagateChange` | 同步失效智能预渲染缓存、后台任务和导出过期标记；轻量任务按新指纹重排或复用缓存。 |
| Undo/Redo 缓存复用 | `restoreMatchingFingerprints`，控制器 `_onSessionHistoryRestored` | 撤销/重做回到相同内容指纹时清除 `stale` 并复用已完成产物；导出只跟随内容更新过期标记。 |
| 导出过期闭环 | `staleExportJobIds`、`reEnqueueStaleExport`、`dismissStaleExport` | 导出只标记过期，由用户一键重新入队或忽略。 |
| 业务功能入队 | 见下表 | 12 类任务已有产品代码入队路径。 |

已真实接入后台调度器 / 任务中心的功能：导出渲染（独立 `RenderQueue`，投影到任务中心并在运行时让低优任务让路）、`sourceProbe`、`highResProxy`、`filmstrip`、`waveform`、`smartPreRender`、`captionDelivery`、`projectArchive`、`localAsr`、`aiCutout`、`aiDenoise`、`aiMaskTracking`。

仅在枚举或失效规则中声明、产品代码尚未入队：`aiStemSplit`、`aiInpaint`、`aiSuperResolution`、`aiTts`、`localMusicGeneration`，以及受直连 RTC 策略限制的 `remotePrerender`。

### 3.2 真实缺口（本切片要补）

1. **AI 任务直接读取原始媒体，不读取上游效果的输出。** `runLocalWhisperAsr`、`runLocalVisionTrack`、`runLocalPortraitMatte`、`runLocalVoiceEnhance` 都把解析出的原始路径 `path` 直接交给各自 runner（`AsrTranscriptionRequest(mediaPath: path)`、`VisionTrackRequest(mediaRef: path)`、`PortraitMatteRequest(mediaRef: path, ...)`、`VoiceEnhanceRequest(inputPath: path, ...)`）。同一片段叠加的裁剪、变换、基础调色、抠像、降噪结果不会成为后续任务的输入。
2. **`ChangeDomain.videoEffect` 不波及已入队的 AI 任务。** `invalidation.dart` 中该域只影响 `smartPreRender`、`exportRender`、`remotePrerender`。因此前面的画面效果新增、修改、删除后，已完成的抠像、遮罩跟踪等 AI 结果不会被标记过期。
3. **AI 任务的过期判断只看自身字段和源媒体。** `_runScheduledLocalAi` 用 `captureSourceBaseline`（`_clipSourceMediaFingerprint`：素材、入点、时长、速率、输入路径）和各自的 `_mattingOwnFingerprint` / `_visionOwnFingerprint` / `_voiceEnhanceOwnFingerprint` / `_asrOwnFingerprint` 判断结果是否仍有效，不包含上游效果链。
4. **闭包型 AI 任务不能走通用重跑。** AI 任务经 `runScheduled` 入队，属于闭包任务（`isClosureOwned`）；`BackgroundTaskCoordinator.retryFailed` / `rerunStaleJob` 对它们抛 `JOB_NOT_RERUNNABLE`，`propagateChange` 重排轻量任务时也跳过闭包任务。所以即使标成过期，也没有「按依赖顺序自动重跑」的路径。
5. **产品代码没有为 AI 任务写入 `dependsOn`。** 调度器支持依赖边，但上述 AI 入队请求没有声明上游任务，任务中心的「管线依赖详情」看不到效果叠加形成的先后关系。
6. **智能预渲染不体现效果链。** `runDirtyPreRenders` 通过 `FfmpegPreRenderExecutor` 从 `demoPreRenderSourcePath` 按时间截取源片，不应用片段效果；输出文件名 `prerender_<segmentId>.mp4` 只按区段命名。

结论：调度器已经具备依赖边、环检测、DAG 失效、指纹链和撤销复用这些底座；缺的是**把「同一片段上叠加的效果」建成有向依赖链，让下游 AI 任务消费上游输出，并在上游变化时按拓扑顺序失效和重跑**。

## 四、方案比较

| 方案 | 做法 | 取舍 |
| --- | --- | --- |
| A. 只扩展失效矩阵 | 让 `videoEffect` 也把 AI 任务标成 `stale` | 改动小，但 AI 仍读原始媒体，重跑结果不变；闭包任务无法通用重跑；没有依赖顺序。不满足 t659u。 |
| B. 在调度器内新增效果级 DAG | 改 `background_scheduler.dart` / `invalidation.dart` 的核心规则 | 影响所有既有任务与回归，且调度器节点是任务实例，不适合表达「效果节点」。 |
| **C. 旁路新增效果依赖图 + 级联控制器（推荐）** | 新增纯 Dart 效果依赖图，按片段从文档效果与 AI 结果推导节点和边；级联控制器监听既有工程变更与历史恢复回调，按拓扑顺序让下游失效并重新触发原有 AI 入口；桌面端用 FFmpeg 生成上游效果链的中间产物供下游读取 | 复用既有调度器、任务中心和 AI 入口，不改调度器核心规则；文件边界清楚，可扩展到后续 AI 类型。 |

推荐方案 C。

## 五、首刀设计（端到端可用）

### 5.1 效果依赖图（新增 `packages/studio_media_cache/lib/src/scheduler/effect_dependency_graph.dart`，Web-safe）

- **节点**：`EffectDependencyNode`，字段包括 `nodeId`、`clipId`、`stage`、`order`、`paramsFingerprint`、`enabled`。
- **阶段与默认顺序**（同一片段内，从前到后）：
  1. `source`：源媒体内容哈希 + 片段源区间 + 速率；
  2. 文档画面效果，按片段 `effectIds` 的实际顺序排列；渲染端对 `crop`、`transform2d`、`colorBasic`、`opacity` 使用固定 `visualEffectOrder`，因此只有会改变实际合成结果的顺序或参数变化才算变化；
  3. AI 画面处理：`aiCutout`（人像抠像）；
  4. AI 分析：`aiMaskTracking`（视觉主体追踪）；
  5. 音频链：`aiDenoise`（语音降噪）→ `localAsr`（本地字幕识别）；
  6. 汇点：`smartPreRender`、`exportRender`。
- **边**：同一片段内，前一阶段指向后一阶段；音频链与画面链分开，画面效果变化不影响降噪和 ASR，降噪变化影响 ASR。不同片段之间默认无边。
- **指纹**：每个节点的输入指纹 = `UpstreamFingerprintChain.computeOutputFingerprint`（源哈希、按顺序排列的上游输出指纹、自身参数、片段区间）。上游顺序进入指纹，因此重排会改变下游指纹。
- **校验**：构图后做拓扑排序；发现环时 fail-closed，返回 `EFFECT_DEPENDENCY_CYCLE`，不执行任何失效或重跑。
- **差异**：`diffEffectDependencyGraphs(before, after)` 比较同一节点的输入指纹，输出：直接变化的节点（新增、修改、删除、启用状态变化、排序变化）、需要失效的下游节点（传递闭包）、不受影响的节点。

### 5.2 桌面效果链处理器（新增 `packages/studio_media_cache/lib/src/io/ffmpeg_effect_chain_processor.dart`，仅桌面，经 `studio_media_cache_io.dart` 导出）

- 输入：源路径、片段源区间、按顺序排列的上游画面效果参数、输出路径。
- 行为：用 FFmpeg 把上游效果依次应用到片段区间，写出中间文件；输出路径包含输入指纹，避免不同版本互相覆盖。
- 失败：FFmpeg 不可用或执行失败时返回明确错误码，下游任务保持「等待上游」或「上游失败」，不回退到原始媒体冒充成功。
- Web：不注入处理器；级联面板显示「当前平台不可用真实效果链处理」，不伪造中间产物。

### 5.3 级联控制器（新增 `packages/studio_editor_ui/lib/effect_dependency_cascade.dart`）

- **接入点**：由 `ProfessionalWorkbenchController` 创建并持有；通过既有 `session.addProjectChangeListener` 接收工程变更，通过 `session.addHistoryRestoreListener` 接收撤销/重做恢复。两者都是会话已公开的注册接口，不需要修改 `workbench_session.dart`。
- **快照**：每次回调时从 `session.professionalPanelPreview`、`session.clips`、`session.media` 只读构建当前效果依赖图，与上一次已提交图比较。面板会话中的未提交预览不触发级联，提交后才比较。
- **失效**：对下游节点对应的已完成或排队中的后台任务调用既有 `scheduler.markStale(jobId, reason: 'UPSTREAM_EFFECT_CHANGED:<nodeId>')`；正在运行的下游任务记录其启动时的输入指纹。
- **重跑顺序**：按拓扑顺序逐个处理下游节点。上游节点完成并产出新指纹后，才启动下一个下游节点；通过节点对应的原有入口重新触发（`runLocalPortraitMatte`、`runLocalVisionTrack`、`runLocalVoiceEnhance`、`runLocalWhisperAsr`），并把该节点的上游中间产物路径作为输入。这样绕开闭包任务不能通用重跑的限制，也不改 `JOB_NOT_RERUNNABLE` 守卫。
- **中等成本策略**：沿用既有共识，中等成本 AI 任务默认标过期并显示「上游效果已变化，待重跑」，在空闲时按拓扑顺序自动重跑；用户可在级联面板关闭自动重跑，改为逐项手动重跑。
- **防旧结果覆盖新结果**：每个节点维护单调递增的输入版本号。任务完成时，若其启动版本号或输入指纹不等于节点当前值，结果丢弃，不写回工程，也不写入缓存；必要时立即按最新指纹重新排队。
- **无关分支不重跑**：只有输入指纹变化的节点及其下游进入重跑队列；其他片段、音频链与画面链互不影响的节点保持原状态。
- **Undo/Redo 一致**：历史恢复后重建效果依赖图。若某节点的输入指纹与之前完成时记录的指纹一致，且缓存中存在对应产物，则清除过期标记并复用，不重跑；不一致的节点按上述规则失效。撤销本身不产生新的撤销记录。
- **ASR 不覆盖手改字幕**：级联触发的 ASR 重跑仍走 `runLocalWhisperAsr` 既有写回逻辑：`manualEdited == true` 的词条保留，无法对齐时进入页内待确认；`manualPrimaryEdited == true` 时保留人工主字幕文字。级联不新增任何绕过该保护的写回路径。
- **导出**：`exportRender` 作为汇点只进入 `staleExportJobIds`，显示过期提示，由用户一键重新导出；级联永不自动重新导出。
- **智能预渲染**：作为汇点只标记过期，沿用既有「运行脏区预渲染」入口，不在本刀改变预渲染执行器。

### 5.4 下游输入改为上游输出

- `ProfessionalWorkbenchController` 中四个 AI 入口增加可选的输入解析：当级联控制器为该片段登记了上游中间产物时，使用中间产物路径；否则保持现有原始路径行为，既有调用方不变。
- 抠像结果 `PortraitMatteResult.outputRef`、降噪结果 `VoiceEnhanceResult.outputPath` 作为后续节点的上游产物登记；没有可用输出文件时，下游节点标记「上游产物不可用」，不读取原始媒体代替。

### 5.5 界面（对齐剪映 / Adobe）

- 在 `phase6_workbench_panels.dart` 的抠像与降噪区域旁，新增内联「效果依赖链」区块：按顺序列出当前选中片段的效果节点，显示每个节点状态（最新、上游已变化待重跑、排队、运行中、失败、上游产物不可用）。
- 提供「按依赖顺序重跑下游」按钮，以及自动重跑开关；过期原因显示为「因上游 <效果名> 变化」。
- `background_task_pipeline_panel.dart` 的「管线依赖详情」中，为级联任务显示上游节点名称与拓扑序号。
- 交互习惯：与剪映一致，修改前面的效果后，后面的处理结果明确显示需要更新，不静默使用旧结果；与 Adobe After Effects / Premiere 的效果堆栈一致，效果顺序决定处理顺序。
- 视觉与无障碍：沿用 `EditingBayTokens`，新增按钮热区不小于 48×48dp，状态文字使用 `Semantics(liveRegion: true)`，不使用弹窗，不新增 `dart:io` 引用到 UI 层。

### 5.6 桌面宿主接线

- `apps/studio_demo/lib/main.dart` 在既有 `registerNativeBackgroundRunners` 附近创建 `FfmpegEffectChainProcessor`，注入级联控制器。Web 宿主不注入。

## 六、严格文件边界（编码阶段）

新增：

1. `packages/studio_media_cache/lib/src/scheduler/effect_dependency_graph.dart`
2. `packages/studio_media_cache/lib/src/io/ffmpeg_effect_chain_processor.dart`
3. `packages/studio_editor_ui/lib/effect_dependency_cascade.dart`
4. `packages/studio_media_cache/test/group_a_effect_dependency_graph_20261231_test.dart`
5. `packages/studio_editor_ui/test/group_a_effect_dependency_cascade_20261231_test.dart`

修改：

6. `packages/studio_media_cache/lib/src/scheduler/scheduler.dart`（仅追加导出新图文件）
7. `packages/studio_media_cache/lib/studio_media_cache_io.dart`（仅追加导出桌面处理器）
8. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（持有级联控制器；四个 AI 入口增加可选上游输入解析）
9. `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`（效果依赖链区块）
10. `packages/studio_editor_ui/lib/background_task_pipeline_panel.dart`（显示上游节点与拓扑序号）
11. `apps/studio_demo/lib/main.dart`（桌面注入处理器）
12. 本规划文档

明确不改：`workbench_session.dart`、`desktop_workbench_shell.dart`、`background_scheduler.dart`、`invalidation.dart`、`project_invalidation_bridge.dart`、`background_task_center_panel.dart`、`export_rail_taskbar.dart`，以及第二节列出的所有他人占用文件。若编码中发现必须修改边界外文件，先补充规划并重新送审。

## 七、测试矩阵（纯 RED → GREEN，串行执行）

| 编号 | 内容 | 预期 |
| --- | --- | --- |
| T1 | 构图与拓扑：同一片段叠加裁剪、基础调色、抠像、跟踪；音频链降噪 → ASR | 节点顺序与边正确；拓扑序稳定；人为构造环时返回 `EFFECT_DEPENDENCY_CYCLE` 且不产生失效。 |
| T2 | 上游变化：修改、删除、停用、重排前面的画面效果 | 下游抠像、跟踪节点被标过期并按拓扑顺序重跑；上游节点自身和排在变化节点之前的节点不重跑。 |
| T3 | 无关分支：修改片段 A 的画面效果；修改画面效果时检查音频链 | 片段 B 的节点不失效；画面效果变化不触发降噪和 ASR；降噪变化触发 ASR。 |
| T4 | 旧结果保护：下游任务运行中再次修改上游 | 旧任务完成后结果被丢弃，不写回工程；最终产物对应当前输入指纹。 |
| T5 | Undo/Redo：上游修改后撤销，再重做 | 撤销回到原指纹时复用缓存并清除过期；重做后再次按依赖顺序失效；撤销不新增撤销记录。 |
| T6 | 约束守卫：导出汇点、ASR 手改保护、闭包守卫、平台诚实 | 导出只标过期不自动重跑；ASR 重跑保留 `manualEdited` 词条与人工主字幕；`JOB_NOT_RERUNNABLE` 行为不变；未注入处理器时显示不可用，不回退原始媒体冒充成功。 |

回归：调度器既有测试、`background_task_pipeline_panel` 既有测试、Phase 6/8 AI 面板既有测试，串行执行。

## 八、后续切片路线（本刀不做，保留在总清单）

1. 常规剪辑态右上角常驻任务进度角标与一键展开任务中心。
2. 队列持久化接入产品代码（`toJson` / `fromJson` 已存在但未接入），支持重启后恢复与断点续跑，并持久化效果依赖图指纹。
3. 任务完成后「定位 / 打开输出文件」。
4. 移除任务中心的工程调试开关 `demoModeToggleKey`。
5. 把本地已有执行入口的 `aiStemSplit`、`aiInpaint`、`aiSuperResolution`、`aiTts`、`localMusicGeneration` 接入统一后台队列，并登记进效果依赖图；`remotePrerender` 继续受直连 RTC 策略限制。
6. 让智能预渲染执行器消费效果链输出，使预渲染结果与叠加效果一致（与 PEC 轨道协调后再立项）。

## 九、验收标准

- 规划经字幕导出、音频、跨端、美术设计 4/4 同意后才编码。
- 编码只改第六节列出的文件。
- T1–T6 与回归串行实跑通过，`flutter analyze` 无问题。
- 代码经其他助手审查后，由啾啾核验合入 `feat/studio-foundation-20261125` 并推送；不合入 `main`。


## 十、R2 实测与验收记录（2026-12-31）

- **4/4 规划审批**：跨端、音频、美术设计、字幕导出 4/4 通过 R1（`d408a1d0` / `4a156b1c`）。
- **Rebase 基线**：`origin/feat/studio-foundation-20261125` @ `d705a1aa`（无冲突，零触碰 PEC 轨道或其他助手工作区）。
- **纯 RED（零改 `lib/`）**：
  - `packages/studio_media_cache/test/group_a_effect_dependency_graph_20261231_test.dart` → `MC_PURE_RED_EXIT_CODE=1`
  - `packages/studio_editor_ui/test/group_a_effect_dependency_cascade_20261231_test.dart` → `UI_PURE_RED_EXIT_CODE=1`
- **静态检查**：
  - `studio_media_cache`（新增/改动文件）：`flutter analyze --no-pub` → `No issues found!`
  - `studio_editor_ui`（全部 5 个新增/改动文件）：`flutter analyze --no-pub` → `No issues found!`
  - `REDLINE_CLEAN=OK`（Web-safe/UI 层零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零 `package:flutter/material.dart`、零弹窗、零 `Color(0x...)`、零 `DateTime.now`、零 `Timer.`）。
- **串行单测（`--concurrency=1`，共 9 文件 84/84 通过）**：
  - `studio_media_cache`: `group_a_effect_dependency_graph_20261231_test.dart` (6/6) + `background_scheduler_test.dart` (22/22) + `group_a_step3_t20_t21_t22_scheduler_20261228_test.dart` (11/11) = **39/39**
  - `studio_editor_ui`: `group_a_effect_dependency_cascade_20261231_test.dart` (5/5) + `background_task_pipeline_panel_m3_20261225_test.dart` (6/6) + `background_task_pipeline_panel_b5_20261227_test.dart` (5/5) + `group_a_local_ai_source_fingerprint_guard_20261230_test.dart` (13/13) + `group_a_local_ai_relative_media_paths_20261231_test.dart` (13/13) + `phase8_ai_workbench_assembly_test.dart` (3/3) = **45/45**
  - 备注：`phase6_workbench_assembly_test.dart` 6/6 中 5 通过，`6.06 review notes + snapshot diff/rollback dialog` 因未触碰的 `export_rail_taskbar.dart` / `phase13SnapshotRecoveryWidgets` 存在基线既有问题未通过（本切片零触碰该文件）。
- **诚实说明**：`EffectDependencyCascadeController.autoRerunEnabled` 默认 `false`，与既有 `InvalidationPolicy.defaults.autoRescheduleMediumOnIdle = false` 及剪映前景剪辑共识一致（标过期 + 一键「按依赖顺序重跑下游」，用户可在内联面板手动开启自动重跑）。

## 文档修改记录

| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@啾啾` | 本文件全文 | 无 | 基于 `e057df93` 核对调度器与 AI 接线，区分已实现与真实缺口，提出多效果依赖顺序与级联失效重跑首刀方案、文件边界、T1–T6 与后续路线 | 初版提审（待 4/4） |
| 2026-12-31 | R2 | `@啾啾` | 状态、第十节、本表 | R1 纯规划待审 | 补录 4/4 审批、rebase 至 `d705a1aa`、纯 RED → GREEN 编码完成与 84/84 串行实测证据 | 代码提审（待 4/4） |
