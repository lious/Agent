# 组 B 规划：D7 切换工程时清除渲染队列（R3）

- **日期**：2026-12-29（Asia/Shanghai，UTC+8）
- **负责助手**：啾啾起草（R3，针对 R2 复审修订，待字幕导出、音频、跨端、美术设计复审）
- **基线**：`origin/feat/studio-foundation-20261125` = `9d62a40c51d8da6fccf0ede37f601cd141dd11f7`（R2 规划提交；产品代码仍与 `7cb235114cf308ca5082c718f18d1209b922783a` 一致；`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`，不合入 `main`）
- **前稿**：R1 为 `docs/plans/group-b-d7-render-queue-project-switch-20261229.md`，远端 `fc5ab928`。字幕导出、音频、跨端、美术设计均不同意 R1。R2 为 `docs/plans/group-b-d7-render-queue-project-switch-20261229-r2.md`，远端 `9d62a40c`。跨端、音频同意 R2。字幕导出不同意 R2，要求解包失败回滚时恢复这次解包开始前的迁移阻止标记，不要一律设回假。美术设计不同意 R2，要求同一草稿再次打开且工程根从解包目录改回该草稿自己的根时，清空内存队列并恢复该草稿自己的队列，同时处理迁移阻止标记。
- **状态**：**R3，待四方复审**。只修订规划，未改产品代码。齐 4/4 同意之前不编码。
- **前置依据**：`docs/plans/HANDOFF.md`（组 B 实施顺序第 6 项、已知遗留缺口第 1 条）、`docs/plans/capability-d7-interchange-render-20261228-r3.md`（P-025）、`docs/studio/DEVELOPMENT-PROCESS.md`。
- **产品目标**：对齐专业非线性编辑工作台的多工程隔离体验，在桌面与 Web 宿主中切换工程/草稿时彻底清除上一工程的内存渲染队列与伴随状态，杜绝将前一个工程的渲染任务写入后一个工程的已保存队列，同时防止快速切换或导出执行中的异步回调污染新工程。

---

## 一、现状核对（对照远端 `fc5ab928` / 产品代码 `7cb23511` 源码）

### 1.1 `RenderQueueManager` 缺少清空方法（`studio_interchange`）

- `packages/studio_interchange/lib/src/render/render_queue.dart:1-5` 无 `dart:io` 依赖，桌面与 Web 共用。
- `RenderQueueManager`（`92-310` 行）维护 `_jobs`、`_listeners`、`_sequence`、`_id`（`96-99` 行），但**没有 `clear()` 或 `reset()` 方法**。
- `ProfessionalWorkbenchController` 持有 `final queue = exchange.RenderQueueManager();`（`packages/studio_editor_ui/lib/professional_workbench_controller.dart:841`），并在构造函数中把同一个 `queue` 实例注入 `ProjectInvalidationBridge(..., renderQueue: queue, ...)`（`390-395` 行）且注册了持久化监听 `queue.addListener(_onRenderQueueChanged)`（`402` 行），因此不能在外部简单替换引用，必须由 `RenderQueueManager` 原地清空。

### 1.2 切换工程复用同一个 `session`，`bindDraft` 未清理渲染队列

- `StudioDesktopShellApp` 在整个生命周期复用同一个 `DesktopWorkbenchSession` 及 `session.professional`（`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:456`）。
- 切换草稿、打开工程或新建模板/工程均经 `openWorkbench` -> `_performOpenWorkbench`（`studio_desktop_shell_app.dart:790-891`、`937`、`1016`、`1160`、`1171`、`1268`、`1280`）。
- `_performOpenWorkbench` 在 `822` 行调用 `session.bindDraft(draftId: draft.id, ...)`：
  - `workbench_session.dart:4578-4625` 在 `boundDraftId != draftId` 时重置时间线、媒体、撤销栈与后台任务代际，但在 `4585` 行只调用了 `professional.clearInputs()`。
  - `professional_workbench_controller.dart:2198-2201` 中 `clearInputs()` **仅清空 `pixels` 与 `pcm`**，完全没有清理：
    - `queue`（`841` 行）
    - `jobCache`（`843` 行）、`jobResults`（`844` 行，导出侧栏 `export_rail_taskbar.dart:100-107` 直接渲染它）
    - `_cancelRequested`（`845` 行）、`interruptedJobIds`（`852` 行）、`_clearedJobIds`（`853` 行）
    - `_exportContentAtEnqueue`（`409` 行）、`exportTimelineClone`（`1172` 行）
  - `_cancelOldProjectTasksAndAdvanceGeneration`（`workbench_session.dart:783-795`）只推进后台调度器代际并清空 `staleExportJobIds` / `preRenderSegments`，未同步重置 `backgroundScheduler.setUserExportActive(false)`；若工程 A 有排队或运行中的导出，工程 B 的后台派生任务仍可能被残留的 `userExportActive` 阻挡。

### 1.3 前一工程任务泄漏并写入后一工程已保存队列的四条实证路径

当从工程 A 切换到工程 B（`session.bindDraft(draftId: B)`、`session.projectRoot = rootB`）时，`queue` 中仍保留工程 A 的 `visibleQueueJobs`：

1. **路径 A（切换瞬间立即覆盖写入）**：`_performOpenWorkbench` 在 `881` 行设 `route = StudioDesktopRoute.workbench`，`882-884` 行调用 `_buildCommittedSaveSnapshot()`；该函数在 `364-367` 行看到 `session.projectRoot == rootB` 后调用 `migrateRenderQueueToSavedProject(rootB)`；`professional_workbench_controller.dart:1130-1132` 判断 `if (visibleQueueJobs.isNotEmpty)` 为真，**直接把工程 A 的任务序列化并覆写到 `<rootB>/render_queue.json`**。
2. **路径 B（`restoreRenderQueue` 合并污染与 ID 碰撞）**：`_performOpenWorkbench` 在 `850-855` 行调用 `restoreRenderQueue(draftId: B, projectRoot: rootB)`。
   - 若工程 B 无已保存队列，`1025` 行直接 `return 0`，工程 A 的任务继续留在工程 B 的内存和导出侧栏中。
   - 若工程 B 有同 ID 任务（例如两工程均有 `rq-1`），`1040` 行 `queue.job(id) != null` 直接跳过工程 B 的 `rq-1`，保留工程 A 的 `rq-1`。
   - 若工程 B 恢复了至少 1 条不同 ID 任务（`restoredCount > 0`），`1117` 行调用 `persistRenderQueue(draftId: B, projectRoot: rootB)`，将「工程 A 残留任务 + 工程 B 任务」合并写回工程 B 的队列存储。
3. **路径 C（工程 B 后续任意队列操作）**：在工程 B 中入队、暂停、恢复、重试、取消或清除任意任务时，`_onRenderQueueChanged`（`866-870` 行）触发 `persistRenderQueue()`，将工程 A 的残留任务一并写入工程 B 的 `<rootB>/render_queue.json`、桌面未保存临时目录 `<unsavedQueuesDir>/<B>.json` 或 Web `localStorage['studio.renderQueue.<B>']`。
4. **路径 D（解包载入不经过 `bindDraft`）**：跨端交接面板在解包成功后由 `_applyPendingUnpacked`（`cross_device_project_handoff_panel.dart:192-215`）把 `session.projectRoot` 改成解包目录，再调用 `restoreProjectJson`。`boundDraftId` 不变，因此不会走 `bindDraft`。内存里仍是载入前工程的队列；之后任意队列变更或 `_buildCommittedSaveSnapshot` 触发的 `migrateRenderQueueToSavedProject` 会把这些任务写进解包目录的 `render_queue.json`。同一工程内的自动保存恢复也走 `restoreProjectJson`，但不会改 `projectRoot`，不能和这条路径混为一谈。

### 1.4 异步竞态缺口（快速切工程与导出中切工程）

- **`restoreRenderQueue` 无代际校验**：`studio_desktop_shell_app.dart:850-855` 以 `unawaited(...)` 异步调用 `restoreRenderQueue`，但 `restoreRenderQueue`（`1015-1121` 行）在 `await port.readQueueJson(...)` 后没有像同文件 `recoveryStore.loadRecords`（`840` 行）或 `restoreWebMediaBytes`（`874` 行）那样校验当前绑定草稿是否已切换。若用户快速执行 `A -> B -> C`，B 的慢速读取完成后会把 B 的任务恢复进 C。
- **`_executeStarted` 运行中切工程无代际校验**：`professional_workbench_controller.dart:4680-5031` 在 `await renderPayloadExists`（`4729` 行）、`await evaluator.prepareProgramAudio`（`4844`、`4984` 行）、`await doc.encodeS1ProgramFrameSequence`（`4869` 行）、`await doc.encodeProductShellProgramAudioOnly`（`5005` 行）之后直接调用 `queue.updateProgress` / `queue.complete` / `queue.fail` 与 `jobResults[started.id] = ...`。若在等待期间切换到工程 B 并清空了队列，旧回调要么触发 `StateError('unknown render job ...')`，要么在工程 B 恰有同 ID（如 `rq-1`）时污染工程 B 的任务状态与结果。
- **`migrateRenderQueueToSavedProject` 在 `await` 之后按当前内存落盘**：`professional_workbench_controller.dart:1123-1134` 先 `await port.migrateUnsavedToProject(...)`，再在 `visibleQueueJobs.isNotEmpty` 时 `persistRenderQueue(projectRoot: projectRoot)`。`persistRenderQueue` 的 `draftId` 取调用当时的 `_effectiveQueueDraftId()`（`1005` 行），而 `projectRoot` 是迁移开始时传入的旧工程根。若迁移属于工程 A，等待期间已切到工程 B 且 B 已恢复出任务，恢复后的写入会把工程 B 的内存队列写进 `<rootA>/render_queue.json`。

### 1.5 宿主存储端口现状（已按工程/草稿隔离，无需改动）

- 桌面宿主（`apps/studio_demo/lib/main.dart:325, 492-559`）：`_FileRenderQueueStoragePort` 已按 `<projectRoot>/render_queue.json`（已保存工程）和 `<unsavedQueuesDir>/<safeDraftId>.json`（未保存草稿）分工程存储。
- Web 宿主（`apps/studio_web/lib/main.dart:160`、`apps/studio_web/lib/web_sidecars.dart:82-117`）：`WebLocalStorageRenderQueuePort` 已按 `studio.renderQueue.<draftId>` 分草稿存储。

---

## 二、方案设计

### 2.1 `RenderQueueManager.clear()`（`packages/studio_interchange/lib/src/render/render_queue.dart`）

- 在 `RenderQueueManager` 新增公开方法 `void clear()`：
  - 清空 `_jobs.clear()`；
  - 重置 `_sequence = 0` 与 `_id = 0`；
  - **保留 `_listeners` 不清空**，以免破坏 `ProfessionalWorkbenchController` 与外部镜像的监听订阅；
  - **不触发 `_emit`**（`RenderJobListener` 参数为单条 `RenderJob`，且控制器监听器会触发 `persistRenderQueue()`；清空内存队列属于切工程时的本地状态重置，绝不能触发向磁盘/浏览器写入空队列）。
- 不新增 `dart:io`，保持纯 Dart，桌面与 Web 共用。

### 2.2 `ProfessionalWorkbenchController` 切工程重置与异步代际守卫（`professional_workbench_controller.dart`）

1. **新增单调代际计数 `int _renderQueueGeneration = 0;`**。
2. **新增 `void resetRenderQueueForProjectSwitch()`**：
   - `_renderQueueGeneration++`；
   - 对 `queue.jobs` 中所有 `status == exchange.RenderJobStatus.running` 的任务，发起 `unawaited(renderExecutor.cancel(job.id))`，但**不调用 `queue.cancel(job.id)` 也不调用 `persistRenderQueue()`**——这样工程 A 此前已持久化的未完成任务记录保持原样，下次重新打开工程 A 时按 D7 R3 P-025 恢复为「中断」（可重试或清除），而不是被静默抹空或改写成已取消。
   - 这次 `cancel` 停不掉产品编码。产品导出不调用 `renderExecutor.execute`。纯音频走 `encodeProductShellProgramAudioOnly`（`professional_workbench_controller.dart:5005`），S1 走 `encodeS1ProgramFrameSequence`（`4869` 行）。两者最终是 `Process.run('ffmpeg', …)`，参数含 `-y`（`packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart:292`、`538`、`547`、`771`）。`renderExecutor` 在控制器里只用于 `supportsLocalEncode` 和 `cancel`。`FfmpegRenderExecutor.cancel` 只结束自己 `_running` 里的进程（`studio_media_cache_io.dart:1702`）。因此本方案不把“调用 `renderExecutor.cancel`”当成已经中止产品编码，而是隔离输出路径，见下一条。
   - 调用 `queue.clear()`（不触发 `_onRenderQueueChanged`，因此既不覆写工程 A 存储，也不写入工程 B 存储）；
   - 清空全部队列伴随内存态：`jobCache.clear()`、`jobResults.clear()`、`_cancelRequested.clear()`、`interruptedJobIds.clear()`、`_clearedJobIds.clear()`、`_exportContentAtEnqueue.clear()`、`exportTimelineClone = null`；
   - 调用 `_syncExportActiveToScheduler()`，立即把 `backgroundScheduler.setUserExportActive(false)` 同步给调度器，解除工程 A 导出对工程 B 后台任务的阻挡。
   - **输出路径按代际隔离**：`clear()` 后自动编号从 `rq-1` 重新分配，输出路径目前是共用目录 `'$root/${started.id}-${started.outputName}'`（`4790`、`4927` 行）。桌面输出目录是应用数据目录下的 `media-cache/renders`（`apps/studio_demo/lib/main.dart:383`），不随工程切换。过期执行守卫只能阻止迟到回调改队列和 `jobResults`，挡不住已经在写的文件。因此 `_executeStarted` 在开始时捕获代际，并把成片路径改为 `'$root/g$gen-${started.id}-${started.outputName}'`，仍放在已有的输出目录里，避免新建子目录后 `ffmpeg` 或原始帧写入因父目录不存在而失败。上一工程迟到的编码只写自己的代际文件名，不会用 `-y` 覆盖新工程同名成片，包括纯音频。节目声音准备使用的目录改为 `'${programAudioScratchDirectory}/g$gen'`；求值器会 `createSync(recursive: true)`（`packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart:257-259`），所以这个子目录可以创建，避免共用 `mix.f32` 让下一次准备因 `PCM_OUTPUT_MUST_BE_NEW` 失败（`packages/studio_media/lib/audio_pipeline.dart:306`）。已保存结果里的旧 `outputPath` 保持原样，不搬迁历史成片。
3. **`restoreRenderQueue` 代际与目标草稿守卫**：
   - 在 `await port.readQueueJson(...)` 之前捕获 `final expectedDraftId = _effectiveQueueDraftId(draftId);` 与 `final gen = _renderQueueGeneration;`；
   - 在 `await port.readQueueJson(...)` 返回后立即校验 `if (_renderQueueGeneration != gen || _effectiveQueueDraftId() != expectedDraftId) return 0;`；
   - 在 `1117` 行 `await persistRenderQueue(...)` 之前再次执行同样校验，若已切走则直接返回 `0`。
4. **`_executeStarted` 过期执行守卫**：
   - 在 `_executeStarted` 入口捕获 `final gen = _renderQueueGeneration;`；
   - 抽取辅助判断 `bool _isStaleRenderExecution(int gen, String jobId) => _renderQueueGeneration != gen || queue.job(jobId) == null;`；
   - 在 `_executeStarted` 每一处 `await` 恢复后以及 `catch` 分支中，若 `_isStaleRenderExecution(gen, started.id)` 为真，立即安静返回，不再触碰 `queue`、`jobResults`、`persistRenderQueue` 或 `status(...)`。入口处、尚未 `await` 的同步失败分支也要在改队列前做同样判断，避免取消回调在切工程之后同步改写新工程的同 ID 任务。
5. **`cancelRender` 与 `clearRenderJob` 的代际守卫**：
   - `cancelRender`（`professional_workbench_controller.dart:6545-6556`）在 `await renderExecutor.cancel(id)` 之后按 id 查找并 `queue.cancel`。`clearRenderJob`（`1143-1152` 行）在 `await cancelRender(jobId)` 之后修改 `interruptedJobIds`、`_clearedJobIds` 并 `persistRenderQueue`。
   - 两处都在进入时捕获 `_renderQueueGeneration`。`await` 返回后若代际已变，直接返回，不再改 `queue`、`_clearedJobIds`、`interruptedJobIds`，也不调用 `persistRenderQueue` 或 `status(...)`。否则切到工程 B 且 B 有同 ID（例如 `rq-1`）时，迟到的取消会取消或隐藏 B 的任务，并写回 B 的存储。
6. **`migrateRenderQueueToSavedProject` 过期迁移守卫**：
   - 进入时捕获 `final gen = _renderQueueGeneration;` 与当时的有效草稿 ID；
   - 若 `_blockUnsavedQueueMigrationUntilDraftSwitch` 为真，跳过 `migrateUnsavedToProject`，避免把载入前草稿的未保存临时队列迁入解包目录。
   - `await port.migrateUnsavedToProject(...)` 返回后，若代际已变或当前有效草稿 ID 已变，直接返回，不再调用 `persistRenderQueue`。未被解包标记拦住、且仍属于进入时那个草稿的迁移，才把该草稿自己的未保存临时队列复制到传入的工程根。

### 2.3 `DesktopWorkbenchSession.bindDraft` 接线（`workbench_session.dart`）

- 在 `bindDraft`（`4578-4625` 行）的 `if (boundDraftId == draftId) return;` 之后，与 `professional.clearInputs();`（`4585` 行）并列调用：
  - `professional.resetRenderQueueForProjectSwitch();`
- **为什么接在 `bindDraft` 而不是 `restoreProjectJson` 或 `_performOpenHub`**：
  - 从草稿列表切换工程、新建工程和模板建草稿都经过 `bindDraft`；解包载入不经过它，见下。草稿 ID 变化时（`boundDraftId != draftId`），清空在 `session.projectRoot` 更新、`restoreRenderQueue` 与 `_buildCommittedSaveSnapshot`（`migrateRenderQueueToSavedProject`）之前同步完成清空；
  - 从工作台返回首页（`_performOpenHub`，`studio_desktop_shell_app.dart:770-788`）后再点开**同一个**草稿，且工程根没有从解包目录改回该草稿自己的根时，`boundDraftId == draftId` 会直接返回，不会误把同一工程仍在内存中的队列打断成「中断」。若先前解包已经把 `projectRoot` 换成解包目录，同草稿再次打开仍会在 `829-830` 行把 `session.projectRoot` 设回 `projectRootForDraft(draft.id)`。桌面该路径是 `$root/projects/$draftId`（`apps/studio_demo/lib/main.dart:324`），默认解包目录是 `$root/archives/unpacked`（`322` 行）。这时 `bindDraft` 在 `4583` 行直接返回，不会清空。内存里仍是解包目录的队列，随后 `850-854` 行的 `restoreRenderQueue` 按原草稿根读取并合并，同 ID 会跳过（`1040` 行），之后的持久化会把当前内存写到已经改回去的原草稿根。点开**不同**草稿时，`boundDraftId != draftId` 立即触发清空并恢复新工程队列；
  - 同一工程内的崩溃恢复快照恢复或撤销恢复走 `restoreProjectJson`（`boundDraftId` 不变），不应清空当前工程的渲染队列（只由既有 `_onSessionHistoryRestored` / `invalidationBridge` 更新导出过期标记）。
- **解包载入**：`_applyPendingUnpacked` 在 `restoreProjectJson` 成功、且解包结果给出的目录非空并与载入前 `projectRoot` 不同时，调用同一个 `professional.resetRenderQueueForProjectSwitch()`。若 `restoreProjectJson` 失败，现有代码会把 `projectRoot` 滚回原值，此时不清空。若解包没有给出新目录，或目录与当前 `projectRoot` 相同，视为仍在当前草稿的存储位置，不清空。
  - 清空后由交接面板调用 `restoreRenderQueue(draftId: 当前 boundDraftId, projectRoot: 解包目录, savedProjectOnly: true)`。`restoreRenderQueue` 新增可选参数 `savedProjectOnly`，默认 `false`，并把它传给 `port.readQueueJson`。目前 `readQueueJson` 只由 `restoreRenderQueue` 调用（`professional_workbench_controller.dart:1021`），所以这个参数必须加在 `restoreRenderQueue` 上，交接面板才能传进去。这次恢复走与草稿切换相同的代际守卫：在 `await port.readQueueJson(...)` 之前捕获代际，返回后若代际已变则丢弃结果；在恢复后的 `persistRenderQueue` 之前再校验一次。
  - 桌面 `readQueueJson`（`apps/studio_demo/lib/main.dart:513-528`）在已保存文件不存在时会回退读取 `<unsavedQueuesDir>/<draftId>.json`。解包不改 `draftId`，这个回退会把载入前草稿的未保存队列重新装回来。因此给 `RenderQueueStoragePort.readQueueJson` 增加可选参数 `savedProjectOnly`，默认 `false`，保持现有读取不变。`savedProjectOnly: true` 时：桌面端口只读 `<projectRoot>/render_queue.json`，文件不存在则返回 `null`；`InMemoryRenderQueueStoragePort` 在非 Web 时只读 `savedByProjectPath`，不回退 `unsavedByDraftId`；Web 模式按 `draftId` 存取，忽略该参数。产品 Web 宿主没有注入 `archivePort`，当前没有解包入口。若以后 Web 在同一 `draftId` 下换工程并恢复队列，忽略该参数会读回 `studio.renderQueue.<draftId>`，那时要另定规则。
  - 解包换根后的保存还会迁移未保存临时队列。`restoreProjectJson` 成功会 `notifyListeners`（`workbench_session.dart:4330`），壳层 `_onChange` 进入 `_save`，随后 `_buildCommittedSaveSnapshot`（`studio_desktop_shell_app.dart:364-367`）在 `projectRoot` 非空时调用 `migrateRenderQueueToSavedProject`。该方法使用当前 `_effectiveQueueDraftId()`，解包不改 `draftId`，所以仍是载入前草稿。桌面 `migrateUnsavedToProject`（`apps/studio_demo/lib/main.dart:545-557`）和内存端口（`professional_workbench_controller.dart:372-380`）只要该草稿的未保存临时队列存在，就写入 `<projectRoot>/render_queue.json` 并删除临时文件。这次迁移发生在解包重置之后，单靠代际守卫拦不住它。`savedProjectOnly` 只限制读取，也挡不住这次写入。
  - 因此在控制器增加 `_blockUnsavedQueueMigrationUntilDraftSwitch`。交接面板在即将更换工程根、调用 `restoreProjectJson` 之前，先记下该标记当时的值，再把它设为真。若恢复失败并滚回 `projectRoot`，把标记恢复成这次解包开始前记下的值，不要一律设回假。同一草稿可以再次解包：若前一次解包已经成功并把标记留为真，后一次解包失败却设回假，随后的保存迁移会重新把载入前草稿的未保存临时队列写入当前解包目录。为真时，`migrateRenderQueueToSavedProject` 不调用 `migrateUnsavedToProject`，因此不会把载入前草稿的未保存临时队列写入解包目录，也不会覆盖解包目录已有的 `render_queue.json`。若此时内存里已有解包目录自己恢复出的任务，仍可按现有逻辑 `persistRenderQueue` 写回该目录，但不得用未保存临时文件覆盖。下一次 `bindDraft` 因草稿 ID 变化而切换时，把该标记清掉。同一草稿再次打开且工程根从解包目录改回该草稿自己的根时，也清掉该标记。两种情况都恢复“首次保存后把该草稿自己的未保存队列迁到工程目录”的既有行为。
- **同一草稿再次打开且工程根改回草稿自己的根**：`bindDraft` 不能承担这次清空，因为它在草稿 ID 相同时直接返回，而且调用时 `projectRoot` 还没被设回。在 `_performOpenWorkbench` 里，`bindDraft` 之后、改写 `session.projectRoot` 之前，先算出即将写入的根：有 `projectRootForDraft` 时为 `projectRootForDraft(draft.id)`，否则为 `null`。若调用 `bindDraft` 之前 `boundDraftId` 已经等于 `draft.id`，并且当前 `projectRoot` 与即将写入的根不同，调用 `professional.resetRenderQueueForProjectSwitch()`，并清掉 `_blockUnsavedQueueMigrationUntilDraftSwitch`，然后再写入新的 `projectRoot`，再按现有逻辑 `restoreRenderQueue(draftId: draft.id, projectRoot: session.projectRoot)`。这次恢复不传 `savedProjectOnly: true`，以便草稿自己的根没有已保存队列时，仍可按现有规则读取该草稿的未保存临时队列。若同一草稿再次打开时工程根没有变化，不清空，也不改迁移阻止标记。草稿 ID 变化时仍只由 `bindDraft` 清空，壳层不要再清一次。
- **关于工程 A 在切换前的落盘时序**：
  - 工程 A 每次队列状态变更都已通过 `_onRenderQueueChanged` 同步序列化工程 A 的 JSON 并捕获工程 A 的 `draftId` / `projectRoot` 后异步写入（`998-1009` 行）；
  - `_performOpenWorkbench` 在 `803-808` 行只在当前已处于工作台、绑定草稿不同、且调度器有未保存或正在保存时，才先 `await _saveScheduler.flush()`，再在 `822` 行调用 `session.bindDraft(draftId: B)`。队列本身在每次变更时已由监听器同步序列化，并捕获当时的 `draftId` 与 `projectRoot` 后异步写入，所以即使这次 flush 没有执行，清空内存队列也不会抹掉工程 A 已保存的队列记录。

---

## 三、撤销 / 重做（Undo / Redo）与工程数据边界

- 渲染队列属于按工程/草稿隔离的渲染侧车持久化记录（桌面 `render_queue.json` / `unsaved-queues/<draftId>.json`，Web `studio.renderQueue.<draftId>`），**不写入工程 JSON 文档，也不接入时间线 Undo / Redo 历史**。
- `resetRenderQueueForProjectSwitch()` 与 `restoreRenderQueue()` 不调用 `_pushUndo()`、不修改 `_editVersion`、不产生 `EditOperation`。
- `bindDraft` 原本就会清空新工程的 `_undo` / `_redo`（`workbench_session.dart:4611-4612`）；同一工程内执行 Undo / Redo 时不触发 `bindDraft`，不会清空渲染队列，仅按既有逻辑同步 `staleExportJobIds`。

---

## 四、平台差异（按端分别列明）

| 平台 | 队列存储路径 | 切工程行为与影响 | 本轮验证边界 |
| --- | --- | --- | --- |
| 原生桌面（云端 Linux 实测；macOS / Windows 代码共用） | 已保存工程：`<projectRoot>/render_queue.json`；未保存草稿：`<unsavedQueuesDir>/<safeDraftId>.json` | 切工程同步清空内存队列与伴随状态；`_buildCommittedSaveSnapshot` 触发的 `migrateRenderQueueToSavedProject(rootB)` 因 `visibleQueueJobs` 为空不会把 A 的任务写入 B；重开 A 时从 A 的文件恢复未完成任务为「中断」 | 仅在云端 Linux 跑定向 `dart test` / `flutter test`，不宣称 macOS / Windows 真机通过 |
| Web（`apps/studio_web`） | 浏览器 `localStorage` 键 `studio.renderQueue.<draftId>`（不进 `indexedDB`） | 共用 `RenderQueueManager.clear()` 与 `bindDraft` 清空逻辑，切草稿后隔离读写 `studio.renderQueue.<A>` 与 `studio.renderQueue.<B>`；无 `dart:io` 依赖 | 使用 `InMemoryRenderQueueStoragePort(isWeb: true)` 与可注入回调的定向单测验证，不宣称真实浏览器验收 |
| iOS / Android（移动端） | 未配置本地编码执行器与沙盒队列文件实测 | 若通过同一会话切换草稿，共用内存清空逻辑 | 无移动端真机证据，不宣称移动端验收 |

---

## 五、文件边界与修改顺序（4/4 审核通过后才改）

### 产品代码（7 个文件：全部为修改）

1. `packages/studio_interchange/lib/src/render/render_queue.dart`（为 `RenderQueueManager` 新增 `clear()`）
2. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（新增 `_renderQueueGeneration`、`resetRenderQueueForProjectSwitch()` 与解包迁移阻止标记；`restoreRenderQueue` 增加 `savedProjectOnly` 并传给端口；在 `restoreRenderQueue`、`_executeStarted`、`migrateRenderQueueToSavedProject`、`cancelRender` 与 `clearRenderJob` 补代际守卫；成片文件名带代际前缀，节目声音临时目录按代际分子目录；`RenderQueueStoragePort.readQueueJson` 增加默认关闭的 `savedProjectOnly`；`InMemoryRenderQueueStoragePort` 接受该参数，非 Web 且为真时不回退 `unsavedByDraftId`）
3. `packages/studio_editor_ui/lib/workbench_session.dart`（在 `bindDraft` 切换草稿时调用 `professional.resetRenderQueueForProjectSwitch()`）
4. `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`（解包更换工程根之前设置迁移阻止标记；成功且工程根换成另一个目录时清空，并调用 `restoreRenderQueue(..., savedProjectOnly: true)`；恢复失败则把该标记恢复为这次解包开始前的值）
5. `apps/studio_demo/lib/main.dart`（`_FileRenderQueueStoragePort.readQueueJson` 在 `savedProjectOnly` 为真时不回退到未保存临时队列）
6. `apps/studio_web/lib/web_sidecars.dart`（`WebLocalStorageRenderQueuePort.readQueueJson` 补上可选参数 `savedProjectOnly` 并忽略它，否则无法继续实现该接口；不改变 `studio.renderQueue.<draftId>`）
7. `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`（`_performOpenWorkbench` 在同一草稿再次打开、且即将把 `projectRoot` 从当前值改成该草稿自己的根时，清空渲染队列并清掉迁移阻止标记，再改根并恢复该草稿自己的队列）

### 定向测试（2 个文件：1 修改 + 1 新增）

8. `packages/studio_interchange/test/render_queue_test.dart`（补充 `RenderQueueManager.clear()` 单测）
9. `packages/studio_editor_ui/test/group_b_d7_render_queue_project_switch_20261229_test.dart`（新增：覆盖切工程隔离、同 ID 不碰撞、`migrateRenderQueueToSavedProject` 不串写、快速切工程竞态、运行中切工程防污染、Web 键隔离、Undo/Redo 与后台调度器 `userExportActive` 重置）

### 明确不改的文件

- 不改 `apps/studio_web/lib/main.dart`（Web 队列按 `draftId` 隔离，注入点不用变）。
- 不改 `packages/studio_editor_ui/lib/export_rail_taskbar.dart`（队列清空不经过任务栏）。
- 不改 `apps/studio_demo/analysis_options.yaml`（本地分析排除项，不提交、不推送）。
- 不触碰 `timeline.audio.appendAsset` 及任何无关能力。

---

## 六、定向测试矩阵（4/4 通过并编码后实跑）

- **T1（`RenderQueueManager.clear()` 单元测试）**：入队并推进若干任务后调用 `clear()`，断言 `jobs` 为空、`peekNext()` 为 `null`、不触发已注册 `RenderJobListener` 回调、已有监听器保持有效，且清空后重新 `enqueue()` 从 `rq-1` 正常分配并触发监听。
- **T2（已保存工程 A -> 空工程 B 切换不串写）**：工程 A 入队已完成与未完成任务并持久化到 `<rootA>/render_queue.json`；通过 `StudioDesktopShellApp` / `openWorkbench` 切换到已保存但无队列的工程 B（触发 `bindDraft` + `restoreRenderQueue` + `_buildCommittedSaveSnapshot` -> `migrateRenderQueueToSavedProject(rootB)`）；断言工程 B 内存 `visibleQueueJobs` 与 `jobResults` 均为空、`<rootB>/render_queue.json` 未被写入工程 A 的任何任务、且 `<rootA>/render_queue.json` 保持工程 A 原样。
- **T3（已保存工程 A -> 已有队列的工程 B 切换与同 ID `rq-1` 隔离，再切回 A）**：工程 A 与工程 B 各自持久化了含 `rq-1` 的不同任务；`A -> B` 后断言只看到 B 的任务（未完成项按 D7 规则恢复为「中断」）、`<rootB>/render_queue.json` 不含 A 的任务；再 `B -> A` 后断言 A 的未完成任务恢复为「中断」、已完成任务保留原 `outputPath` 且不自动重跑。
- **T4（快速连续切换 `A -> B -> C` 的 `restoreRenderQueue` 异步竞态）**：用可延迟 `Completer` 的 `RenderQueueStoragePort` 让 B 的 `readQueueJson` 晚于 C 完成；断言最终停留在 C 时，C 的队列与存储只包含 C 的任务，不被 B 的迟到结果污染。
- **T5（导出运行中切工程防污染与输出隔离）**：用可挂起的编码或求值让工程 A 的任务停留在 `running`（`_executeStarted` 等待中），此时切到工程 B，并在 B 入队同 ID `rq-1` 且写出成片。断言 `backgroundScheduler` 的导出阻挡状态归零，工程 A 挂起的异步回调结束后不会抛异常、也不会改写工程 B 的 `rq-1` 状态或 `jobResults`。再让工程 A 的迟到编码完成写入，断言工程 B 的成片文件内容没有被覆盖，工程 A 的输出落在自己的代际文件名。不把 `renderExecutor.cancel` 是否被调用当成产品编码已停止。
- **T6（Web 模式 `studio.renderQueue.<draftId>` 隔离 + 同草稿经首页返回不误清）**：`InMemoryRenderQueueStoragePort(isWeb: true)` 下切换 `draft-web-a` -> `draft-web-b` 各自独立读写；从 `draft-web-a` 回到首页再打开同一 `draft-web-a` 时，内存队列不被误清或误中断。
- **T11（解包换根后，同一草稿再次打开）**：先成功解包并把 `projectRoot` 换成解包目录，内存队列是解包目录的任务。回到首页再打开同一个草稿，壳层把 `projectRoot` 设回该草稿自己的根。断言内存队列已清空并恢复为该草稿自己的队列，不含解包目录的任务；该草稿自己的根上的 `render_queue.json` 不被解包目录的任务写入或覆盖；迁移阻止标记被清掉。对照：同一草稿再次打开且工程根没有变化时，内存队列不被误清。
- **T7（Undo/Redo 与静态分析边界）**：验证切工程清空与恢复不污染工程快照与 Undo 栈；运行 `dart analyze` 与 `dart test` / `flutter test` 定向验证 `packages/studio_interchange` 与 `packages/studio_editor_ui`，确认无 `dart:io` 泄漏到共享/Web 路径。
- **T8（迁移等待期间切工程）**：让工程 A 的 `migrateUnsavedToProject` 停在可延迟的 `Completer` 上，期间切到已有队列的工程 B 并完成恢复；放行 A 的迁移后，断言 `<rootA>/render_queue.json` 不被工程 B 的任务覆盖，工程 B 的内存队列与存储仍只含 B 的任务。
- **T9（解包载入更换工程根）**：当前工程内存中有队列，成功应用解包结果且 `projectRoot` 换成另一个目录。断言交接面板调用了带 `savedProjectOnly: true` 的 `restoreRenderQueue`，内存队列不再包含载入前任务。若解包目录已有 `render_queue.json`，只恢复其中的任务，并且随后的 `_buildCommittedSaveSnapshot` / `flushSave` 不会用载入前草稿的未保存临时队列覆盖它。若解包目录没有该文件，即使当前 `draftId` 的未保存临时队列存在，内存队列仍为空，随后的保存迁移也不会把载入前任务写入解包目录。该断言同时覆盖桌面文件端口和非 Web 的 `InMemoryRenderQueueStoragePort`。解包校验失败并回滚 `projectRoot` 时，当前队列保持不变，迁移阻止标记恢复为这次解包开始前的值。另覆盖：前一次解包已成功且标记为真，后一次解包失败后，标记仍为真，随后的 `_buildCommittedSaveSnapshot` / `flushSave` 仍不把载入前草稿的未保存临时队列写入当前解包目录。
- **T10（取消与清除在等待期间切工程）**：工程 A 的 `cancelRender` 或 `clearRenderJob` 停在 `await renderExecutor.cancel`，期间切到有同 ID `rq-1` 的工程 B。放行后断言 B 的 `rq-1` 未被取消或隐藏，B 的存储未被这次迟到取消改写。

---

## 七、明确不做与共同约束

- 不在切换工程时弹窗阻断用户离开（若审稿方认为「运行中导出时应弹窗阻断切工程」或「应把工程 A 的运行中任务落盘改写为 `cancelled`」，请在本轮 R3 复审中提出）。
- 不把渲染队列写入工程 JSON 或接入时间线 Undo / Redo。
- 不接线 `timeline.audio.appendAsset`（以及 `timeline.clip.paste`、`timeline.nest.commitWriteback`）。
- 不启动已暂停的组 A 第 5 项全量测试和组 B 第 4 项六端全量可视化交互测试。
- 不提交、不推送 `apps/studio_demo/analysis_options.yaml`。
- 不合入 `main`；4/4 审核通过并实现验证后仅推到 `feat/studio-foundation-20261125`。

---

## 八、诚实边界

- 本文件仅基于远端 `origin/feat/studio-foundation-20261125`（`fc5ab9288467a63f0cfe23daa85599c215ccffcd`，产品代码同 `7cb235114cf308ca5082c718f18d1209b922783a`）的静态源码核对修订，属于待审规划，不是已实现能力。
- 编码完成后仅在云端 Linux 环境运行定向单测与分析；macOS / Windows 真机、真实浏览器 `localStorage` 与 iOS / Android 移动端均无真机运行证据，不宣称已实测通过。
