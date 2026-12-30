# 组 A 补强规划（二）：后台任务中心全长耗时任务接入

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核**。只写规划，未修改产品代码。须经 **字幕导出、音频、跨端、美术设计 4/4** 全部审核同意后方可进入编码与测试阶段。不合入 `main`。
- **源码基线**：`592ed259dd03539bbd1460c3855868bec5df10a0`（`docs(plans): add group A undo perf hardening plan R1`）。起草时本地 `/tmp/agent-repo` 检出该提交，工作区干净；`git ls-remote` 显示远端 `feat/studio-foundation-20261125` 顶端同为 `592ed259`，`main` 为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`。本文所有行号均按 `592ed259` 的文件内容逐行核对。
- **任务来源**：用户要求「Undo / Redo 是所有会导致时间线数据变化的编辑操作，都需要支持的，另外还需要注意耗时情况；后台任务中心，也是长耗时任务都需要支持的」。此前只读全仓核查列出的后台任务中心漏接项，由本规划（二）处理；Undo / Redo 漏点与热路径深拷贝由「组 A 补强（一）」处理。
- **路径缩写**：下文 `UI/` = `packages/studio_editor_ui/lib/`，`SCHED/` = `packages/studio_media_cache/lib/src/scheduler/`。

---

## 一、现状核对（对照 `592ed259dd03539bbd1460c3855868bec5df10a0`）

### 1.1 统一调度器与任务中心的既有机制

1. `BackgroundTaskCoordinator.runScheduled`（`SCHED/task_coordinator.dart:212-236`）把请求登记到 `BackgroundMediaJobScheduler`，只有调度器把任务置为 `running` 后才执行闭包（注释 `209-211`：遵守依赖、资源池、播放节流和排队/运行中用户导出的阻塞）。`retryOnFailure` 默认 `false`（`216`、`231-233`）。
2. 任务中心「取消」对非导出任务调用 `c.backgroundCoordinator.cancel(item.id)`（`UI/background_task_center_panel.dart:773-778`）。`BackgroundTaskCoordinator.cancel`（`SCHED/task_coordinator.dart:269-275`）取消在跑闭包的 `BackgroundTaskCancellationToken`（原因 `CANCELED`），再调用 `scheduler.cancel`。排队中的任务被取消后，`_syncWithScheduler` 的 `1b`（`358-373`）以 `ScheduledTaskCanceledException` 结束 `runScheduled` 的 Future。
3. 节流或导出抢占也会取消在跑闭包的令牌，但原因不同：任务不再是 `running` 且不满足「暂停且支持协作暂停」时，令牌以 `PAUSED_BY_THROTTLE` 或 `STOPPED` 取消（`SCHED/task_coordinator.dart:340-355`）。播放中 `playbackConcurrency` 默认 0（`SCHED/idle_throttle_policy.dart:185`、`278-284`），非播放时还要等空闲窗口（`286-290`）；此时活动任务被置为 `paused`（`SCHED/background_scheduler.dart:1111-1120`）。
4. 用户导出排队或运行时，`ProfessionalWorkbenchController._syncExportActiveToScheduler`（`UI/professional_workbench_controller.dart:896-904`）调用 `setUserExportActive(true)`；调度器对 `kind != exportRender` 的任务给出 `EXPORT_ACTIVE_DEGRADED`（`SCHED/background_scheduler.dart:1001-1005`），未选中的任务回到 `queued`（`1122-1131`）。
5. `runScheduled` 的闭包在令牌已取消后返回时，若任务仍存在、未取消且仍属当前工程，协调器既不结束任务也不结束 completer（`SCHED/task_coordinator.dart:423-437`）；任务之后重新变为 `running` 时会再次启动同一闭包（`376-389`）。因此被抢占的闭包可能被重新执行。
6. 工程切换：`bindDraft`（`UI/workbench_session.dart:4878`，在 `4910` 调用）和非撤销路径的 `restoreProjectJson`（`4624`）经 `_cancelOldProjectTasksAndAdvanceGeneration`（`852-859`）执行 `advanceProjectGeneration(cancelPrevious: true)`，即 `cancelAll()`（`SCHED/background_scheduler.dart:154-164`），并通知协调器 reconcile。`projectGeneration` 即 `backgroundScheduler.currentGeneration`（`UI/workbench_session.dart:849-850`）。
7. 任务中心标题取 `job.metadata['titleZh']`，缺省为「类型名 · targetClipId/metadata['target']/jobId」（`SCHED/task_center_view_model.dart:205`、`242`）。活动任务可取消（`249`）。
8. 既有接入样板：素材库导入与重链（`UI/media_bin_panel.dart:396-437`、`443-492`）和高分代理（`507-560`）都先 `ensureBackgroundSchedulerReady()`（`UI/workbench_session.dart:1951-1955`），再 `runScheduled`，并在 `await` 前后比较 `boundDraftId` 与 `projectGeneration`；`generateDemoHighResProxy` 把 `shouldCancel` 接到 `context.cancellationToken.isCanceled`（`UI/workbench_session.dart:2345-2384`）。

### 1.2 流式归档只登记、不等准入、取消不互通

1. `_StreamingArchivePanelState._run`（`UI/streaming_archive_panel.dart:211-326`）在 `233-248` 直接调用 `scheduler.enqueue` 登记 `BackgroundTaskKind.projectArchive`、`userInitiated: true`、`writeLocks: {'archive:write'}` 的任务，随后 `249-256` 立即把面板置为 `running`，`274-290` 立即 `await port.unpack/pack`，**不等待调度器准入**。因此排队/运行中的用户导出（`EXPORT_ACTIVE_DEGRADED`）、`archive:write` 写锁、播放节流和手动暂停都不会阻止归档开始。
2. 进度回调 `257-271` 只在任务状态为 `running` 时更新进度（`259`）。
3. 结束后的状态回写 `297-313`：只有任务仍活动时处理；成功或失败但任务不是 `running`（例如一直排队）时落入 `310-312` 的 `scheduler.cancel`，即**实际成功的归档在任务中心被记为已取消**。
4. 面板取消按钮 `_cancel`（`328-336`）只调用 `_signal.cancel()`。任务中心取消只改调度器状态，**不会触发面板的 `WorkbenchArchiveCancelSignal`**（`15-19`），打包/解包继续执行。
5. 原生端口 `NativeWorkbenchArchivePort`（`apps/studio_demo/lib/native_workbench_archive_port.dart:41`）在开始前检查信号（`61-67`、`122-128`），运行中只在 `onProgress` 回调里把信号转给 `ArchiveCancelToken`（`86-87`、`137-138`）；归档实现按块/按条目检查令牌（`packages/studio_store/lib/streaming_project_archive.dart:259`、`366`）。取消是协作式的，在两次进度回调之间不会立刻中断。
6. `dispose` 会取消信号（`204-205`）。解包成功后 `323-325` 调用 `onUnpacked`；交接面板 `_handleArchiveUnpacked`（`UI/cross_device_project_handoff_panel.dart:175-185`）把它存为待应用结果。`_run` 没有记录开始时的草稿或代次，切换工程后迟到的解包结果仍会进入 `onUnpacked`。
7. 同一会话可同时挂载两个归档面板：素材库 `UI/media_bin_panel.dart:724-730` 与交接面板 `UI/cross_device_project_handoff_panel.dart:918-924`。面板内 `213` 只阻止同一面板重复启动，两个面板可同时打包/解包。
8. `registerProductionRunners` 虽有 `projectArchiveRunner` 参数（`UI/professional_workbench_controller.dart:481`、`519-523`），但 `apps/studio_demo/lib/main.dart:748-772` 没有注册归档执行器；归档由面板直接调用端口。

### 1.3 桌面端本地 ASR 与 5 项 AI 能力绕开调度器，且缺少防陈旧写回

1. 桌面宿主在 `apps/studio_demo/lib/main.dart:367-382` 注入 `LocalWhisperAsrTranscriber`、`LocalProcessVisionTracker`、`LocalProcessPortraitMatter`、`LocalProcessVoiceEnhancer`、`LocalProcessSceneCutDetector`、`LocalProcessCaptionTranslator`，经 `UI/desktop_workbench_shell.dart:231-271` 赋给控制器字段（`UI/professional_workbench_controller.dart:1778-1804`）。Web 宿主注入的是 `Unavailable*` 实现（`apps/studio_web/lib/main.dart:171-178`）。
2. 六个入口及真正的长耗时 `await`：
   - `runLocalWhisperAsr`（`5309-5441`）：`5323-5325` `await asrTranscriber.transcribe`；`5417-5431` 经 `session.commitProfessional` 写入 `clipId` 对应片段。
   - `runLocalVisionTrack`（`5477-5534`）：`5491-5493` `await visionTracker.track`；`5513-5528` 写入 `clipId`。
   - `runLocalPortraitMatte`（`5536-5589`）：`5559-5561` `await portraitMatter.matte`；`5573-5587` 写入 `clipId`。
   - `runLocalVoiceEnhance`（`5601-5650`）：`5618-5624` `await voiceEnhancer.enhance`；`5636-5648` 写入 `clipId`。
   - `runLocalSceneCutDetect`（`5729-5797`）：无媒体路径时 `5742-5770` 同步生成示例切点，不 `await`；有路径时 `5774-5776` `await sceneCutDetector.detect`，结果只写入控制器字段 `sceneCutResult`/`sceneCutSplitPlan`（`5777`、`5785-5791`），不提交文档。
   - `runLocalCaptionTranslate`（`5799-5885`）：`5837` `await captionTranslator.translate`；结果只生成待确认候选 `pendingCaptionTranslation`/`pendingCaptionTranslationClipId`（`5872-5878`），由 `confirmPendingCaptionTranslation`（`4414-4423`）确认后写入。
3. `clipId` 是「当前选中片段，否则第一个片段」（`2272-2274`），`config` 读取该片段的专业配置（`2276-2280`）。六个方法在 `await` 之后都重新读取当前 `clipId`/`config`，**没有记录开始时的 `projectGeneration`、`boundDraftId` 或 `clipId`**。识别期间切换片段后，ASR 结果会写进新选中的片段；`5396`、`5407` 的待确认词条/主字幕片段 id 以及 `5874` 的待确认译文片段 id 也会记成 `await` 之后的片段。
4. 六个方法都不经过 `backgroundCoordinator`/`runScheduled`，任务中心看不到它们，也没有重叠调用保护；界面按钮直接调用且不禁用（`UI/phase6_workbench_panels.dart:67-71`、`131-135`、`320-324`、`355-359`、`387-391`、`417-419`）。
5. 六个本地实现都用 `Process.run(...).timeout(...)` 执行外部进程，没有取消参数（`packages/studio_media_cache/lib/src/io/local_whisper_asr_transcriber.dart:96`、`local_process_vision_tracker.dart:100`、`local_process_portrait_matter.dart:117`、`local_process_voice_enhancer.dart:106`、`local_process_scene_cut_detector.dart:94`、`local_process_caption_translator.dart:88`）。**进程一旦启动无法从 Dart 侧中途终止**，只能在返回后丢弃结果。
6. 不可用路径在 `await` 之前返回：ASR `5310-5314`，视觉 `5478-5482`，抠像 `5537-5541`，降噪 `5602-5606`，切点 `5730-5734`，翻译 `5800-5806`。

### 1.4 批量外部素材收纳与离线素材面板未接入调度器

1. 素材库「收纳工程素材」（`UI/media_bin_panel.dart:595-602`，按钮键 `media-bin-collect-external`）调用 `_collectExternalMedia`（`495-505`），直接 `await widget.session.collectExternalMedia`，没有 `runScheduled`，也没有记录 `projectGeneration`。
2. `collectExternalMedia`（`UI/workbench_session.dart:1491-1561`）逐项调用收集器，`isCancelled` 只包含调用方传入的条件和 `boundDraftId != draft`（`1511`、`1522`）；在两项之间取消时不写入（`1511-1517`）。写入前 `1544` 只检查 `boundDraftId == draft`，然后 `_pushUndo()` 记 1 步。
3. 离线素材面板 `_confirm`（`UI/offline_media_relink_panel.dart:201-304`）处理三种操作：单个重新链接（`216-241`）、替换素材（`242-267`）、批量同目录重链（`268-287`）。三者都直接 `await` 探测、收集或 `session.batchRelinkOfflineMedia`（`281-284`），不经过调度器。`_cancel`（`99-105`）只关闭路径输入，`_busy` 期间被禁用（`592`），**没有取消正在执行的重链/收纳的入口**。
4. `batchRelinkOfflineMedia`（`UI/workbench_session.dart:1763-1845`）**没有 `isCancelled` 参数**，只在收集器回调（`1813`）和收集后（`1820-1825`）检查草稿是否切换；写入前 `1830` 只检查草稿，然后 `_pushUndo()` 记 1 步。
5. 单个重链与替换最终经 `relinkMedia`（`1697-1701`）→ `putMedia`（`1687`，`_pushUndo()`）和 `replaceMedia`（`1724`）写入，各记既有的 1 步。

### 1.5 保持独立的路径（事实核对）

1. **草稿自动保存**：`DraftSaveScheduler`（`UI/draft_save_scheduler.dart:1-3`、`57-60`）是防抖、合并写入、跳过未提交面板预览的专用保存调度器，由 `UI/studio_desktop_shell_app.dart:565` 创建；大草稿的 JSON 编码可在 isolate 中执行（`569-573`，`UI/draft_json_encoder_io.dart:2` 导入 `dart:isolate`）。它是持续的静默持久化，不是用户管理的后台作业。
2. **模型包传输**：`apps/studio_demo/lib/linux_model_pack_transfer_bridge.dart:15` 定义了桌面端 `LinuxModelPackTransferBridge`，但全仓只有 `apps/studio_demo/test/linux_model_pack_transfer_bridge_test.dart:6` 导入它，`apps/studio_demo/lib/main.dart` 没有传入 `packTransferDelegate`。`ShellPanelControllers` 在未传入时使用 `WebModelPackTransferUnavailableDelegate`（`UI/shell_panel_host.dart:120-124`），桌面壳把 `widget.packTransferDelegate` 原样传入（`UI/studio_desktop_shell_app.dart:529-530`）。因此现役桌面与 Web 产品壳中的模型包传输都处于诚实不可用状态。`EditorModelPackTransferController` 自带取消/暂停（`UI/model_pack_transfer.dart:166`、`208-209`），未接统一调度器。
3. **`LinuxEditorAIActionRunner`**：在 `592ed259` 的 `packages/` 与 `apps/` Dart 代码中不存在该符号，本规划不涉及。

### 1.6 既有测试期望（不得破坏）

- `packages/studio_editor_ui/test/streaming_archive_panel_x12_20261225_test.dart`、`streaming_archive_panel_x33_20261227_test.dart`（含面板取消按钮从运行到「正在取消」再到已取消卡片，`x33:196-285`）。
- `packages/studio_editor_ui/test/group_a_step2_portability_autosave_20261228_test.dart`（T13/T14 `collectExternalMedia` `168`，T14 `batchRelinkOfflineMedia` 收纳并记 1 步 `233`，T15 Web 逻辑相对路径 `510`，T18 归档面板在面板会话未应用时拒绝打包 `436`）。
- `packages/studio_editor_ui/test/group_a_step2_relink_panel_r4_20261228_test.dart`、`offline_media_relink_panel_x14_20261225_test.dart`、`media_bin_asset_lifecycle_m6_20261225_test.dart`。
- `packages/studio_editor_ui/test/capability_d6_caption_20261228_test.dart`（多次 `await c.runLocalWhisperAsr()` 与 `runLocalCaptionTranslate()`）、`u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（`192-195` 记录四个 `runLocal*` 方法各出现 1 次）。
- 第三步后台任务回归：`group_a_step3_t22_t23_workbench_20261228_test.dart`、`background_task_b2_workbench_test.dart`、`background_task_b3_task_center_test.dart`、`background_task_b4_e2e_workbench_test.dart`、`background_task_center_panel_m37_20261226_test.dart`，以及 `packages/studio_media_cache/test/group_a_step3_t20_t21_t22_scheduler_20261228_test.dart`。

---

## 二、方案设计

共同约定：所有新增任务都经 `session.professional.backgroundCoordinator.runScheduled` 执行，先调用 `session.ensureBackgroundSchedulerReady()`；指纹带 `nowUtc.microsecondsSinceEpoch`，避免去重合并；`retryOnFailure` 保持 `false`，失败不自动重跑。

### 2.1 流式归档完整接入调度准入与取消

1. `_run` 保留 `212-226` 的端口缺失、重复启动和未应用面板会话拒绝（`ARCHIVE_UNAPPLIED_PANEL_SESSION`）逻辑。
2. 之后记录 `startDraftId = session.boundDraftId`、`startGeneration = session.projectGeneration`，创建 `signal`，调用 `ensureBackgroundSchedulerReady()`，再用 `runScheduled<WorkbenchArchiveUiOutcome>` 登记与现在相同的 `projectArchive` 请求（`userInitiated: true`，`archive:write`）。通过 `onJobEnqueued` 保存 `archiveJobId`。
3. **准入前**：面板进入「等待调度」显示（新增阶段或在 `running` 阶段显示等待文案，徽章不写「打包中/解包中」），取消按钮可用；此时不调用端口，也不读取 `toCommittedProjectJson()`。打包所需的 `projectJson` 与 `runtimeSourcePathsForArchive()` 在闭包开始执行时读取，保证归档的是准入时刻的已提交内容。
4. **准入后**：闭包先检查 `context.cancellationToken.isCanceled`、草稿与代次；若已取消则不调用端口，返回 `ARCHIVE_CANCELLED`。否则调用 `port.pack/unpack`，进度经 `context.reportProgress` 写入任务中心，同时更新面板。
5. **取消传播**：
   - 面板取消按钮：若已有 `archiveJobId`，调用 `backgroundCoordinator.cancel(archiveJobId)`；同时保留 `signal.cancel()`，使端口在下一次进度回调时停止。排队中取消时端口从未启动。
   - 任务中心取消、工程切换导致的 `cancelAll`：令牌被取消。闭包用 `context.cancellationToken.addListener` 监听，**仅当该任务已被取消、已不存在或 `!scheduler.isJobCurrent(job)` 时**才调用 `signal.cancel()`。
   - 因播放节流、手动暂停或导出抢占而停止（任务变为 `paused`/`queued` 但仍有效）时，**不**取消归档信号。
6. **抢占后的重新执行**：`runScheduled` 闭包设置 `supportsCooperativePause: true`，使暂停不取消令牌、不重启闭包。若导出抢占使任务回到 `queued`，闭包仍继续执行；之后任务重新 `running` 时协调器会再次启动同一闭包（1.1 第 5 条），闭包用「已启动」标记直接返回同一个进行中的 Future，不再次调用端口。归档已经开始后不因导出开始而中途放弃，这是对「不伪造中断」的诚实处理；导出优先只作用于尚未准入的归档。
7. **结束**：`runScheduled` 正常返回时协调器已把任务置为 `completed`，删除 `297-313` 的手工 `complete/fail/cancel` 回写，改为：结果为取消（信号已取消或 `ARCHIVE_CANCELLED`）时若任务仍活动则 `backgroundCoordinator.cancel`；结果失败时若任务仍为 `running` 则 `scheduler.fail`。捕获 `ScheduledTaskCanceledException` 时面板显示已取消。这样排队期间从未运行却成功的情况不再出现，成功也不会被记为取消。
8. **迟到结果**：解包成功后，只有 `mounted`、`boundDraftId == startDraftId`、`projectGeneration == startGeneration` 且信号未取消时才调用 `onUnpacked`；否则不把结果交给交接面板，面板显示「工程已切换，本次解包结果已丢弃」。
9. **`dispose`**：取消信号，并在任务仍活动时 `backgroundCoordinator.cancel(archiveJobId)`。
10. **重叠归档**：两个归档面板的任务都带 `archive:write`，调度器同一时间只准入一个，第二个保持排队并在任务中心可见。

### 2.2 本地 ASR 与 5 项 AI 能力接入统一调度并防陈旧写回

1. 六个方法保留 `await` 之前的不可用、缺路径检查和场景切点示例分支，行为与文案不变；这些路径不登记任务。
2. 通过检查后，记录 `startClipId = clipId`、`startDraftId`、`startGeneration`，以及 `startClipId` 在 `professionalPanelPreview` 中的片段配置（只读引用，不增加 `debugProfessionalJsonRoundTrips`）。
3. 用 `runScheduled` 执行原有的 runner 调用，`userInitiated: true`，`targetClipId: startClipId`，`supportsCooperativePause: true`，`metadata['titleZh']` 写明操作名。类型映射使用现有 `BackgroundTaskKind`，不新增枚举：

| 操作 | 类型 | 说明 |
|---|---|---|
| 本地 Whisper 识别 | `localAsr` | 已有类型 |
| 视觉主体追踪 | `aiMaskTracking` | 无专用类型，借用最接近的跟踪类，标题写「视觉主体追踪」 |
| 人像抠像 | `aiCutout` | 已有类型 |
| 语音降噪 | `aiDenoise` | 已有类型 |
| 镜头切点检测 | `smartPreRender` | 无专用类型；标题写「镜头切点检测」 |
| 字幕翻译 | `captionDelivery` | 无专用类型；标题写「字幕翻译」，与字幕交付导出区分 |

   借用类型只影响任务中心的类型标签和默认资源；实现时若审核认为借用会误导，可改为在标题中完整说明，不改调度语义。
4. **互斥**：六个操作的请求都带 `writeLocks: {'professional:ai-write'}`。它们都会读改写同一份专业数据，串行执行可避免后完成者覆盖先完成者的写入。`gpuOrNeural` 默认容量为 1（`SCHED/resource_pool.dart:36`），但借用的 `smartPreRender`/`captionDelivery` 不占该槽，所以用写锁统一串行。
5. **重复点击**：同一操作对同一 `startClipId` 已有排队或运行中的任务时，再次调用直接返回并在对应 note 写「已在后台任务中，请等待或在任务中心取消」，不重复登记。
6. **导出优先与排队**：排队/运行中的用户导出、播放节流、手动暂停期间任务保持排队/暂停，对应 note 写「已加入后台任务，等待调度」。
7. **进度与取消**：runner 没有进度回调，闭包开始时 `reportIndeterminateProgress`。任务中心取消或工程切换会取消令牌；由于外部进程不能中途终止（1.3 第 5 条），任务中心立即显示已取消，进程继续到返回，返回后的结果一律丢弃，不写文档、不写控制器结果字段、不生成待确认候选。
8. **防陈旧写回**：`await` 之后、任何写入之前，必须同时满足：令牌未取消；`projectGeneration == startGeneration`；`boundDraftId == startDraftId`；当前 `clipId == startClipId`；`startClipId` 仍存在于时间线；该片段的专业配置与开始时记录的配置深度相等。任一不满足即丢弃结果，并在对应 note 诚实写明原因（已取消 / 工程已切换 / 目标片段已切换 / 目标片段在识别期间被修改）。
9. 写回时使用 `startClipId`，不再使用 `await` 之后的 `clipId`；ASR 的 `pendingAsrWordsClipId`、`pendingAsrPrimaryClipId` 与翻译的 `pendingCaptionTranslationClipId` 也写 `startClipId`。写回仍调用既有 `session.commitProfessional`，消息不变。
10. 场景切点检测不写文档，但仍按第 8 条判断是否把结果写入 `sceneCutResult`/`sceneCutSplitPlan`，并在生成 `sceneCutSplitPlan` 时使用 `startClipId`。
11. 捕获 `ScheduledTaskCanceledException`（排队期间被取消）时不调用 runner，note 写已取消。
12. `apps/studio_demo/lib/main.dart:367-382` 只负责注入 runner，不需要修改。

### 2.3 批量外部素材收纳与离线素材面板接入调度并可取消

1. `MediaBinPanel._collectExternalMedia`：记录草稿与代次，经 `runScheduled` 登记 `sourceProbe` 任务（与导入收纳同类，标题「收纳工程素材」），在闭包内调用 `session.collectExternalMedia`，`isCancelled` 同时包含原条件与 `context.cancellationToken.isCanceled`。进度为不确定进度。
2. `OfflineMediaRelinkPanel._confirm` 的三种操作都经 `runScheduled` 登记 `sourceProbe` 任务（标题分别为「重新链接素材」「替换素材」「批量同目录重链」），保留 `216-287` 的草稿切换检查、身份校验与提示文案。
3. `UI/workbench_session.dart` 增加可选取消参数，默认 `null` 时行为与现在完全相同：
   - `collectExternalMedia`：在 `1544` 写入前增加 `isCancelled?.call() == true` 检查，取消时不 `_pushUndo`、不改 `_media`。
   - `batchRelinkOfflineMedia`：新增 `bool Function()? isCancelled`，在每个离线条目开始前、收集器 `isCancelled`（`1813`）和 `1830` 写入前检查；取消时不写入、不记撤销步骤，返回空 `relinkedIds`。
4. 面板把 `context.cancellationToken.isCanceled` 传入上述参数。任务中心取消后，当前收集器调用结束后停止后续条目，且不提交已完成的部分结果，避免出现无法一次撤销的半成品。
5. 收集器本身是否响应 `isCancelled` 由宿主实现决定（桌面 `ProjectSandboxMediaStore.importMediaEntry`，`apps/studio_demo/lib/main.dart:310-315`）；本切片不改宿主实现，取消最多等待当前一个文件复制结束。
6. 切换草稿或工程时，调度器 `cancelAll` 取消这些任务；面板原有的草稿检查继续生效。
7. 这些任务同样受导出优先、播放节流和手动暂停约束；排队期间面板保持忙碌状态，取消可从任务中心发起。

### 2.4 任务中心展示

- 新增任务都出现在任务中心，显示排队、等待原因、运行、不确定或确定进度、完成、失败、已取消。
- 标题使用 `metadata['titleZh']`，包含操作名；有目标片段时附 `targetClipId`。
- 不新增任务中心按钮；取消沿用 `background_task_center_panel.dart:773-778`。

### 2.5 诚实边界

- 草稿自动保存继续使用 `DraftSaveScheduler` 的专用防抖串行保存，不接入后台任务中心，也不在任务中心显示。
- 模型包传输在现役桌面与 Web 产品壳中均为不可用代理（1.5 第 2 条），本切片不接入；若以后把 `LinuxModelPackTransferBridge` 接入产品壳，再单独规划其调度、进度与取消。
- 外部进程类 runner 不能中途终止；归档取消是协作式的，在进度回调之间生效。规划不宣称立即终止底层进程或 IO。
- 不宣称 Web 端具备本地 ASR/AI 或本地归档能力。

---

## 三、Undo / Redo 语义

- 登记、排队、进度、取消、丢弃陈旧结果都不写文档，也不进入撤销栈。
- 有效写回仍走既有入口，各记既有的 1 步：ASR/视觉/抠像/降噪的 `commitProfessional`；`collectExternalMedia`、`batchRelinkOfflineMedia` 的一次 `_pushUndo`；`relinkMedia`/`replaceMedia`。
- 翻译只生成待确认候选，确认写入仍由 `confirmPendingCaptionTranslation` 记 1 步；被丢弃的候选不会出现。
- 取消或丢弃后，撤销栈内容与操作开始前一致；不会出现「撤销一次只撤回半批收纳」的情况。
- 归档打包不改工程；解包结果仍需用户在交接面板确认应用，本切片不改变该流程，只阻止切换工程后的迟到结果进入待应用。
- 耗时：新增路径只在任务开始时读取一次目标片段配置用于比较，读取 `professionalPanelPreview`，不在播放或时间线重建热路径中新增工作。

---

## 四、跨端与 Web 兼容边界

- 修改文件均为 `packages/studio_editor_ui` 内的纯 Dart / Flutter 文件，不导入 `dart:io`，不导入 `package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart`。
- Web 端注入 `Unavailable*` runner，六个方法在登记任务前返回，保持现有不可用说明，不产生任务。
- Web 端没有归档端口时，归档面板保持「未配置」，不登记任务。
- Web 逻辑相对路径下 `uncollectedExternalMedia` 为空（`UI/workbench_session.dart:1365-1366`），收纳行为不变；批量重链在 Web 逻辑路径下的收集行为保持 T15 期望。
- 不宣称 iOS / Android / macOS / Windows 真机或真实浏览器已验收。

---

## 五、严格文件边界（4/4 审核通过后才改）

### 产品代码（5 个文件，均为修改）
1. `packages/studio_editor_ui/lib/streaming_archive_panel.dart`：`_run` 改为 `runScheduled` 准入；取消互通；结束状态回写；迟到解包结果丢弃；`dispose` 取消任务。
2. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`：六个 `runLocal*` 方法接入 `runScheduled`、互斥、重复点击保护与防陈旧写回。
3. `packages/studio_editor_ui/lib/media_bin_panel.dart`：仅 `_collectExternalMedia` 接入 `runScheduled` 与取消。
4. `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`：`_confirm` 三种操作接入 `runScheduled` 与取消。
5. `packages/studio_editor_ui/lib/workbench_session.dart`：仅 `collectExternalMedia` 写入前取消检查，以及 `batchRelinkOfflineMedia` 新增可选 `isCancelled`。

### 定向测试（1 个文件，新增）
6. `packages/studio_editor_ui/test/group_a_bg_tasks_hardening_20261230_test.dart`（T1–T8）。

### 明确不改的文件
- `packages/studio_media_cache/`（调度器、协调器、任务类型、本地进程 runner）、`packages/studio_store/`。
- `apps/`（含 `apps/studio_demo/lib/main.dart`、`native_workbench_archive_port.dart`）、`native/`。
- `UI/background_task_center_panel.dart`、`UI/phase6_workbench_panels.dart`、`UI/draft_save_scheduler.dart`、`UI/model_pack_transfer.dart`、`UI/model_pack_manager.dart`、`UI/cross_device_project_handoff_panel.dart`。
- 所有既有测试文件。
- `docs/plans/HANDOFF.md` 在编码与复核完成后再单独更新。

### 与「组 A 补强（一）」的顺序
「组 A 补强（一）」R1 的文件边界包含 `UI/workbench_session.dart` 与 `UI/professional_workbench_controller.dart`，与本规划第 2、5 项重叠；且该 R1 目前有审核方提出必须修改，尚未 4/4。本切片**串行在「组 A 补强（一）」编码、复核并推送之后**开始，以届时的远端顶端为新基线重新核对本文件中的行号，再编码。

---

## 六、定向测试矩阵（4/4 通过并编码后实跑）

- **T1（归档准入）**：登记一个排队中的用户导出后点击打包，断言端口未被调用、归档任务为 `queued` 且等待原因为 `EXPORT_ACTIVE_DEGRADED`；导出不再阻塞后端口被调用一次，成功后任务为 `completed`。两个归档面板同时发起时，第二个在第一个结束前不调用端口。
- **T2（归档取消互通）**：运行中从任务中心取消，断言端口收到的 `cancelSignal.isCancelled` 为真，面板最终显示已取消；运行中点击面板取消，断言任务中心任务为 `canceled`；排队中从任一侧取消，断言端口从未被调用。
- **T3（归档抢占与迟到结果）**：归档运行中开始用户导出，断言归档不被取消并只调用端口一次；解包运行中切换草稿，断言 `onUnpacked` 未被调用。
- **T4（ASR/AI 调度与互斥）**：用可控 Future 的假 runner 调用六个方法，断言任务中心出现对应任务、同一写锁下第二个 AI 任务在第一个结束前不启动、同一操作重复调用不重复登记；排队/运行中的用户导出期间 runner 不被调用。
- **T5（防陈旧写回）**：ASR 运行中分别切换选中片段、切换草稿、修改目标片段配置、从任务中心取消，断言完成后专业数据与撤销栈不变，note 写明丢弃原因；其余五项各覆盖至少一种陈旧情形。正常完成时仍写入开始时的片段并记 1 步，撤销可还原。
- **T6（收纳与离线面板）**：批量收纳、单个重链、替换、批量同目录重链都登记任务；运行中从任务中心取消，断言不写入、不记撤销步骤；正常完成各记既有的 1 步；切换草稿后迟到结果不写入新草稿。
- **T7（不可用与 Web 边界）**：未注入本地 runner 时六个方法保持原不可用说明且不登记任务；无归档端口时不登记任务；静态断言修改的产品文件不导入 `dart:io`、`package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart`。
- **T8（既有回归）**：重跑 1.6 列出的归档、第二步收纳与重链、D6 字幕、u3 守卫和第三步后台任务回归测试。对修改的产品文件与新增测试做静态分析。

---

## 七、明确不做与共同约束

- 不修改调度器与协调器本身；不新增 `BackgroundTaskKind`。
- 不让外部进程类 runner 支持中途终止；不伪造底层取消。
- 草稿自动保存与模型包传输不接入后台任务中心（见 2.5）。
- 不处理「组 A 补强（一）」范围内的 Undo / Redo 与深拷贝问题。
- 不恢复已暂停测试：组 A 全量测试与组 B 六端全量可视化交互测试继续暂停。
- 不自动编码、不合入 `main`：本 R1 规划须经 **字幕导出、音频、跨端、美术设计 4/4 审核同意** 后，方可进入编码与测试阶段。
