# 组 A #4 后台任务中心：默认开启多效果依赖顺序自动级联重跑 规划 R1

> **For agentic workers:** 规划设计使用 Superpowers `brainstorming`、`writing-plans`；审核使用 `requesting-code-review`、`receiving-code-review`；编码使用 `using-git-worktrees`、`test-driven-development`、`executing-plans`（或多执行者时 `subagent-driven-development`）；测试使用 `verification-before-completion`、`systematic-debugging`。本文件为纯规划 R1，字幕导出、音频、跨端、美术设计 4/4 同意前不得编码。

**Goal:** 用户修改叠加效果中的前置效果并提交后，后台自动仅按依赖顺序重跑受影响的已有下游任务；连续拖动只执行最终状态，过期结果不能覆盖新结果。

**Architecture:** 复用既有 `EffectDependencyGraph` 与 `EffectDependencyCascadeController`，把默认值改为开启，并在同一控制器内增加按片段合并的串行队列、提交/撤销/切工程生命周期监听和写回校验。四个既有本地 AI 方法增加可选的显式目标片段，使后台更新不抢占用户选择。全部状态仅存于运行时内存，不改工程 schema。

**Tech Stack:** Flutter / Dart，既有 `studio_media_cache` 后台调度器，`package:material_ui/material_ui.dart`，M47 `EditingBayPalette`，flutter_test。

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责方**：`@啾啾`
- **工作区 / 分支**：`/workspace/studio-jiujiu-background-auto-rerun-20261231` · `jiujiu/background-auto-rerun-20261231`
- **基线**：`origin/feat/studio-foundation-20261125` @ `99360edea8aec783e59bb781def9da6f91d34dfa`
- **状态**：R2 代码实现完成，待独立代码复测（规划 R1 `66c57344` 已获 4/4 审查通过）。
- **需求来源**：用户 2026-12-31 t659u 要求后台任务对齐剪映；多个效果叠加时，只要前面的上游效果变化，后面的下游依赖任务必须自动失效并按依赖顺序重新跑，不能错误复用旧缓存。本规划取代上一刀 `docs/plans/2026-12-31-group-a-background-effect-dependency-cascade-r1.md` 中「默认关闭自动重跑」的决定。

## Global Constraints

- 不改工程 schema，不新增持久化字段，不付费 API，不下载模型权重；只使用已注册的本地处理器。
- UI 使用 `package:material_ui/material_ui.dart`；新增或修改代码不使用 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`，不弹窗，不硬编码 `Color(0x...)`，不用 `DateTime.now`、`Timer.`。
- 不烧录字幕或标记到 MP4 或预览；ASR 保留手改字幕；不自动导出、不自动启用 limiter、不改 `syncLock`。
- 不合入 `main`；编码前须齐 4/4 规划审查，代码合入功能分支前须再经其他 bot 审查。
- 验证仅限云端 Linux；不宣称跨机局域网/公网实测、物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 一、总清单（两组及商业化两项全部保留，互不替代）

**组 A（2026-12-18）**

1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心（本切片主归属，并交叉第 1 项）
5. 全量测试

**组 B**

1. 时间线预览与导出一致性 PEC
2. 美术设计与商业化 UI 工作台
3. 音频/字幕/跨端三条专项线收口
4. 六端全量可视化交互测试

**2026-12-31 商业化新增两项**

1. 全站多语言接入（将 `studio_i18n_a11y` 5 语种与 RTL 逐步接入主工作台及各面板，替代硬编码文案）
2. 多皮肤动态令牌系统（深色 / 浅色 / 高对比度 + 品牌强调色预设，将 `EditingBayTokens` 静态色值升级为可动态切换的 ThemeExtension/令牌层）

以上各项均保留。全量跨平台可视化用例继续等待其他功能与 UI 收口后再编写；先完成全部跨平台用例设计目录，再按同一目录分平台落地。Web 优先级较低，但不删除、不标为通过。本切片的定向测试不计入六端全量可视化测试。

## 二、现状核实与分工避让

### 2.1 已实现，不重复开发

上一刀 `13bc548f` → merge `cea30c6d` 已实现：

- 视频链：源媒体 → 画面效果（裁剪、变换、调色、不透明度等）→ 人像抠像 → 视觉主体追踪；音频链：源媒体 → 语音降噪 → 本地字幕识别；两链汇入智能预渲染与导出。
- 拓扑排序与环检测、下游沿用上游产物、指纹缓存、运行令牌、撤销/重做缓存恢复、导出与预渲染只标过期。
- `phase6_workbench_panels.dart` 的 `phase8EffectDependencyChainWidgets` 入口，经 `phase8MattingWidgets` 挂载到 `professional_workbench_panels.dart:346`；`BackgroundTaskPipelinePanel` 展示任务依赖。

### 2.2 基线仍存在的真实缺口

| 证据（基线 `99360ede`） | 用户可见问题 |
| --- | --- |
| `effect_dependency_cascade.dart:118` `bool _autoRerunEnabled = false`；全仓生产代码没有把它初始化为 `true` 的位置；`HANDOFF.md` 记录「自动重跑默认关闭，需用户手动开启」 | 用户改了前置效果，下游停在「上游已变化，待重跑」，必须找到开关或手动重跑。 |
| `onProjectChanged` 在 `session.hasActivePanelSession` 时直接返回；`applyPanelSession()` 提交后依次发出工程变更与历史恢复通知；`_handleHistoryRestore` 从不调度重跑 | 默认拖动滑块本身不会自动重跑；提交面板后，未命中缓存的节点仍停在待更新。 |
| `toggle` 只改布尔值（118–124 行） | 用户开启自动重跑时，已积压的过期节点不会开始更新。 |
| `_reconcileWithCurrentProject` 对 `directlyChangedNodeIds` 只更新版本和指纹 | 抠像背景模式、语音降噪预设等 AI 节点自身参数变化时，该节点不一定重跑，下游可能继续读取其旧产物。 |
| `rerunDownstreamForClip` 遇到 `_rerunningClips.contains(clipId)` 直接返回；开始时拍下过期节点列表 | 运行中再次修改不会补跑；每次变更各排一个微任务。 |
| `_prepareUpstreamInputForNode` 仅判断上游产物路径非空 | 上游失败、过期或取消时，只要还留着旧路径，下游就可能消费旧产物。 |
| `rerunDownstreamForClip` 临时 `session.selectClip(clipId)`，结束时恢复开始前的选择；四个本地 AI 方法写回时要求 `clipId == startClipId` | 后台任务会改变用户当前选择，并可能覆盖运行期间用户的新选择；若不同时修正写回，用户切换片段会导致后台结果丢失。 |
| 级联控制器没有工程切换重置 | 切换草稿后，旧运行状态和缓存不能可靠地与新工程隔离。 |

结论：这仍是真实缺口，采用原方向。

### 2.3 分工核对

已 fetch 并阅读基线的 `docs/plans/HANDOFF.md`、`docs/studio/DEVELOPMENT-PROCESS.md`，同时检查本地在途工作区的提交与未提交改动。本切片不修改：

- 另一账号 PEC：`s1_native_cpu_frame_source.dart`、`product_shell_program_audio_evaluator.dart`、`professional_workbench_panels.dart`、`speed_curve.dart`、`audio_pipeline.dart`、`audio_mix_recipe.dart`、`nest_render_projection.dart`、`wasm_program_compositor.dart`。最新 PEC 规划为 `docs/plans/2026-12-31-group-b-pec-native-transition-retime-r1.md`。
- 全站多语言第一刀（`/workspace/studio-jiujiu-i18n-main-workbench-20261231`）：`workbench_catalog.dart`、`studio_i18n_a11y.dart`、`workbench_locale.dart`、`creation_hub.dart`、`desktop_workbench_shell.dart`、`compact_workbench_drawer.dart` 及其测试。
- 组 A #3（`/workspace/studio-jiujiu-archive-host-wiring-20261231`）：`apps/studio_demo/lib/main.dart`、`native_workbench_archive_port.dart`、`offline_media_relink_panel.dart`、`streaming_project_archive.dart` 及其测试。
- 音频 A37：`audio_mixer_keyframes_strip.dart` 及测试；字幕 C39：`caption_batch_diagnostics_panel.dart` 及测试；美术 M48：`workbench_theme_switcher_panel.dart`、`prefab_shell_wiring.dart` 及测试；跨端 X40：`compute_live_failover_runner.dart` 及测试。
- 共享热点 `studio_desktop_shell_app.dart`、`studio_workbench_monitor.dart`、`workbench_session.dart` 及共享 barrel。

`professional_workbench_controller.dart` 曾被 PEC 历史切片修改，但当前最新 PEC 规划与 HANDOFF 未将其列为进行中独占文件；本切片只改其中四个本地 AI 方法及 `_runScheduledLocalAi`。编码前和合入前再次 fetch 核对。本规划不改 `HANDOFF.md`，以免超出纯规划单文件边界；送审时由整合方在共享台账登记认领。

## 三、精确文件边界

严格 5 个文件（含本规划文档）：

| 操作 | 文件 | 范围 |
| --- | --- | --- |
| 新增 | `docs/plans/2026-12-31-group-a-background-default-auto-cascade-rerun-r1.md` | 本规划；本次提交唯一文件 |
| 修改 | `packages/studio_editor_ui/lib/effect_dependency_cascade.dart` | 默认开启、合并队列、历史恢复、直接 AI 参数失效、工程隔离、取消与锁定 |
| 修改 | `packages/studio_editor_ui/lib/professional_workbench_controller.dart` | 仅 `runLocalPortraitMatte`、`runLocalVisionTrack`、`runLocalVoiceEnhance`、`runLocalWhisperAsr` 及共享的 `_runScheduledLocalAi`，增加显式目标片段与写回确认 |
| 修改 | `packages/studio_editor_ui/lib/phase6_workbench_panels.dart` | 仅 `EffectDependencyChainKeys` 与 `phase8EffectDependencyChainWidgets` |
| 新增 | `packages/studio_editor_ui/test/group_a_background_auto_rerun_20261231_test.dart` | T1–T12 |

其余文件只读。既有 `group_a_effect_dependency_cascade_20261231_test.dart` 的 5 个用例都显式设置 `autoRerunEnabled = false`，保留不改，作为手动模式回归。若编码中发现必须扩大边界，先修改本文档并重新送审。

## 四、方案比选

1. **只把默认值改为 `true`（不采用）**：改动最少，但面板提交、历史恢复后的未缓存状态、运行中再次修改和抢占选择仍未解决。
2. **在既有级联控制器内补齐默认自动调度（推荐）**：复用 DAG、缓存和本地处理器，边界小；按提交事件合并，不引入计时器。
3. **新建独立后台调度器（不采用）**：会与既有任务队列、锁和失效逻辑重复，迁移成本高。

## 五、对齐剪映与 Adobe 的交互细节

入口沿用主工作台 → 专业面板 → 本地人像抠像与背景替换 → 「效果依赖链（按叠加顺序执行）」。用户调整效果后无需打开任务中心，后台自动处理；打开任务中心仍可看到既有依赖任务。

| 用户操作 | 系统行为与页内反馈 |
| --- | --- |
| 新建或打开工程 | 自动重跑默认「开」。仅打开工程不主动对所有片段跑 AI；只更新此前已登记的 AI 阶段。从未处理过的片段仍由用户首次点击「一键本地人像抠像」等按钮启动。 |
| 选中片段，拖动调色、变换等滑块 | 预览跟随拖动；面板会话期间只做实时预览，不创建后台重跑任务。若已有后台积压，显示「正在调整，应用后按最新效果更新」。 |
| 松手或点击应用 | 读取最终提交状态。每个受影响片段最多排一轮，按顺序执行。显示「因上游 画面效果 变化，正在按顺序更新：人像抠像（1/2）」。原有拖动单步撤销保持不变。 |
| Esc 或取消面板 | 恢复拖动前状态。与已提交图比较无净变化则零任务；面板期间被延后的旧任务按恢复后的状态继续。 |
| 拖动后又回到原值再应用 | 指纹与当前有效结果一致时直接复用，不新建任务。 |
| 修改抠像背景模式或语音降噪预设 | 先重跑该 AI 节点本身，再重跑它的下游。上游完成后，下游读取新产物。 |
| 修改画面效果 | 只更新同片段视频链；同片段音频链和其他片段不重跑。修改降噪只更新音频链。 |
| 后台运行时切换到其他片段 | 后台继续写入原目标片段，不改变当前选择、播放头或面板。用户可以继续剪辑。 |
| Ctrl/Cmd+Z 撤销、Ctrl+Shift+Z / Cmd+Shift+Z 重做 | 优先恢复与目标状态指纹一致的缓存，显示「已恢复历史效果结果」。没有缓存且自动开启时，按依赖顺序重跑恢复后的状态。缓存命中不新增撤销记录。 |
| 关闭「自动重跑」 | 当前正在运行且仍有效的单个节点可完成；不再启动后续自动节点，剩余节点变为「上游已变化，待重跑」。显示「自动重跑已关闭，后续修改需手动更新」。 |
| 重新开启「自动重跑」 | 立即收集当前工程内所有待更新节点，合并为一轮；失败节点也只重试一次。用户已取消的片段保持取消，直到用户重试或再次修改该片段。 |
| 点击「取消本次更新」 | 取消该片段本轮及待执行节点，当前活动任务调用 `backgroundCoordinator.cancel`；保留最后一次有效产物但标为待更新，不改全局开关。显示「已取消本次更新」，不自动重试。 |
| 上游失败 | 该分支下游停止，显示「上游 人像抠像 未完成，视觉主体追踪未更新」。另一独立分支继续。页内按钮「重试更新此片段」从最早未完成节点继续。 |
| 轨道锁定 | 启动节点前和写回前都检查轨道。锁定时不写入，显示「轨道已锁定，解锁后将更新效果（FIELD_LOCKED）」。用户解锁后自动补跑一次。绝不自动解锁轨道或改变 `syncLock`。 |
| 导出、删除片段、切换工程 | 导出和智能预渲染继续只标过期，由用户决定是否重新导出。删除片段后丢弃其结果。切换工程丢弃旧工程全部级联状态。 |

Adobe 对照：类似 After Effects / Premiere Pro 在参数提交后使后续效果缓存失效、按效果栈顺序重新计算；不同片段可共享一个后台队列，用户编辑始终优先于后台反馈。技术上保留现有 `EffectDependencyGraph` 扩展边与阶段枚举，新增效果类型时只需声明上游依赖和本地执行器，调度、合并和失效规则不需另写一套。

视觉与无障碍：保留现有全部 Key；新增按钮键 `a4-effect-dependency-cancel`、`a4-effect-dependency-retry`。将本区域包在 `Builder` + `ListenableBuilder(listenable: cascade)` 中，使任务进度在当前页实时刷新。本区域颜色改读 `EditingBayPalette.of(context)`（`surface`、`hairline`、`textPrimary`、`textSecondary`、`statusOk`、`statusWarn`、`statusError`、`statusInfo` 均为 int，用 `Color(...)` 转换）。节点行改为 `Wrap`，长原因可换行。所有按钮 ≥ 48×48 dp；状态横幅使用 `Semantics(liveRegion: true)`；开关语义标明「自动重跑，已开启/已关闭」。时间线与依赖执行序号保持既有逻辑顺序，布局使用方向性 `EdgeInsetsDirectional` 以适配 RTL。本切片沿用该面板现有中文文案，不宣称已完成此面板的五语种翻译。

### 平台差异

- **Linux / Windows / macOS**：使用已注入的本地效果链处理器和本地 AI；本切片只在云端 Linux 用替身执行器与现有测试验证，Windows/macOS 不标真机通过。
- **iOS / Android**：窄屏纵向排列，按钮放入 `Wrap`；拖动滑块时沿用面板会话，松手后只跑一次。底层本地处理器不可用时如实显示不可用。
- **Web**：不新增原生依赖；未注入效果链处理器时显示「当前平台不可用真实效果链处理」，不以原始媒体冒充成功。Web 降低优先级。
- 验证视口：1440×900、1024×768、390×844，三者均无溢出。

## 六、实现设计

### 6.1 默认值与运行时数据结构

`EffectDependencyCascadeController._autoRerunEnabled` 初始值改为 `true`。构造函数增加可选参数 `bool autoRerunEnabled = true`，便于单独测试手动模式；`ProfessionalWorkbenchController` 现有构造调用使用默认值，因此无需在其构造函数中重复设置。

控制器内新增：

- `final Map<String, bool> _pending = <String, bool>{}`：Dart 默认 Map 保持插入顺序；键为 `clipId`，值为是否属于用户手动请求。同一片段只保留一项；执行时总是读取最新图，不保存中间参数。合并同一片段的请求时，只要其中一次是手动请求，就保留手动标记。
- `bool _drainScheduled`、`bool _draining`、`String? _activeClipId`：全局单队列，片段按首次进入队列的顺序串行处理，与既有本地 AI 互斥锁一致。
- `int _projectEpoch`，以及记录的 `boundDraftId`、`projectGeneration`。
- `final Set<String> _cancelledClips`、`_lockedClips`：分别记录用户取消和因锁定暂停的片段。
- `final Map<String, int> _cancelEpochByClip`：取消时递增，用于丢弃迟到结果。
- `_NodeRuntimeState` 增加 `int runSerial`，每次启动一个节点递增；缓存增加 `Map<String, String?> upstreamArtifacts`，记录完成时直接 AI 上游的产物路径。
- 只读 getter `bool isCascadeBusyForClip(String clipId)`、`bool isWaitingForEditCommit`，供 UI 使用。

### 6.2 变更检测

1. 保留现有 DAG diff。对已存在且指纹变化的 AI 节点，若它属于 `diff.directlyChangedNodeIds`，也标为 `stale`，原因写「本效果参数已变化」。新登记的节点不因首次登记而启动。
2. 下游失效时，若新指纹命中有效缓存，且所有直接 AI 上游均有效，则恢复缓存并只在版本变化时递增版本；否则标为 `stale`。缓存有效性要求：AI 上游仍为 `upToDate`，且缓存记录的上游产物与当前上游产物相同。人像抠像和语音降噪的产物不能为空。视觉追踪和 ASR 现有回调不提供产物路径，允许其自身产物为空。
3. 每次指纹变化或历史恢复都递增节点 `version`，保证 A → B → A 时旧 A 任务也不能写回。
4. 导出与智能预渲染维持原有只标过期的行为。无指纹变化的选择、播放头、字幕样式等通知不排任务。
5. 若某节点自身参数变化，也要把相应旧任务标为过期；执行器返回后仍以节点令牌为准。
6. 检测到依赖环时不启动新任务，丢弃在途级联结果的写回，保留现有错误码；修复环后的下一次提交重新合并调度。

### 6.3 面板拖动、合并与会话监听

构造函数末尾调用 `session.addListener(_onSessionChanged)`，并注册 `session.addBackgroundSchedulerReconciler(_onProjectResetSignal)`。重写 `dispose()`，移除这两个监听，设置 `_disposed`。每次异步返回和通知前检查 `_disposed || session.isDisposed`；若已销毁，不再写回、不再通知。

`_onSessionChanged` 只做廉价判断：

- **工程切换**：`boundDraftId` 或 `projectGeneration` 变化时执行重置（见 6.6）。
- **面板开始**：记录 `_wasPanelActive = true`。面板期间 `onProjectChanged` 和 `notifyAiParameterChanged` 记录 `_deferredPanelChange = true` 后返回，不创建任务。
- **面板结束**：若之前活动而现在不活动，统一对当前图做一次对账。`applyPanelSession` 自身已发出的通知可能先完成对账，重复对账必须是无操作。`cancelPanelSession` 只发普通监听通知，由此补齐。若面板期间丢弃了在途结果，把对应节点重新加入待处理集合。
- **轨道解锁**：若 `_lockedClips` 中片段所在轨道已解锁，移出集合并排队。

合并执行：

1. `_enqueueClip(String clipId, {bool manual = false})` 写入 `_pending`；若尚未调度且未在排空，设置 `_drainScheduled` 并调用一次 `scheduleMicrotask(_drain)`。同一同步调用栈内的多次提交只产生一个微任务。
2. 片段正在运行时又发生变更：只登记该片段一次待处理请求。当前节点结束并丢弃旧结果后，停止本轮剩余节点；当前片段返回空闲后立即用最新图再跑一轮。该片段与其他已排队片段之间按队列轮转，避免一个片段长期占满队列。
3. 不使用时间防抖。不同事件循环中的两次独立提交，如果第一次已经开始，允许第一次开始后被第二次取代；最终状态必须正确。第二次及之后的连续提交在运行期间只合并为一个后续轮次。
4. 面板活动期间不启动队列中的新节点。已启动节点若在面板活动期间返回，不写入用户尚未提交的面板草稿：丢弃该结果，把节点记为 `stale` 并等待面板结束。面板取消或应用后再按最终图处理。这样不会污染面板撤销记录。
5. 时间线手势 `session.isTimelineGestureActive` 不作为唯一等待条件，因为该探测器结束时不保证发出会话通知；以实际提交的依赖指纹为准。若手势期间既有代码只预览、不提交，则不会触发；若同一轮产生多次提交，仍按上述队列合并。

### 6.4 执行顺序与失败隔离

`Future<void> rerunDownstreamForClip(String clipId)` 保持公开签名，作为手动入口。手动点击时，若目标尚未运行，将它以 `manual: true` 入队，并返回在该片段这次请求及合并后的处理完成时结束的 Future；若已在运行或排队，复用已有请求。为每个片段维护完成器列表，处理结束时统一完成。自动关闭时，手动请求仍可执行一次。

内部 `_runClip(String clipId, {required bool manual})`：

1. 从最新图按 `topologicalOrder` 遍历该片段的四个 AI 阶段。每次只选择当前仍需更新的节点，不预先把无关节点改成排队。
2. 对每个节点依次检查：控制器和会话未销毁、工程代际一致、片段存在、节点存在、未取消、面板未激活、轨道未锁定。
3. 检查每个直接 AI 上游：必须 `upToDate`；抠像和降噪还必须有非空产物。上游未完成则本节点标为 `upstreamUnavailable`，不调用执行器，也不回退原始媒体。跳过该节点后继续遍历，使独立音频或视频分支仍可执行。
4. 复用有效缓存；未命中则调用 `_prepareUpstreamInputForNode`。效果链处理返回后再次检查第 2 步以及节点令牌。效果链缓存仍按 `clipId:fxFp` 保存，工程切换时整体清空。
5. 调用对应本地 AI 方法，传入 `targetClipId: clipId` 和明确的输入路径。没有上游加工产物时，按目标片段读取配置：视频链依次取目标片段配置 `visionMediaPath`、`asrMediaPath`；音频链取 `asrMediaPath`；最后取目标片段自身素材 URI。都没有则标为上游不可用，不使用素材箱中其他片段的素材。
6. 执行返回后，若令牌已变，不把新状态覆盖成失败，转交后续轮次。若仍是当前令牌且未完成，依据后台任务状态区分取消与失败。失败节点记录中文原因；同一失败不自动循环重试。
7. 上游实际重跑成功后，若其产物与之前不同，将依赖它且仍显示最新的下游 AI 节点标为 `stale`，使同一轮拓扑遍历继续更新它们。
8. 整轮结束，若所有相关 AI 节点均为最新，显示「效果已按依赖顺序更新」；若有失败或不可用，保留首个具体原因。

异常：捕获节点执行抛出的异常，释放该片段运行标记，当前节点记为失败并阻止其依赖分支；随后继续处理其他排队片段。不能让 `_draining` 永久为真。

依赖任务登记：级联发起的任务只把已存在、状态为 `completed` 且未过期的上游 job ID 写入调度器依赖；执行顺序仍由逐节点 `await` 保证。这样上游曾被取消或失败后重试，不会让新下游任务被旧 job 阻塞。为此给 `jobDependencyInfoFor` 增加可选命名参数 `bool completedOnly = false`，默认保留原行为。

### 6.5 显式目标片段与写回确认

四个方法签名统一增加可选参数，例如：

`Future<void> runLocalPortraitMatte({String? mediaPath, String? targetClipId})`

其余三个名称不变：`runLocalVisionTrack`、`runLocalVoiceEnhance`、`runLocalWhisperAsr`。

- 方法开头定义 `final startClipId = targetClipId ?? clipId;`，入口处解析上游输入时也使用 `startClipId`。删除级联中所有临时切换和恢复选择的代码。
- `targetClipId == null`：保留用户手动点击单项 AI 按钮时的现有选择约束。
- `targetClipId != null`：写回不再要求当前选中片段等于目标片段，但仍检查目标存在、工程代际、源媒体、自身参数基线和级联令牌。切换用户选择不影响写入目标片段。
- 级联调用开始时捕获 `projectEpoch` 和该片段取消代际，两者通过 `_runScheduledLocalAi` 的现有 `isCascadeStale` 闭包一并检查。写回前同时检查：会话未销毁、目标轨道未锁定、没有活动面板会话。
- `_runScheduledLocalAi` 新增可选 `bool Function()? canCommit`，在执行器启动前和结果返回后检查；仅级联调用传入。面板活动导致的丢弃由级联控制器记录为延后更新。
- 当前 `_runScheduledLocalAi` 在 `handleWriteback` 提前返回后仍可能调用 `onCascadeCommitted`。级联路径新增局部变量 `writebackAccepted`：四个 `handleWriteback` 只在完成数据写入后（包括内容相同而未新增记录的情况）将其置为 `true`；级联 `onCascadeCommitted` 仅在它为真时登记完成。非级联调用保持原行为。
- 级联结果过期，或目标片段不是当前选中片段时，不覆盖当前检查器的 `mattingResult`、`visionResult`、`voiceEnhanceResult`、`asrResult`、`reframePlan` 等展示字段，也不清空其他片段的 `selectedWordIndexes`。目标片段自身数据仍正常写入。失败与取消回调同样不覆盖其他片段的检查器提示；级联区域显示目标片段自己的状态。
- ASR 继续使用现有手改合并逻辑，保留 `manualPrimaryEdited` 和 `manualEdited`。不向导出或预览写入烧录内容。
- 现有 AI 结果通过 `session.commitProfessional` 写入工程，本切片保留这一写入路径，不修改撤销逆操作。缓存命中的恢复不写工程。现有 AI 写入可能产生撤销记录，这是沿用的既有行为；本切片不宣称完全消除这类记录，也不为了改变它而修改 `workbench_session.dart`。

令牌检查：新增严格方法 `bool isCascadeRunCurrent(...)` 不另设平行类型，复用现有记录类型 `({int version, String fingerprint})`。具体新增：

`bool isTargetedRunCurrent(String clipId, EffectDependencyStage stage, ({int version, String fingerprint}) token)`

该方法在片段或节点不存在、已销毁、工程已切换时返回 `false`；其余情况比较版本和指纹。原 `isRunTokenCurrent` 对非级联调用保留兼容行为。

### 6.6 Undo/Redo、取消与工程切换

**历史恢复**：处理前先调用 \`_syncProjectIdentity()\`。面板内局部撤销/重做期间不启动任务，只记录延后；面板结束后统一对账。全局撤销/重做按拓扑顺序处理每个 AI 节点：

- 缓存有效：恢复产物、任务 ID 和 `upToDate`，递增版本使在途旧任务失效。
- 没有有效缓存，且指纹变化、原节点正在运行/排队、或上游已不是原产物：标为 `stale`，递增版本。
- 指纹未变且节点原本有效：保持不变。
- 恢复完成后，自动开启则把存在待更新节点的片段加入合并队列。

缓存恢复不得复用上游已失效的下游产物。历史恢复同时清理已删除片段的待处理请求。

**关闭与开启**：setter 在值不变时直接返回。关闭时移除所有非手动待处理请求，将未运行的排队节点改为 `stale`；正在运行的自动节点若仍有效可完成，但该自动轮次不再启动下一个节点。重新开启时，把 `stale`、`upstreamUnavailable`、`processorUnavailable`、`failed` 节点所在片段加入队列，排除用户已取消的片段。

**取消**：新增 `void cancelCascadeForClip(String clipId)`。移除待处理请求，递增取消代际，加入 `_cancelledClips`，并将该片段级联发起的活动任务通过 `controller.backgroundCoordinator.cancel(jobId)` 取消。节点保持 `stale`，原因「已取消本次更新」。用户在既有后台任务中心取消同一级联任务时，级联执行返回后识别到该任务为 `canceled`，执行相同的停止逻辑。后续该片段发生新的有效编辑时清除取消标记；点击重试按钮调用 `retryCascadeForClip(String clipId)`，清除取消和失败状态，将失败节点改为 `stale` 后手动入队。

**锁定**：节点开始前锁定则整片段暂停并记入 `_lockedClips`。运行中被锁定，写回守卫丢弃结果并暂停。解锁只恢复此前因锁定暂停的片段。轨道不存在时按不可写处理。

**工程切换**：`_onProjectResetSignal` 与会话监听共用幂等 `_syncProjectIdentity()`。发现变化后递增 `_projectEpoch`，清空待处理队列、已登记阶段、节点运行状态、缓存、取消和锁定集合，以当前工程重建 `_lastCommittedGraph`。旧轮次结束时不得删除新工程同名片段的新请求：运行标记和完成器都携带工程代际。旧任务返回后不得写入缓存或新工程。开关值是当前进程内的用户偏好，切换工程时保留。

**扩展点**：后续若增加新的可重跑阶段，沿用 `EffectDependencyGraph` 的 `dependsOn`、输入指纹和拓扑序；在级联控制器的阶段执行分派处接入一个本地执行器即可。本切片不新增通用插件框架。

## 七、纯 RED → GREEN 测试计划

新增测试文件复用既有测试的数据构造方式：从 `packages/studio_editor_ui/test/group_a_effect_dependency_cascade_20261231_test.dart` 第 1–249 行复制所需私有替身和辅助函数（这些私有声明不能跨测试文件导入）。默认不修改 `autoRerunEnabled`。等待异步完成时，循环让出事件循环（`await Future<void>.delayed(Duration.zero)`，最多 200 次），直到条件满足；超过次数直接 `fail`，不使用真实定时等待。

RED 阶段只新增测试，并只调用基线已存在的生产 API；新按钮通过中文文本查找。这样 RED 是行为断言失败，而不是编译错误。

| 用例 | 操作 | 断言 |
| --- | --- | --- |
| T1 默认开启与视频顺序 | 片段 A 建立抠像、追踪、降噪、ASR；片段 B 建立抠像。修改 A 的调色效果 | 默认开关为 true；无需点击即执行 A 抠像 → A 追踪；追踪输入等于新抠像产物；A 音频链与 B 调用次数不变 |
| T2 AI 自身参数与音频顺序 | 修改语音降噪预设；另一场景修改抠像背景模式 | 降噪先重跑，ASR 使用新降噪产物；抠像自身先重跑，再更新追踪 |
| T3 连续拖动合并 | 首次处理完成后 `beginPanelSession`，连续 20 次修改效果，再 `applyPanelSession` | 拖动中执行次数为 0；提交后抠像和追踪各执行 1 次；用户编辑仍只形成 1 条面板撤销记录（在后台放行前检查） |
| T4 取消拖动与无净变化 | 面板内修改后 `cancelPanelSession`；另一场景同一同步轮次内 A→B→A；另把无关字幕样式提交一次 | 取消和回到原值不产生新 AI 调用；无关通知不触发 |
| T5 运行中再次修改 | 用 Completer 阻塞第一次自动抠像，期间连续提交 B、C、D 三个值，再释放旧任务 | 旧结果不写入；只补跑最终 D；旧抠像之后不执行旧追踪；最终追踪使用 D 的抠像产物 |
| T6 A→B→A 过期结果 | 自动任务运行 A 的变更值 B 时阻塞，再改 C，再改回 B，释放第一次 B | 第一次 B 的结果因版本不同被丢弃；最终产物来自当前有效轮次或有效缓存 |
| T7 Undo/Redo 缓存 | 初始效果执行后修改并等待自动完成；undo；redo。另建一个尚未完成就被撤销的场景并 redo | 命中缓存时零新增调用；未命中缓存时自动按序重跑；恢复缓存前后撤销栈深度不变 |
| T8 失败、取消与锁定 | 令抠像失败；另一场景点击「取消本次更新」；另一场景运行中 `setTrack(..., locked: true)`，释放后解锁 | 抠像失败时追踪不使用旧抠像；独立音频分支可继续；失败不循环重试；取消后不自动重启；锁定时不写回，解锁后补跑一次 |
| T9 不抢占选择 | A 自动更新阻塞时选择 B，再释放；另一场景将素材 B 排在素材列表前面，修改无画面效果的 A 的源区间 | 结果写入 A；当前选择仍为 B；A 的输入只能是 A 自己的素材或 A 的上游产物 |
| T10 工程切换与销毁 | A 运行阻塞时 `bindDraft` 到另一草稿，或销毁会话，再释放旧任务 | 旧结果不写入新工程；销毁后无异常；新工程不继承旧任务 |
| T11 开关与业务边界 | 初始关闭自动后修改效果，再点开关开启；另测导出、ASR 手改、Web 无处理器 | 关闭时不自动跑，开启后补跑积压；导出数量不变且标过期；手改字幕保留；无处理器显示不可用且不调用抠像 |
| T12 三视口与动态皮肤 UI | widget test 分别渲染 1440×900、1024×768、390×844，并切换 M47 浅色/高对比主题；点击关闭、开启、取消 | 默认显示「自动重跑：开」；所有按钮 ≥48×48；无异常溢出；无弹窗；区域背景取当前 `EditingBayPalette`；运行状态实时刷新 |

T5 的判定补充：第一次自动抠像被阻塞期间提交多个新值，释放后抠像总新增调用应为 2（被取代的 1 次 + 最终 D 的 1 次）。T3 在 \`applyPanelSession()\` 返回后立即同步读取撤销深度，此时微任务尚未启动后台处理。

## 八、实施步骤（4/4 审查通过后）

### Task 1：纯 RED

- [ ] 新建 `packages/studio_editor_ui/test/group_a_background_auto_rerun_20261231_test.dart`，实现 T1–T12。
- [ ] 在 `packages/studio_editor_ui` 运行 `flutter test --no-pub --concurrency=1 test/group_a_background_auto_rerun_20261231_test.dart`。预期 T1 因默认关闭而断言失败，T3、T5 等同样因未自动更新失败；记录失败数。若出现编译错误，先修正测试。此阶段不改生产代码，可单独提交 RED 测试。

### Task 2：控制器显式目标片段

**Files:** `packages/studio_editor_ui/lib/professional_workbench_controller.dart`

- [ ] 按 6.5 为四个 AI 方法增加 `targetClipId`，把目标解析、写回确认和检查器展示隔离接入 `_runScheduledLocalAi`。同步在级联控制器中提供 6.5 定义的 `isTargetedRunCurrent`，避免两文件接口不一致。

### Task 3：级联合并调度

**Files:** `packages/studio_editor_ui/lib/effect_dependency_cascade.dart`

- [ ] 按 6.1–6.4、6.6 实现默认开启、直接 AI 参数失效、串行合并队列、会话监听、历史恢复、取消、锁定和工程重置。
- [ ] 重跑新测试，修正到 T1–T11 通过。

### Task 4：页内 UI

**Files:** `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`

- [ ] 按第五节更新效果依赖链区域，保留旧 Key，新增取消和重试按钮。
- [ ] 运行新测试，预期 T1–T12 全部通过。

### Task 5：回归、静态检查与送审

- [ ] 在独立克隆根目录运行：

```bash
cd packages/studio_editor_ui
flutter analyze --no-pub lib/effect_dependency_cascade.dart lib/professional_workbench_controller.dart lib/phase6_workbench_panels.dart test/group_a_background_auto_rerun_20261231_test.dart
flutter test --no-pub --concurrency=1 \
  test/group_a_background_auto_rerun_20261231_test.dart \
  test/group_a_effect_dependency_cascade_20261231_test.dart \
  test/background_task_pipeline_panel_m3_20261225_test.dart \
  test/background_task_pipeline_panel_b5_20261227_test.dart \
  test/group_a_local_ai_source_fingerprint_guard_20261230_test.dart \
  test/group_a_local_ai_relative_media_paths_20261231_test.dart \
  test/professional/phase8_ai_workbench_assembly_test.dart \
  test/workbench_dynamic_theme_tokens_m47_20261231_test.dart
```

- [ ] 检查 `git diff --name-only 99360edea8aec783e59bb781def9da6f91d34dfa` 仅含第三节 5 个文件；检查新增行不含 Global Constraints 禁止项。若 Flutter 自动改写了无关的 `analysis_options.yaml`，只还原该自动改动。
- [ ] 在本文件「文档修改记录」补录实际 RED/GREEN 结果，提交作者为 `Grok Bot <grok-bot@example.invalid>`。送字幕导出、音频、跨端、美术设计独立复测；合入前再次 fetch 核对远端。

## 文档修改记录

| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@啾啾` | 本文件全文 | 无；上一刀默认关闭自动重跑 | 基于 `99360ede` 核实默认关闭及面板提交、历史恢复、运行中再修改、选择抢占等缺口，提出默认自动级联重跑、5 文件边界与 T1–T12 | 初版提审（待 4/4） |
| 2026-12-31 | R2 | `@啾啾` | 5 文件实现与本文件修改记录 | R1 纯规划，默认关闭自动重跑等缺口仍存在 | 规划 R1 `66c57344` 已获字幕导出、音频、跨端、美术设计 4/4 审查通过后，按纯 RED → GREEN 实现默认开启的自动级联重跑、拖动合并、缓存恢复、版本与工程代际校验、显式目标片段及页内取消/重试。纯 RED（仅新增测试，未改 `lib/`）：`RED_EXIT=1`，`+1 -11`（1 通过、11 失败，均为行为断言失败；T8 首次在 widget test 的虚拟时钟下等待真实延迟而挂起，改为有界 `pump` 后重跑）。GREEN：新测试 `12/12`。`flutter analyze --no-pub` 覆盖 4 个 Dart 文件：`No issues found!`。串行单文件回归 8 个文件共 `62/62`：新测试 `12` + 旧级联 `5` + M3 `6` + B5 `5` + 源指纹 `13` + 相对媒体路径 `13` + Phase 8 `3` + M47 `5`。T7 说明：既有 AI 写回本身会产生撤销记录，因此 T7 以最多 6 步的有界循环逐条撤销/重做，跨过 AI 写回记录直到恢复目标效果状态；仍断言缓存命中时零新增 AI 调用，且缓存恢复前后撤销栈深度不变。范围说明：除四个本地 AI 方法与 `_runScheduledLocalAi` 外，在 `professional_workbench_controller.dart` 同一 AI 区域新增了供这四个方法读取目标片段自身媒体的私有辅助方法 `_cascadeTargetOwnMediaPath`；未改 PEC 混音区域。限云端 Linux 静态检查与串行测试口径 | R1 规划 4/4 通过后的实现记录，代码待独立复测 |
