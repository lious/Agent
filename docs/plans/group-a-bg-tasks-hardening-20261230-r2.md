# 组 A 补强规划（二）：后台任务中心全长耗时任务接入（R2）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R2，待四方复审**。只写规划，未修改产品代码。本 R2 规划须经 **字幕导出、音频、跨端、美术设计 4/4** 全部审核同意后方可进入编码与测试阶段。不合入 `main`。
- **源码基线**：`0baa0f34320c562d46f97fb856dfe7bf044a8cb5`（远端 `feat/studio-foundation-20261125` 顶端；父提交 `9e51a374684e621b2e11488513382a7c10952460`；产品代码相对 `3978b602` 与 `592ed259` 无变化；`main` 为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`）。本文所有行号均按 `0baa0f34` 的文件内容逐行核对。
- **任务来源**：用户要求「Undo / Redo 是所有会导致时间线数据变化的编辑操作，都需要支持的，另外还需要注意耗时情况；后台任务中心，也是长耗时任务都需要支持的」。Undo / Redo 漏点与热路径深拷贝由「组 A 补强（一）」（R2 已 4/4 通过）处理；本规划（二）处理后台任务中心漏接项，串行实施。
- **路径缩写**：下文 `UI/` = `packages/studio_editor_ui/lib/`，`SCHED/` = `packages/studio_media_cache/lib/src/scheduler/`。

---

## 相对 R1 的修订摘要（闭合四方全部必须修改与建议）

1. **流式归档失败与取消终态映射（闭合跨端 #1、美术设计 #1、字幕导出 #4、音频 #2）**：`task_coordinator.dart:439-456` 在 `runScheduled` 闭包正常返回后会立刻调用 `scheduler.complete(job.jobId)`，R1 在 `runScheduled` 返回后再判断 `scheduler.fail` / `cancel` 属于死分支。R2 改为在闭包内区分终态：端口返回失败且非取消（`!outcome.ok && !signal.isCancelled && outcome.errorCode != 'ARCHIVE_CANCELLED'`）时抛出携带 `outcome` 的受控异常（`retryOnFailure: false`），使协调器在 `task_coordinator.dart:502` 如实记为 `failed`，由 `_run` 捕获并渲染面板失败态；结果为取消时在闭包返回前确保经协调器取消，不落入 `scheduler.complete`。T1/T2 新增归档失败在任务中心状态为 `failed` 的断言。
2. **运行中取消归档保留 `cancelling` 中间态（闭合美术设计 #2）**：运行中调用 `backgroundCoordinator.cancel(archiveJobId)` 后，`task_coordinator.dart:358-373` 会立刻以 `ScheduledTaskCanceledException` 结束 `runScheduled` 的 Future。R2 明确区分「排队中取消（端口未启动）→ 直接进 `cancelled`」与「运行中取消（端口 Future 已启动）→ 捕获 `ScheduledTaskCanceledException` 后保持 `_ArchiveUiPhase.cancelling` 并 `await` 在途端口 Future 结束后再切至 `cancelled`」，保护既有 `streaming_archive_panel_x33_20261227_test.dart:266-285` 并阻止端口 IO 并发重入。
3. **归档取消传播与导出抢占后取消（闭合字幕导出 #3、音频 #3）**：`BackgroundTaskCoordinator.cancel`（`task_coordinator.dart:269-275`）先同步取消令牌触发监听器，后调 `scheduler.cancel`，导致 R1 监听器内同步查调度器状态时仍看到 `running`；且导出抢占（`340-355`）会把旧令牌移出 `_inFlight` 并以 `STOPPED` 取消，此后任务中心取消不会再触发旧令牌监听。R2 改为：令牌监听按 `token.reason` 分流（`CANCELED`/`CANCELED_ALL` 立即调 `signal.cancel()`；`STOPPED`/`PAUSED_BY_THROTTLE` 不取消信号），恢复重入时对新令牌重新挂监听，同时在 `onProgress` 回调与端口 Future 结束时主动检查调度器任务状态与工程草稿/代次。T2 新增「先被导出抢占，再从任务中心取消」用例。
4. **本地 ASR / AI 改用纯 `medium` 任务类型、补抢占防重入与应用层互斥、失败标 `failed`、修订陈旧判定（闭合跨端 #2/#3、字幕导出 #2/#5/#6、音频 #1 及非阻塞建议）**：
   - 不再借用轻量级 `smartPreRender` 与 `captionDelivery`（二者在 `invalidation.dart:102-135` 会被编辑域自动取消，且在 `project_invalidation_bridge.dart:227-259` 被重排至 `apps/studio_demo/lib/main.dart:748-772` 注册的宿主 runner）。镜头切点检测改用 `aiMaskTracking`（`medium`），字幕翻译改用 `localAsr`（`medium`），均通过 `metadata['operation']` 与 `metadata['titleZh']` 区分；删除 R1「借用类型不改调度语义」的错误表述。
   - 六个闭包全部加入在途 Future 复用保护（`inFlightFuture`），导出抢占（`STOPPED` → `queued` → 重新拉起）或协作暂停恢复绝不二次启动外部进程；并在控制器上增加覆盖「外部 runner 实际启动 → runner Future 返回」全过程（含 `queued`/`paused` 抢占间隙）的应用层串行互斥，防止被抢占的旧进程（如写 `/tmp/studio-voice-enhance-workbench.wav` 的降噪）与高优先级新 AI 任务重叠。
   - 6 个 runner 返回失败（`!result.isOk` / `!result.available` / `!result.ok`）时在闭包内抛受控异常（`retryOnFailure: false`），使任务中心记为 `failed`，外层捕获保持既有 note 文案。
   - 输入参数（媒体路径、待翻译原文、`mattingBackgroundMode`、`voiceEnhancePresetId`）在点击登记时快照；不持有 `professionalPanelPreview` 的可变 Map 引用，而是按操作读取该操作自有的目标字段并立即序列化为不可变 JSON 指纹（`debugProfessionalJsonRoundTrips` 增量为 0）；同片段串行排队的两个不同 AI 任务（如 ASR 后接人像抠像）按各自操作字段基线独立校验并在写回时合并最新片段配置，不再互相误判陈旧；重复点击去重覆盖 `queued` / `running` / `paused`；明确 `clipId == 'none'` 的诚实处理。
5. **素材收纳与离线面板消除 `sourceProbe` 自取消并补全取消/代次检查点（闭合跨端 #4、字幕导出 #1/#7、音频 #4 及非阻塞建议）**：
   - `collectExternalMedia`（`workbench_session.dart:1550-1553`）、`putMedia`（`1690-1693`）和 `batchRelinkOfflineMedia`（`1835-1838`）会同步发出 `ChangeDomain.sourceMedia`，导致闭包内处于活跃态的 `sourceProbe` 被 `task_coordinator.dart:287-296` 自取消并触发桥接层重排。R2 严格沿用 `media_bin_panel.dart:445-492` 已验证的两阶段模式：在 `runScheduled` 闭包内只做异步探测/校验/文件复制（准备阶段），同步写回与 `notifyProjectChanged(sourceMedia)` 移至 `runScheduled` 正常返回之后执行（此时任务已是 `completed`，`project_invalidation_bridge.dart:230-235` 的 `wasActive` 为假，零自取消、零桥接重排）。
   - 补齐单个 `relink` / `replace` 在 `probe` 后、`_collectIfConfigured` 内外（含无收集器直返路径）和写入前，以及批量重链 `lister` 返回后与逐项处理前后的取消与 `boundDraftId`/`projectGeneration` 检查点，捕获 `ScheduledTaskCanceledException`；同步补上导出抢占在途 Future 复用保护，明确 `priority`、`estimatedBytes` 与 `userInitiated: true`。

---

## 一、现状核对（对照 `0baa0f34320c562d46f97fb856dfe7bf044a8cb5`）

### 1.1 统一调度器、协调器与失效桥接的既有机制

1. `BackgroundTaskCoordinator.runScheduled`（`SCHED/task_coordinator.dart:212-236`）登记请求并等待调度器准入至 `running` 后执行闭包；`retryOnFailure` 默认 `false`（`216`、`231-233`）。
2. `BackgroundTaskCoordinator.cancel`（`SCHED/task_coordinator.dart:269-275`）**先**同步调用 `active?.token.cancel('CANCELED')` 触发令牌监听器，**再**调用 `scheduler.cancel(jobId)`；`cancelAll`（`277-285`）以 `'CANCELED_ALL'` 取消所有在跑令牌。被取消或失效的排队/暂停任务在 `_syncWithScheduler` 的 `1b`（`358-373`）中**立即**以 `ScheduledTaskCanceledException` 结束 `runScheduled` 的 Future，不等待在途闭包结束。
3. 节流或导出抢占时，`_syncWithScheduler`（`SCHED/task_coordinator.dart:340-355`）对不再是 `running` 且不满足「`paused` 且 `supportsCooperativePause`」的任务移出 `_inFlight` 并以 `'PAUSED_BY_THROTTLE'` 或 `'STOPPED'` 取消令牌。用户导出排队/运行时，调度器对 `kind != exportRender` 给出 `EXPORT_ACTIVE_DEGRADED`（`SCHED/background_scheduler.dart:1001-1005`）并将未选中任务退回 `queued`（`1122-1131`）——即使设置了 `supportsCooperativePause: true`，退回 `queued` 仍会以 `'STOPPED'` 取消令牌。
4. `runScheduled` 闭包正常返回且令牌未取消时，协调器在 `task_coordinator.dart:439-456` **立即调用 `scheduler.complete(job.jobId)`** 后再 resolve Future；闭包抛出异常且 `retryOnFailure: false` 时，`task_coordinator.dart:491-509` 调用 `scheduler.fail(job.jobId, ...)` 并 reject Future。闭包在令牌以 `STOPPED` 取消后返回、而任务仍有效且回到 `queued` 时，`423-437` 不结束 completer；任务再次 `running` 时 `376-389` 会建新令牌并**再次启动同一闭包**。
5. 失效传播：`InvalidationPolicy.doesDomainAffectKind`（`SCHED/invalidation.dart:97-142`）对轻量级类型（`sourceProbe`、`smartPreRender`、`captionDelivery`，`SCHED/task_kind.dart:28-43, 131-137`）启用自动取消与重排：`ChangeDomain.sourceMedia`（`140`）影响除 `captionDelivery` 外的所有类型；`videoEffect`/`audioGain`/`clipRange` 影响 `smartPreRender`；`captionTextOrStyle` 影响 `captionDelivery`。`coordinator.invalidateByDomain`（`task_coordinator.dart:287-296`）会取消活跃的受影响轻量任务，`ProjectInvalidationBridge`（`SCHED/project_invalidation_bridge.dart:227-259`）会以新指纹重新 `enqueue` 并落到 `apps/studio_demo/lib/main.dart:748-772` 注册的宿主 runner。相反，`medium` 级任务在默认策略（`autoRescheduleMediumOnIdle = false`，`invalidation.dart:79`）下**不会**被自动取消或桥接重排；且宿主未为任何 AI `medium` 类型注册默认 runner。

### 1.2 流式归档绕开调度准入，取消与终态回写脱节

1. `_StreamingArchivePanelState._run`（`UI/streaming_archive_panel.dart:211-326`）在 `233-248` 直接 `scheduler.enqueue` 后立刻在 `274-290` `await port.unpack/pack`，不等待调度器准入；且 `port.pack/unpack` 失败或取消时返回 `WorkbenchArchiveUiOutcome(ok: false, ...)` 而不抛异常（`274-296`）。
2. `297-313` 的手工回写在任务非 `running` 时会把成功归档误标为取消；`_cancel`（`328-336`）只调 `_signal.cancel()` 并置为 `_ArchiveUiPhase.cancelling`，与任务中心取消互不联动；既有测试 `streaming_archive_panel_x33_20261227_test.dart:266-285` 断言取消后在端口 Future 完成前 `cancelButtonKey` 仍存在且处于禁用态（`cancelling`）。
3. 同一会话可在素材库（`UI/media_bin_panel.dart:724-730`）与交接面板（`UI/cross_device_project_handoff_panel.dart:918-924`）同时挂载两个归档面板；`_run` 未校验 `boundDraftId` 与 `projectGeneration`，切工程后迟到解包仍触发 `onUnpacked`（`323-325`）。

### 1.3 桌面端本地 ASR 与 5 项 AI 能力绕开调度器，且缺少互斥与防陈旧写回

1. 六个入口与结果判定字段：
   - `runLocalWhisperAsr`（`UI/professional_workbench_controller.dart:5309-5441`）：`5323-5325` `await asrTranscriber.transcribe`；失败判定 `!result.isOk`（`5327`）；`5417-5431` 写入 `clipId`。
   - `runLocalVisionTrack`（`5477-5534`）：`5491-5493` `await visionTracker.track`；失败判定 `!result.available`（`5495`）；`5513-5528` 写入 `clipId`。
   - `runLocalPortraitMatte`（`5536-5589`）：`5548` 读控制器字段 `mattingBackgroundMode`；`5559-5561` `await portraitMatter.matte`；失败判定 `!result.available`（`5563`）；`5573-5587` 写入 `clipId`。
   - `runLocalVoiceEnhance`（`5601-5650`）：`5614` 读控制器字段 `voiceEnhancePresetId`；`5618-5624` `await voiceEnhancer.enhance`（底层进程写固定临时路径 `/tmp/studio-voice-enhance-workbench.wav`）；失败判定 `!result.ok`（`5626`）；`5636-5648` 写入 `clipId`。
   - `runLocalSceneCutDetect`（`5729-5797`）：无媒体路径时 `5742-5770` 同步示例分支；有路径时 `5774-5776` `await sceneCutDetector.detect`；失败判定 `!result.available`（`5778`）；结果写控制器字段 `sceneCutResult`/`sceneCutSplitPlan`（`5777`、`5785-5791`）。
   - `runLocalCaptionTranslate`（`5799-5885`）：`5837` `await captionTranslator.translate`；失败判定 `!result.ok`（`5839`）；结果写待确认候选 `pendingCaptionTranslation`/`pendingCaptionTranslationClipId`（`5872-5878`）。
2. `clipId` 在无片段时返回 `'none'`（`2272-2274`）；六个方法在 `await` 后均重新读取 `clipId`/`config`，未记录开始时的草稿、代次与目标片段。六个本地进程实现均用 `Process.run(...).timeout(...)`，进程启动后无法从 Dart 侧中途终止。不可用路径均在 `await` 前直接返回。

### 1.4 批量外部素材收纳与离线素材面板未接入调度器

1. `MediaBinPanel._collectExternalMedia`（`UI/media_bin_panel.dart:495-505`）直接 `await session.collectExternalMedia`；对照同文件已接入调度器的单条重链 `_relink`（`445-492`），后者将异步探测/收集放在 `runScheduled` 内，将同步 `session.relinkMedia` 放在 `runScheduled` 正常返回之后（`486-491`），避开了 `sourceMedia` 自取消。
2. `OfflineMediaRelinkPanel._confirm`（`UI/offline_media_relink_panel.dart:201-304`）的三种操作（`relink` `216-241`、`replace` `242-267`、`batchDirectory` `268-287`）均绕开调度器；`_collectIfConfigured`（`162-178`）在无收集器时直接返回、且 `isCancelled` 未检查任务令牌与 `projectGeneration`。
3. `collectExternalMedia`（`UI/workbench_session.dart:1491-1561`）与 `batchRelinkOfflineMedia`（`1763-1845`）末尾均同步执行 `_pushUndo()` 与 `notifyProjectChanged(domain: ChangeDomain.sourceMedia)`（`1550-1553`、`1835-1838`），且 `batchRelinkOfflineMedia` 尚无 `isCancelled` 参数。

### 1.5 保持独立的路径与既有测试（不得破坏）

- **保持独立**：草稿自动保存（`DraftSaveScheduler`，`UI/draft_save_scheduler.dart:1-3`）为持续防抖持久化；模型包传输在现役桌面/Web 壳均为不可用代理（`UI/shell_panel_host.dart:120-124`，`apps/studio_demo/lib/main.dart` 未传入 `packTransferDelegate`）；`LinuxEditorAIActionRunner` 在 `0baa0f34` 不存在。
- **既有回归测试**：`streaming_archive_panel_x12_20261225_test.dart`、`streaming_archive_panel_x33_20261227_test.dart`（含 `196-285`）、`group_a_step2_portability_autosave_20261228_test.dart`（T13/T14/T15/T18）、`group_a_step2_relink_panel_r4_20261228_test.dart`、`offline_media_relink_panel_x14_20261225_test.dart`、`media_bin_asset_lifecycle_m6_20261225_test.dart`、`capability_d6_caption_20261228_test.dart`、`u3_workbench_coverage_and_bypass_guard_20261224_test.dart`、`group_a_step3_t22_t23_workbench_20261228_test.dart`、`background_task_b2_workbench_test.dart`、`background_task_b3_task_center_test.dart`、`background_task_b4_e2e_workbench_test.dart`、`background_task_center_panel_m37_20261226_test.dart`、`packages/studio_media_cache/test/group_a_step3_t20_t21_t22_scheduler_20261228_test.dart`。

---

## 二、方案设计

共同约定：所有新增任务均先调用 `session.ensureBackgroundSchedulerReady()`，再经 `session.professional.backgroundCoordinator.runScheduled` 执行；`fingerprint` 带 `nowUtc.microsecondsSinceEpoch` 避免去重合并；`userInitiated: true`；`retryOnFailure: false`；`supportsCooperativePause: true`。

统一辅助判断「真实取消 vs 抢占停止」：
- `isTrueCancelReason(String? reason)`：仅 `reason == 'CANCELED' || reason == 'CANCELED_ALL'` 为真实取消；`'STOPPED'` 与 `'PAUSED_BY_THROTTLE'` 属于导出抢占或节流暂停，**不是**用户取消。
- `isJobCanceledOrStale(scheduler, jobId, startDraftId, startGeneration)`：当 `scheduler.job(jobId)` 为 `null`、状态为 `canceled`、`!scheduler.isJobCurrent(job)`、`session.boundDraftId != startDraftId` 或 `session.projectGeneration != startGeneration` 时为真。

### 2.1 流式归档完整接入调度准入、取消互通与终态映射

1. **前置检查与重复启动保护**：`_run` 保留 `212-226` 的端口缺失与未应用面板会话拒绝（`ARCHIVE_UNAPPLIED_PANEL_SESSION`）；并将重复启动拦截从 `_phase == _ArchiveUiPhase.running` 扩大为 `_phase == _ArchiveUiPhase.running || _phase == _ArchiveUiPhase.cancelling`（含等待调度阶段），防止旧端口 IO 未收尾时重入。
2. **登记与准入前状态**：记录 `startDraftId = session.boundDraftId`、`startGeneration = session.projectGeneration`，创建 `signal`，登记 `BackgroundMediaJobRequest`（`kind: BackgroundTaskKind.projectArchive`，`priority: MediaJobPriority.playheadDirtyPrerender`，`estimatedBytes: 1024 * 1024`，`userInitiated: true`，`writeLocks: const {'archive:write'}`，`metadata: {'operation': unpack ? 'unpack' : 'pack', 'titleZh': unpack ? '解包工程归档' : '打包工程归档'}`），通过 `onJobEnqueued` 保存 `_activeJobId`。准入前界面显示「等待调度」文案（徽章不写「打包中/解包中」），取消按钮可用，**不调用端口、不读 `toCommittedProjectJson()`**。
3. **准入后与导出抢占防重入**：闭包外持有一个可空局部变量 `Future<WorkbenchArchiveUiOutcome>? inFlightPortFuture`。
   - 首次准入时先检查真实取消与草稿/代次；若已取消则不调用端口，确保任务取消后抛出 `ScheduledTaskCanceledException`。
   - 否则读取 `toCommittedProjectJson()` / `runtimeSourcePathsForArchive()` 并启动 `inFlightPortFuture = port.pack/unpack(...)`。
   - 若运行中发生导出抢占（`STOPPED` → 退回 `queued` → 导出结束后协调器以新 `BackgroundTaskContext` 再次进入闭包），闭包**只给新 `context.cancellationToken` 重新挂载监听**，直接 `await inFlightPortFuture`，**绝不二次调用端口**。
4. **取消传播（闭合时序与抢占后取消）**：
   - **面板取消按钮 `_cancel`**：仅在运行/等待调度态有效；若已有 `_activeJobId`，调用 `backgroundCoordinator.cancel(_activeJobId!)`；同时保留 `signal.cancel()`；若端口已启动（`inFlightPortFuture != null`）则切入 `_ArchiveUiPhase.cancelling`（保持 `cancelButtonKey` 禁用可见）。
   - **令牌监听器**：每次进入闭包时在当前 `context.cancellationToken.addListener` 中检查 `context.cancellationToken.reason`：仅当 `isTrueCancelReason(reason)`（`CANCELED`/`CANCELED_ALL`）时**立即**调用 `signal.cancel()`（并在已启动且 `mounted` 时更新为 `cancelling`）；收到 `STOPPED`/`PAUSED_BY_THROTTLE` 时**不**取消 `signal`。
   - **主动轮询检查（兜底抢占间隙取消）**：在 `onProgress` 回调与 `inFlightPortFuture` 结束时，主动调用 `isJobCanceledOrStale(...)`；一旦发现任务在抢占期间已从任务中心取消或工程已切换，立即调用 `signal.cancel()`。
5. **闭包内终态映射（杜绝失败/取消误记为 `completed`）**：删除 `297-313` 的手工 `complete/fail/cancel` 回写，全部交给 `runScheduled` 闭包的返回值/异常驱动：
   - **取消**：`outcome` 返回后若 `signal.isCancelled || outcome.errorCode == 'ARCHIVE_CANCELLED' || isJobCanceledOrStale(...)`，若任务仍活动则先调用 `backgroundCoordinator.cancel(archiveJobId)`（确保绝不进入 `task_coordinator.dart:443` 的 `scheduler.complete`），再抛出 `ScheduledTaskCanceledException`。
   - **失败**：若 `!outcome.ok`（且非取消），在闭包内抛出私有受控异常 `_ArchiveOutcomeFailureException(outcome)`（`retryOnFailure: false`），使 `task_coordinator.dart:502` 将任务置为 `failed`。
   - **成功**：仅当 `outcome.ok` 且未取消/未切工程时正常返回 `outcome`，由协调器置为 `completed`。
6. **`_run` 异常收尾与 `cancelling` 中间态保护**：
   - 捕获 `_ArchiveOutcomeFailureException`：若 `mounted` 则切至 `_ArchiveUiPhase.failed` 并展示 `e.outcome`。
   - 捕获 `ScheduledTaskCanceledException`：
     - 若 `inFlightPortFuture == null`（排队期间被取消，端口从未启动），直接切至 `_ArchiveUiPhase.cancelled`；
     - 若 `inFlightPortFuture != null`（运行中被取消，协调器立即 reject 但端口 IO 仍在收尾），确保 `signal.cancel()`、保持 `_ArchiveUiPhase.cancelling`（维持 `x33:266-285` 的禁用取消按钮断言），`await inFlightPortFuture`（捕获异常）结束后再切至 `_ArchiveUiPhase.cancelled`。
7. **迟到解包结果、`dispose` 与双面板互斥**：解包成功仅在 `mounted && !signal.isCancelled && boundDraftId == startDraftId && projectGeneration == startGeneration` 时调用 `onUnpacked`，否则面板提示「工程已切换，本次解包结果已丢弃」。`dispose` 中调用 `_signal?.cancel()` 并在 `_activeJobId` 仍活动时调用 `backgroundCoordinator.cancel(_activeJobId!)`。两个归档面板共用 `writeLocks: {'archive:write'}`，同一时间仅准入一个。

### 2.2 本地 ASR 与 5 项 AI 能力接入统一调度、应用层互斥与防陈旧写回

1. **不可用与同步分支**：六个方法保留 `await` 前的不可用、缺路径检查及 `runLocalSceneCutDetect` 无路径示例分支，行为与文案不变，不登记任务。
2. **纯 `medium` 类型映射（不借用轻量级类型，不新增枚举）**：

| 操作 | `BackgroundTaskKind` | `metadata['operation']` | `metadata['titleZh']` | 资源与成本级 |
|---|---|---|---|---|
| 本地 Whisper 识别 | `localAsr` | `local_whisper_asr` | `本地 Whisper 识别` | `medium` / `gpuOrNeural` |
| 视觉主体追踪 | `aiMaskTracking` | `vision_track` | `视觉主体追踪` | `medium` / `gpuOrNeural` |
| 人像抠像 | `aiCutout` | `portrait_matte` | `人像抠像` | `medium` / `gpuOrNeural` |
| 语音降噪 | `aiDenoise` | `voice_enhance` | `语音降噪` | `medium` / `gpuOrNeural` |
| 镜头切点检测 | `aiMaskTracking` | `scene_cut_detect` | `镜头切点检测` | `medium` / `gpuOrNeural` |
| 字幕翻译 | `localAsr` | `caption_translate` | `字幕翻译` | `medium` / `gpuOrNeural` |

   六项请求统一设置：`priority: MediaJobPriority.selectedHighResProxy`、`estimatedBytes: 1024 * 1024`、`userInitiated: true`、`targetClipId: startClipId`、`writeLocks: const {'professional:ai-write'}`、`supportsCooperativePause: true`、`retryOnFailure: false`。因为六项均为 `medium` 成本级且宿主（`apps/studio_demo/lib/main.dart:748-772`）未注册对应的默认 runner，`InvalidationPolicy.defaults` 绝不会在编辑域变更时将其自动取消或重排至宿主 runner。
3. **重复点击去重**：同一 `metadata['operation']` 对同一 `startClipId` 已有 `status.isActive`（含 `queued`、`running`、`paused`）任务时，直接返回并在对应 note 写「已在后台任务中，请等待或在任务中心取消」，不重复登记。
4. **点击时输入快照与 `clipId == 'none'` 处理**：
   - 登记前（点击时刻）立即快照本次输入：`startClipId = clipId`、`startDraftId = session.boundDraftId`、`startGeneration = session.projectGeneration`、目标 `mediaPath`、待翻译原文、`startMattingBackgroundMode = mattingBackgroundMode`、`startVoiceEnhancePresetId = voiceEnhancePresetId`，避免排队期间用户修改参数导致 runner 处理另一份输入。
   - 当时间线无片段（`startClipId == 'none'`，`controller.dart:2274`）时，写回校验要求目标片段仍存在于时间线（`session.clips.any((c) => c.id == startClipId)`）；若无片段可写，诚实丢弃并在 note 写明「时间线无目标片段，结果未写入」（不向幽灵键 `'none'` 写入专业数据）。
5. **导出抢占防重入 + 应用层串行互斥**：
   - 每个任务闭包外持有局部变量 `Future<TResult>? inFlightRunnerFuture`：若导出抢占（`STOPPED` → `queued`）或协作暂停结束后协调器重入闭包，直接 `await inFlightRunnerFuture`，**绝不二次调用外部进程 runner**。
   - 控制器维护应用层串行互斥链 `_localAiMutexTail`，覆盖**「外部 runner 实际启动 → runner Future 结束（`finally` 释放）」全过程**（跨过调度器的 `queued`/`paused` 抢占间隙）。即使某项 AI（如写 `/tmp/studio-voice-enhance-workbench.wav` 的语音降噪）被导出抢占退回 `queued` 并释放了调度器 `writeLocks`/`gpuOrNeural`，导出结束后即使有更高权重的 AI（如 `localAsr` 权重 60 > `aiDenoise` 权重 50）先获准入，也必须等前一个在途进程返回后才启动新进程，保证外部进程与临时文件零重叠、同一任务只执行一次且最多写回一次。
   - 获取应用层互斥后、真正调用 runner 前，再次检查真实取消与草稿/代次；若排队或等锁期间已取消/切工程，直接跳过调用 runner。
6. **失败终态映射**：在闭包内若 runner 返回失败（ASR `!result.isOk`、视觉/抠像/切点 `!result.available`、降噪/翻译 `!result.ok`），抛出私有受控异常 `_LocalAiRunnerFailedException(result)`（`retryOnFailure: false`），使任务中心如实标为 `failed` 而非 `completed`；外层捕获该异常并按既有格式写入失败 note。
7. **防陈旧写回（不可变指纹 + 兼容同片段排队的多项 AI）**：
   - **禁止**持有 `session.professionalPanelPreview` 的可变 Map 引用。读取 `session.professionalPanelPreview` 中 `startClipId` 的**仅当前操作自有字段**后，立即用 `jsonEncode` 生成不可变字符串指纹（不读 `session.professionalData`，`debugProfessionalJsonRoundTrips` 增量为 0）。
   - 为避免同片段串行排队的两个不同 AI 任务（例如先跑 ASR，再排队人像抠像）互相误判陈旧：
     - **操作自有字段基线**在「获取应用层互斥后、启动 runner 前」拍摄（此时前序已完成的 AI 写入已落盘），且仅覆盖本操作自有/依赖的字段集合：ASR 比对 `asrWords`/`asrLanguage`/`asrModel`；视觉追踪比对 `vision*`；人像抠像比对 `matting*` 与 `mattingBackgroundMode`；语音降噪比对 `voiceEnhance*` 与 `voiceEnhancePresetId`；镜头切点比对目标片段的 `assetId`/`sourceInUs`/`durationUs`；字幕翻译比对目标片段的源字幕文本。
     - 写回前必须同时满足：① 非真实取消（`!isTrueCancelReason(token.reason)` 且 `!isJobCanceledOrStale(...)`）；② `boundDraftId == startDraftId` 且 `projectGeneration == startGeneration`；③ `startClipId` 仍存在于 `session.clips`；④ 当前选中 `clipId == startClipId`（与既有交互一致，切走目标片段不静默写回）；⑤ 目标片段的本操作自有字段指纹与启动 runner 前一致（且抠像/降噪的控制器参数未变）。
     - 满足时写回以**最新** `startClipId` 片段配置为底合并本操作自有字段（`...latestClipConfig, <own fields>`），因此同片段先 ASR 后抠像两者结果完整合并、互不覆盖；若用户在运行期间手动改了同操作字段、切换了片段/草稿或从任务中心取消，则丢弃结果并在对应 note 诚实写明原因。
   - ASR 的 `pendingAsrWordsClipId`/`pendingAsrPrimaryClipId`、翻译的 `pendingCaptionTranslationClipId` 与切点的 `sceneCutSplitPlan` 均绑定 `startClipId`。排队中取消捕获 `ScheduledTaskCanceledException`，不调用 runner，note 写已取消。

### 2.3 批量外部素材收纳与离线素材面板接入调度（两阶段无自取消）

1. **两阶段拆分（杜绝 `sourceProbe` 自取消与桥接重排）**：严格沿用 `UI/media_bin_panel.dart:445-492` 模式：
   - `UI/workbench_session.dart` 新增只做异步准备、**不调用 `_pushUndo()` 与 `notifyProjectChanged`** 的准备方法及对应同步提交方法（原有 `collectExternalMedia` 与 `batchRelinkOfflineMedia` 保留原签名，内部依次调用准备 + 提交，零破坏既有调用方与 T13/T14）：
     - `prepareExternalMediaCollection(collector, {isCancelled})` + `commitExternalMediaCollection(prepared)`；
     - `prepareBatchRelinkOfflineMedia({candidatePaths, probe, collectMedia, isCancelled})` + `commitBatchRelinkOfflineMedia(prepared)`。
   - 所有新增调度请求均在 `runScheduled` 闭包内**仅执行异步准备**（探测、校验、目录枚举、文件复制），闭包正常返回后任务进入 `completed`；**随后在 `runScheduled` 之外**再执行同步提交（`commitExternalMediaCollection` / `session.relinkMedia` / `session.replaceMedia` / `commitBatchRelinkOfflineMedia`）。同步提交发出的 `ChangeDomain.sourceMedia` 仅面对已 `completed` 的任务，`project_invalidation_bridge.dart:230-235` 的 `wasActive` 为假，**零自取消、零桥接重排**。
2. **统一请求参数与导出抢占防重入**：
   - `MediaBinPanel._collectExternalMedia` 与 `OfflineMediaRelinkPanel._confirm` 三种操作（`relink` / `replace` / `batchDirectory`）统一登记：`kind: BackgroundTaskKind.sourceProbe`、`priority: MediaJobPriority.playheadDirtyPrerender`、`estimatedBytes: 256 * 1024`、`userInitiated: true`、`supportsCooperativePause: true`、`retryOnFailure: false`，`metadata['titleZh']` 分别为「收纳工程素材」「重新链接素材」「替换素材」「批量同目录重链」。
   - 四个闭包均带 `inFlightFuture` 复用保护：导出抢占（`STOPPED` → `queued` → 重新拉起）时复用同一个在途准备 Future，不丢弃已复制进度、不从头重跑。
3. **全路径取消与 `projectGeneration` 检查点**：定义取消谓词 `isCanceled() => !mounted || session.boundDraftId != startDraftId || session.projectGeneration != startGeneration || isTrueCancelReason(context.cancellationToken.reason) || isJobCanceledOrStale(...)`，覆盖全部检查点：
   - **批量外部素材收纳（`MediaBinPanel._collectExternalMedia`）**：闭包开始、每个候选项开始前、`collector(..., isCancelled: isCanceled)` 回调内、每项收集完成后；`runScheduled` 返回后、`commitExternalMediaCollection` 前再次核对 `mounted && boundDraftId == startDraftId && projectGeneration == startGeneration`。
   - **单个重链与替换（`OfflineMediaRelinkPanel._confirm` `relink`/`replace`）**：① `probe` 之前；② `probe` 返回后（校验与 `_collectIfConfigured` 之前）；③ `_collectIfConfigured` 接收可选 `bool Function()? isCancelled` 并传入 `collector`，且在无收集器直返后也立即校验 `isCanceled()`；④ `runScheduled` 返回后、`session.relinkMedia` / `session.replaceMedia` 之前核对 `mounted && boundDraftId == startDraftId && projectGeneration == startGeneration`。
   - **批量同目录重链（`OfflineMediaRelinkPanel._confirm` `batchDirectory`）**：① `lister` 之前；② `lister` 返回后（进入 `prepareBatchRelinkOfflineMedia` 之前）；③ 每个离线条目开始前、`collector` 的 `isCancelled` 内、每项收集返回后；④ `runScheduled` 返回后、`commitBatchRelinkOfflineMedia` 之前核对草稿与代次。
   - 任一检查点命中取消即在闭包内提前返回/抛 `ScheduledTaskCanceledException`，外层捕获 `ScheduledTaskCanceledException` 后给出取消提示，不写入、不记撤销步骤；宿主收集器单文件复制本身的响应能力保持既有诚实边界。

### 2.4 任务中心展示与诚实边界

- **展示**：所有新增任务均以 `metadata['titleZh']`（有目标片段时附 `targetClipId`）出现在任务中心，真实展示 `queued`（含 `EXPORT_ACTIVE_DEGRADED`）、`running`、`paused`、`completed`、`failed`、`canceled`；取消沿用 `UI/background_task_center_panel.dart:773-778`，不新增按钮。
- **诚实边界**：草稿自动保存（`DraftSaveScheduler`）与未接入产品壳的模型包传输保持独立；外部进程类 runner 不能中途终止，归档取消为协作式，单文件收集取消最多等待当前文件结束；不宣称 Web 端具备本地 ASR/AI 或本地归档能力，不宣称真机或真实浏览器已验收。

---

## 三、Undo / Redo 与性能语义

- 登记、排队、抢占重入、失败、取消、丢弃陈旧结果均不写文档、不进入撤销栈。
- 有效写回各记既有的 1 步：ASR/视觉/抠像/降噪的 `commitProfessional`；`commitExternalMediaCollection`、`commitBatchRelinkOfflineMedia` 的单次 `_pushUndo`；`relinkMedia`/`replaceMedia`；翻译确认仍由 `confirmPendingCaptionTranslation` 记 1 步。不会出现「撤销一次只撤回半批收纳」。
- 耗时：AI 操作的字段基线仅从 `professionalPanelPreview` 读取目标片段的自有字段并序列化为不可变指纹，`debugProfessionalJsonRoundTrips` 增量为 0；不在播放或时间线重建热路径新增工作。

---

## 四、跨端与 Web 兼容边界

- 全部改动位于 `packages/studio_editor_ui` 纯 Dart/Flutter 文件，不导入 `dart:io`、`package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart`。
- Web 端注入 `Unavailable*` runner 时六项 AI 在登记前返回，不产生任务；无归档端口时不产生任务；Web 逻辑相对路径下的收纳与批量重链保持 T15 期望。

---

## 五、严格文件边界（4/4 审核通过后才改）

### 产品代码（5 个文件，均为修改）
1. `packages/studio_editor_ui/lib/streaming_archive_panel.dart`：`_run` 接入 `runScheduled` 准入、`inFlightPortFuture` 防重入、令牌原因分流与进度轮询取消传播、闭包内失败/取消终态映射、运行中取消保留 `cancelling` 态、迟到解包丢弃、`dispose` 取消。
2. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`：六项 `runLocal*` 改用纯 `medium` 类型接入 `runScheduled`、点击时输入快照、`inFlightRunnerFuture` 防重入、应用层串行互斥、失败标 `failed`、操作自有字段不可变指纹防陈旧写回、`queued/running/paused` 重复点击去重。
3. `packages/studio_editor_ui/lib/media_bin_panel.dart`：仅 `_collectExternalMedia` 接入两阶段 `runScheduled`、抢占防重入与取消/代次检查。
4. `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`：`_confirm` 三种操作接入两阶段 `runScheduled`、抢占防重入、`_collectIfConfigured` 与全路径取消/代次检查、捕获 `ScheduledTaskCanceledException`。
5. `packages/studio_editor_ui/lib/workbench_session.dart`：拆分 `prepareExternalMediaCollection`/`commitExternalMediaCollection` 与 `prepareBatchRelinkOfflineMedia`/`commitBatchRelinkOfflineMedia`（保留既有方法兼容签名并透传可选 `isCancelled`）。

### 定向测试（1 个文件，新增）
6. `packages/studio_editor_ui/test/group_a_bg_tasks_hardening_20261230_test.dart`（T1–T8）。

### 明确不改的文件
- `packages/studio_media_cache/`、`packages/studio_store/`、`apps/`、`native/`。
- `UI/background_task_center_panel.dart`、`UI/phase6_workbench_panels.dart`、`UI/draft_save_scheduler.dart`、`UI/model_pack_transfer.dart`、`UI/model_pack_manager.dart`、`UI/cross_device_project_handoff_panel.dart`。
- 所有既有测试文件。`docs/plans/HANDOFF.md` 在编码与复核完成后再单独更新。

### 与「组 A 补强（一）」的顺序
本切片**串行在「组 A 补强（一）」编码、复核并推送之后**开始，以届时的远端顶端为新基线重新核对 `UI/workbench_session.dart` 与 `UI/professional_workbench_controller.dart` 的行号，再编码。

---

## 六、定向测试矩阵（4/4 通过并编码后实跑）

- **T1（归档准入与失败终态）**：登记排队中的用户导出后点击打包，断言端口未调用、归档任务为 `queued` 且等待原因为 `EXPORT_ACTIVE_DEGRADED`；导出不再阻塞后端口调用一次，成功后任务为 `completed`；端口返回 `ok: false`（非取消）时，断言面板显示失败且任务中心状态为 `failed`（非 `completed`）。两归档面板并发发起时第二个在第一个结束前不调用端口。
- **T2（归档取消互通、`cancelling` 态与抢占后取消）**：① 运行中从任务中心取消，断言 `cancelSignal.isCancelled` 立即为真、端口未结束前保持 `cancelling` 态且禁用取消按钮、端口结束后进入 `cancelled`；② 运行中点面板取消，断言任务中心为 `canceled`；③ 排队中从任一侧取消，断言端口从未调用并直接进 `cancelled`；④ **运行中先被用户导出抢占（`STOPPED`），再在抢占期间从任务中心取消**，断言进度回调触发 `signal.cancel()` 且任务最终为 `canceled`。
- **T3（归档抢占防重入与迟到解包）**：归档运行中开始用户导出，导出结束后归档继续完成，断言端口只被调用一次、不因抢占被取消；解包运行中切换草稿或递增 `projectGeneration`，断言 `onUnpacked` 未被调用。
- **T4（ASR/AI 调度、抢占防重入、应用层互斥与失败终态）**：用可控 Future 假 runner 调用六项方法，断言任务中心出现对应 `medium` 任务、重复点击（`queued`/`running`/`paused`）不重复登记、导出排队/运行中不调用 runner、runner 返回失败时任务中心记为 `failed`；**运行中某 AI 任务（如降噪）被导出抢占后，导出结束再启动另一高优先级 AI 任务（如本地 Whisper）**，断言底层 runner 绝不重叠、被抢占任务只启动一次且只写回一次。
- **T5（防陈旧写回与同片段串行多 AI 合并）**：① ASR 运行中分别切换选中片段、切换草稿、手动修改 ASR 字段、从任务中心取消，断言专业数据与撤销栈不变、note 写明丢弃原因；② **同片段连续发起 ASR 与人像抠像**，断言 ASR 写入后抠像正常完成并合并写入，互不误判陈旧；③ 其余五项各覆盖至少一种陈旧情形，且验证 `debugProfessionalJsonRoundTrips` 增量为 0；④ 正常完成写入 `startClipId` 并记 1 步，撤销可还原。
- **T6（两阶段收纳与离线面板无自取消）**：批量收纳、单个重链、替换、批量同目录重链均登记 `sourceProbe`；① 正常完成各记既有 1 步，且任务中心无自取消、无桥接重排出的多余任务；② 分别在 `probe` 后、`_collectIfConfigured` 中/后、`lister` 后及写入前从任务中心取消或递增 `projectGeneration`，断言不写入、不记撤销步骤；③ 运行中被导出抢占后恢复，断言不重复启动收集器。
- **T7（不可用与 Web 边界）**：未注入本地 runner 时六项保持原不可用说明且不登记任务；无归档端口时不登记任务；静态断言修改的 5 个产品文件不导入 `dart:io`、`package:studio_editor_ui/studio_editor_ui.dart` 或 `package:studio_sdk/studio_sdk.dart`。
- **T8（既有回归）**：重跑 1.5 列出的全部归档（含 `x33`）、第二步收纳与重链、D6 字幕、u3 守卫和第三步后台任务回归测试；对修改的 5 个产品文件与新增测试执行静态分析。

---

## 七、明确不做与共同约束

- 不修改调度器与协调器本身；不新增 `BackgroundTaskKind`。
- 不让外部进程类 runner 支持中途终止；不伪造底层取消。
- 草稿自动保存与模型包传输不接入后台任务中心（见 2.4）。
- 不处理「组 A 补强（一）」范围内的 Undo / Redo 与深拷贝问题。
- 不恢复已暂停测试：组 A 全量测试与组 B 六端全量可视化交互测试继续暂停。
- 不自动编码、不合入 `main`：本 R2 规划须经 **字幕导出、音频、跨端、美术设计 4/4 审核同意** 后，方可进入编码与测试阶段。
