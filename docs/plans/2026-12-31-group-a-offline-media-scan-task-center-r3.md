# 组 A #4：离线素材与外挂字幕检测接入后台任务中心规划（R3）

- **日期**：2026-12-31（Asia/Shanghai，UTC+8），基于远端 `c2bee16be94e5b3fec3c255ccb533d64d75988e6`
- **分支**：`feat/studio-foundation-20261125`（不合入 `main`）
- **状态**：R3，待审核。啾啾负责规划，须经字幕导出、音频、跨端、美术设计 4/4 全部同意后才能编码和执行测试。
- **R2 → R3 修订摘要**（闭合跨端 2 项必改与 2 项提醒）：
  1. **[对齐真实调度器符号]** 全文统一改为 `backgroundScheduler.job(jobId)?.status.isActive == true`（`background_scheduler.dart:221`、`background_job.dart:24-27`），替换不存在的 `jobById`。
  2. **[自动重跑同步刷新 `jobId`]** §3.3 与 §3.5 明确每次因 `sourceMedia` 失效自动重跑调用 `runScheduled` 时，通过 `onJobEnqueued` 同步将活动记录的 `jobId` 更新为新入队任务编号，确保后续升级取消、切草稿、`dispose()` 与合并复用均指向最新活动任务。
  3. **[取消顺序与上限说明]** 升级取消/工程失效/`dispose()` 均先置 `canceledBySession = true` 再调 `cancel`；`notifyProjectChanged` 仅在当前活动记录的 `jobId` 满足 `isActive == true` 时才置 `invalidatedBySourceMedia = true`；超过 `< 2` 自动重跑上限时有意停止自动重跑以防无限循环（用户可手动再点「检测离线」）。
- **R1 → R2 修订摘要**（闭合跨端 1 项必改与 3 项提醒、以及字幕导出 `dispose()` 提示）：
  1. **[`sourceMedia` 失效取消自动重扫]** `BackgroundTaskKind.sourceProbe` 会被 `ChangeDomain.sourceMedia` 失效桥取消且闭包任务不自动重入队。在不改动调度器/协调器的前提下，在 `DesktopWorkbenchSession.notifyProjectChanged` 广播 `ChangeDomain.sourceMedia` 时为当前同工程活动检测记录标记 `invalidatedBySourceMedia = true`；外层捕获 `ScheduledTaskCanceledException` 时，若该标记为真、非会话主动取消、四元组与 `!_disposed` 仍有效且未超过单次调用上限（最多自动重跑 2 次），则立即以最新快照重新入队扫描并复用同一外层 `Future`。用户任务中心取消、切草稿或撤销时标记为假或四元组失效，绝不重跑。T4 同步补测扫描期间触发 `sourceMedia` 广播（重链/替换/收纳）后其余未变素材仍正确写回。
  2. **[安全取消活动任务与 `dispose()` 清理]** 所有调用 `coordinator.cancel(jobId)` 之前先通过 `backgroundScheduler.job(jobId)?.status.isActive == true` 确认任务仍处于非终态（`queued`/`running`/`paused`），避免对终态任务抛 `jobAlreadyTerminal`；`DesktopWorkbenchSession.dispose()` 同步安全取消活动检测 `jobId`。
  3. **[外层包装 `Future` 共享与 T8 补测]** 活动检测记录保存并对外共享已捕获 `ScheduledTaskCanceledException` 的外层包装 `Future`，确保仅媒体检测升级为完整检测取消旧任务时素材箱不报错；T8 回归清单补入 `portability_p1_relative_paths_and_migration_test.dart`。
- **所属模块**：组 A 第 4 项（后台任务中心支持所有长耗时任务），关联第 3 项（跨端工程与保存重开）。
- **依据**：以下为当前源码静态核对结论，尚未运行复现测试。

## 1. 现状与问题

1. `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:899-901` 在打开草稿时等待 `session.detectOfflineMedia(...)`，检测媒体和外挂字幕，完成后才重绑协作。
2. `packages/studio_editor_ui/lib/media_bin_panel.dart:139-158, 694-697` 在素材箱首次挂载以及点击「检测离线」时，直接调用 `OfflineRelinkService().detect`，只检测媒体。
3. `OfflineRelinkService.detect`（`packages/studio_media_cache/lib/proxy_relink.dart:184-192`）和字幕循环逐项等待宿主的存在性检查。素材和外挂字幕较多，或文件位于较慢的磁盘上时，检测时间会相应增加，但上述入口都不在后台任务中心登记，用户看不到进度，也无法取消。
4. `packages/studio_editor_ui/lib/workbench_session.dart:1590-1611` 的媒体写回只比较 `_media` 列表身份；外挂字幕循环没有记录草稿、工程根或代次。打开草稿 A 后切换到 B 时，A 检测返回的旧字幕列表可能覆盖 B 的 `_captionSidecars`；媒体检测被丢弃后仍会继续检测字幕。
5. `MediaBinPanel._refresh` 只比较 URI 拼接结果，随后调用 `refreshMediaStatus(result)`（`workbench_session.dart:2607-2619`）。两个草稿若媒体 URI 相同，可能把旧检测结果用于新草稿；若检测期间只修改了素材名称、标签或代理，而任一离线状态发生变化，写回旧列表会覆盖这些修改。
6. 检测期间新增素材会让整次检测结果失效，其他原本应显示为离线的素材也不会更新。

## 2. 目标与产品界面

上一轮已将批量素材收纳和离线重链接入统一调度器。本规划只补齐离线检测，沿用同一份 `DesktopWorkbenchSession` 数据和 `session.professional.backgroundCoordinator`。

- 打开草稿或素材箱：自动开始检测，任务中心显示「检测离线素材与字幕」或「检测离线素材」，显示已完成比例。
- 用户点击素材箱「检测离线」：手动发起同样可见、可取消的检测。保留原按钮位置。
- 检测完成后仍由现有离线媒体横幅和 Relink 入口提示缺失素材。取消或失败时保留原状态，任务中心显示取消或失败原因；用户可回到素材箱再次点击「检测离线」。
- 素材箱保持 `busy` 状态直到自身等待的检测结束，现有 `_run` 在 `finally` 中恢复按钮。
- 打开草稿时，工作台已经显示，检测改为后台执行，随后立即重绑协作。这样暂停调度器、导出占用磁盘或慢磁盘不会阻止协作重绑。此变化仅适用于外壳打开流程；`detectOfflineMedia` 本身仍返回在检测结束时完成的 `Future`。外壳为后台检测注册错误处理：取消静默结束，其他失败保留在任务中心，不产生未处理的异步异常，也不覆盖保存状态。

## 3. 数据与逻辑

### 3.1 统一入口

在 `DesktopWorkbenchSession` 保留现有调用方式，增加可选命名参数：

```dart
Future<void> detectOfflineMedia(
  Future<bool> Function(String uri) exists, {
  bool includeCaptionSidecars = true,
  bool userInitiated = false,
})
```

- 外壳调用默认范围，检测媒体和外挂字幕。
- `MediaBinPanel._refresh` 保存调用时的 `session` 和 `exists`，调用 `session.detectOfflineMedia(exists, includeCaptionSidecars: false, userInitiated: ...)`，不再直接调用检测服务或 `refreshMediaStatus`。自动挂载为 `userInitiated: false`，按钮点击为 `userInitiated: true`，两者拆成显式闭包。
- 会话已销毁，或本次范围内没有待检测项时直接返回，不登记任务。`widget.exists == null` 时素材箱保持原行为：按钮禁用，不检测。

### 3.2 调度登记

- 调用 `ensureBackgroundSchedulerReady()` 后，通过 `professional.backgroundCoordinator.runScheduled<void>` 登记。
- `kind: BackgroundTaskKind.sourceProbe`，`priority: MediaJobPriority.playheadDirtyPrerender`，使用该类型默认的 `diskIo` 资源，`estimatedBytes: 256 * 1024`，`writeLocks` 为空，`retryOnFailure: false`，`supportsCooperativePause: false`。
- `boundDraftId` 非空时写入 `projectId`，写入当前 `generation`。`metadata` 只写 `operation: offline_media_scan`、`titleZh` 和触发来源，不写本机绝对路径。
- `fingerprint` 使用 `source-probe:offline-scan:<单调递增序号>`，序号属于当前会话，避免同一时钟值导致不同检测被调度器合并。

### 3.3 重复合并与任务归属

每个会话只保留一个当前检测记录，字段包括范围、宿主回调、起始工程上下文、外层包装 `Future<void>`（已捕获 `ScheduledTaskCanceledException` 正常返回，供同工程共享及升级取消时避免素材箱报错）、`jobId`、`canceledBySession`、`invalidatedBySourceMedia` 和是否已写回。记录应先于入队创建，`onJobEnqueued` 记录任务编号（含因 `sourceMedia` 失效自动重跑时同步将 `record.jobId` 刷新为新入队任务编号）；升级取消、工程失效或 `dispose()` 取消旧任务前均先置 `canceledBySession = true` 再调 `cancel`；结束时只清除与自身相同的记录。

合并前先检查已有记录：若对应任务已结束（已完成、已失败或已取消），不再共享该记录。

1. 同一工程上下文中已有活动检测，且宿主回调相同（`==`）：
   - 已有检测覆盖新请求的范围时，新请求共享同一个 `Future`，不重复登记。打开草稿后素材箱挂载，因此通常只保留一个完整检测。
   - 已有检测只检测媒体，而新请求还要检测字幕时，取消旧检测并启动完整检测。
2. 宿主回调不同或旧检测所属工程已失效时，取消旧检测，启动新检测。若取消的旧检测包含字幕且属于同一工程，则新检测也包含字幕，确保字幕检测不被遗漏。
3. 检测任务归会话所有。发起检测的素材箱卸载或更换了 `widget.session` 后，不再更新该素材箱界面；若原会话和原工程仍有效，已启动的检测可以继续完成，避免关闭一个素材箱时取消打开草稿所共享的检测。
4. 已完成的检测不再复用。用户再次点击「检测离线」会重新检查磁盘，以发现重新接上的文件。被取消或失败的闭包任务沿用现有规则，不能从任务中心脱离原上下文重试。

### 3.4 工程隔离

新增私有 `_offlineScanEpoch`，在以下位置递增：`bindDraft` 实际切换草稿时、`restoreProjectJson` 成功应用非撤销型恢复时、`_restore` 恢复撤销快照时。失败的恢复不递增。

入队时捕获 `boundDraftId`、`projectGeneration`、`projectRoot`、`_offlineScanEpoch`。每次检查前、每次 `await` 后以及写回前核对这四项和 `_disposed`。由此覆盖 A → B → A、同一草稿重新恢复、工程根变化以及撤销或重做恢复快照的情况。工程失效时不写入任何结果，并停止后续检查；所有对协调器 `cancel(jobId)` 的调用（含升级取消、工程失效与 `DesktopWorkbenchSession.dispose()`）前均先核对 `backgroundScheduler.job(jobId)?.status.isActive == true` 仍处于活动态（`queued`/`running`/`paused`），避免对已终态任务抛 `jobAlreadyTerminal`。

撤销或重做导致检测取消时，保留恢复后的离线状态，不自动重扫，用户可手动重新检测。

### 3.5 扫描、进度与抢占

- 每次任务实际开始运行时复制当前 `_media` 和（如适用）`_captionSidecars` 作为本次快照。按原顺序逐项调用宿主传入的 `exists(uri)`，URI 原样传入。正常恢复的相对路径已由 `restoreProjectJson` 解析为运行时路径，本次不改变路径解析。
- 每完成一项报告 `done / total`。结果只保存在本次执行的局部列表中。
- 导出抢占或节流导致当前 `context.cancellationToken` 取消时，旧执行在当前检查返回后立即退出且不写回。调度器重新准入时，新执行重新建立快照并从头检查。重复执行只读文件系统，不产生副作用。
- 用户在任务中心取消时，最多等待当前一个文件检查返回，不再检查后续文件，也不写回部分结果。排队中取消沿用协调器行为。外层捕获 `ScheduledTaskCanceledException` 后正常返回。
- **并发 `ChangeDomain.sourceMedia` 失效处理**：扫描期间若用户执行重链、替换或外部收纳触发 `notifyProjectChanged(domain: ChangeDomain.sourceMedia, ...)`，调度器失效桥会取消轻量 `sourceProbe` 闭包任务且不重入队。为此在 `notifyProjectChanged` 广播 `sourceMedia` 时，仅当当前同工程活动检测记录存在且 `backgroundScheduler.job(record.jobId)?.status.isActive == true` 时为其置 `invalidatedBySourceMedia = true`；外层捕获 `ScheduledTaskCanceledException` 后，仅当 `invalidatedBySourceMedia == true && !canceledBySession`、四元组与 `!_disposed` 仍有效且自动重跑次数 `< 2` 时，清零标记并以最新快照重新调用 `runScheduled`（在新的 `onJobEnqueued` 中同步更新 `record.jobId` 为新任务编号，同一外层 `Future` 继续等待直至完成），保证重链/收纳后的其余未变素材仍能正确写回。达到 `< 2` 上限时有意停止自动重跑以防持续编辑导致无限重扫（用户可手动点击「检测离线」）；用户取消、切草稿、撤销或会话销毁均不触发自动重跑。
- 宿主检查抛出其他异常时，若本次执行仍有效，原样抛出，由协调器标记 `failed`，不提交部分结果。若本次执行已被抢占或取消，忽略旧执行的退出结果，不影响新执行。

### 3.6 逐项合并写回

全部检查成功并通过工程校验后，在闭包返回前同步合并，检查与写回之间不再 `await`：

- 以**当前**列表为基础，按 `id` 建立本次结果索引。
- 媒体仅在当前 `id`、`source.uri`、`source.sourceHash` 与快照一致，且当前 `offline` 等于快照中的 `offline` 时，使用 `current.copyWith(offline: ...)`。保留当前名称、标签、代理及其他字段。
- 外挂字幕仅在当前 `id`、`uri`、`hash` 与快照一致，且当前 `offline` 等于快照中的 `offline` 时，使用 `current.copyWith(offline: ...)`。
- 已删除的项不恢复；新增项、已重链或替换的项，以及检测期间被其他操作改变了离线状态的项，保持当前值。新增项留待下次检测。
- 先标记本次记录已写回，再更新两个列表；有实际变化时只 `notifyListeners()` 一次。已写回的记录即使闭包再次进入，也不重复扫描或写回。
- 离线状态是运行时检测到的文件状态，沿用现有语义，不新增撤销步骤，不调用会广播 `sourceMedia` 的 `notifyProjectChanged`，不触发素材失效循环。

## 4. 平台差异

- **桌面（Linux、macOS、Windows）**：继续使用 `apps/studio_demo/lib/main.dart:328` 注入的 `File(uri).exists()`，本规划不修改宿主实现。三个桌面平台共用同一会话逻辑。
- **Web**：当前 `apps/studio_web/lib/main.dart` 未注入 `mediaExists`，保持不自动执行本地文件检测；若调用方注入回调，则使用同一纯 Dart 任务逻辑，不访问本地文件系统。
- **移动端及尚未开放的宿主**：不新增宿主。若复用这些共享界面并注入 `exists`，行为与上述共享逻辑一致。

## 5. 修改范围与明确不做

仅修改三个产品文件：

1. `packages/studio_editor_ui/lib/workbench_session.dart`
2. `packages/studio_editor_ui/lib/media_bin_panel.dart`
3. `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`

不修改调度器、协调器、`OfflineRelinkService`、持久化工程格式或撤销数据结构；不新增 `BackgroundTaskKind`；不向 `studio_editor_ui` 引入 `dart:io`。保留公共方法 `refreshMediaStatus` 的现有行为供其他调用方使用。不处理混音页两遍 LUFS 的后台执行。不恢复已暂停的组 A 全量测试和组 B 六端全量可视化交互测试。不合入 `main`。

实现顺序：先新增定向测试并确认旧实现失败，再改会话层，然后改素材箱和外壳，最后运行下列定向与回归测试。

## 6. 测试与验收计划

新增 `packages/studio_editor_ui/test/group_a_offline_media_scan_task_center_20261231_test.dart`：

- **T1（入口与进度）**：从外壳打开草稿、素材箱自动检测、点击「检测离线」三个入口分别验证任务中心登记、中文标题和进度；媒体与字幕检测结果正确；空工程不登记任务。
- **T2（合并）**：打开草稿与素材箱挂载重叠时只登记一个完整检测；仅媒体检测进行中发起完整检测时，最终媒体和字幕都被检测；完成后再次手动检测会重新检查。
- **T3（跨草稿）**：用可控制完成的检查分别停在媒体阶段和字幕阶段，切换到另一个含相同 URI 和相同资源 ID 的草稿，断言新草稿媒体和字幕不变；覆盖 A → B → A、同草稿重新恢复和工程根变化。
- **T4（并发编辑与 `sourceMedia` 广播）**：检测期间修改名称、标签、代理，新增、删除媒体，以及执行会广播 `ChangeDomain.sourceMedia` 的单条/批量重链、替换与外部素材收纳并更新字幕；断言扫描因 `sourceMedia` 失效取消后按最新快照自动重跑完成，其余未变素材仍正确写回离线状态，其他并发修改完整保留。
- **T5（取消、失败与抢占）**：排队中和运行中取消均不写回；宿主抛错时任务为失败且状态不变；导出抢占后恢复可完成，旧执行不能覆盖新执行；会话销毁后不写回。
- **T6（打开与协作）**：调度器暂停时打开草稿仍完成协作重绑且检测显示为等待；恢复调度后检测完成；后台检测失败不会产生未处理异常。
- **T7（撤销与界面）**：检测不新增撤销步骤，不使其他缓存失效；检测期间撤销或重做后旧结果不写回；素材箱卸载后共享检测仍可完成且不触发已销毁界面的更新。
- **T8（回归）**：
  - `packages/studio_editor_ui/test/portability/portability_p1_relative_paths_and_migration_test.dart`
  - `packages/studio_editor_ui/test/portability/portability_p1_sandbox_relocation_audio_parity_test.dart`
  - `packages/studio_editor_ui/test/portability/portability_p2_debounced_save_and_archive_parity_test.dart`
  - `packages/studio_editor_ui/test/portability/portability_p3_workbench_ui_test.dart`
  - `packages/studio_editor_ui/test/capability_d1_media_cache_ui_20261228_test.dart`
  - `packages/studio_editor_ui/test/media_bin_asset_lifecycle_m6_20261225_test.dart`
  - `packages/studio_editor_ui/test/workbench/pro_timeline/proxy_relink_wiring_test.dart`
  - `packages/studio_editor_ui/test/offline_media_relink_panel_x14_20261225_test.dart`
  - `packages/studio_editor_ui/test/group_a_bg_tasks_hardening_20261230_test.dart`
  - `packages/studio_editor_ui/test/group_a_task_center_closure_job_ui_guard_20261230_test.dart`
  - `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`
  - 对三个产品文件和新增测试运行 `flutter analyze`，并检查无新增 `dart:io`。
  - 若既有测试依赖「打开草稿的 Future 返回时检测已完成」，只允许调整等待时机，不得放宽结果断言；其他既有行为失败须先修正规划或实现。
