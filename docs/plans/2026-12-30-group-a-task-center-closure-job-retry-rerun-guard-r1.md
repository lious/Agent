# 组 A：后台任务中心闭包型任务（`runScheduled`）重试/重跑失真与永久 `running` 卡死守卫（R1）

- **日期**：2026-12-30
- **分支**：`feat/studio-foundation-20261125`（基于远端 `a9c2a3a610b0ad4aee71b13ad1b4377bfd47c9a2`）
- **归属**：组 A #4（后台任务中心：接入功能、叠加顺序、互斥、改前面是否重算后面、UI 显示进度与管理）
- **责任人**：啾啾（须 字幕导出 / 音频 / 跨端 / 美术设计 4/4 审核同意后编码）

## 1. 背景与已复现问题

只读审计与独立 Dart 脚本复现证实，当前工作台经由 `BackgroundTaskCoordinator.runScheduled(...)` 提交的 13 处长耗时任务（本地 Whisper ASR、视觉追踪、人像抠图、语音增强、场景切点检测、字幕翻译、素材导入、重链、外部媒体收集、代理生成、预渲染、流式归档打包/解包、胶片条/波形按需提取）均由调用方传入一次性闭包并 `await` 返回值，再在调用方执行带代际/撤销/防陈旧守卫的结果写回。

`BackgroundTaskCoordinator`（`packages/studio_media_cache/lib/src/scheduler/task_coordinator.dart:226-231`）在任务完成、终态失败或取消时会移除 `_jobRunners[jobId]`（`:364, :428, :447, :460, :475, :503`），此时原调用方已返回。但 `TaskCenterSummary.build`（`task_center_view_model.dart:250-253`）仍对所有后台任务无条件开放 `canRetry` 与 `canRerunStaleBackground`，并同时暴露在两处 UI（`background_task_center_panel.dart:738-765`、`background_task_pipeline_panel.dart:580-615`）：

1. **AI / 归档等无通用 runner 的任务**：用户在任务中心点击「重试」或「重跑 / 一键重算」后，`scheduler.retryFailed` / `scheduler.rerunStaleJob` 将任务置为 `running`，但 `_runnerFor(job)` 返回 `null`（`task_coordinator.dart:385`），任务**永久卡在 `running`**，即使「全部暂停/恢复」也无法恢复。
2. **代理 / 导入 / 重链等有通用 runner 的任务**：`_runnerFor(job)` 退回到 `_runners[job.kind]` 执行脱离调用方的通用 runner，既不会把代理绑定回素材、也不会导入或重链进工程，却在任务中心显示「已完成」，形成**虚假成功**。

## 2. 目标与边界

### 2.1 目标
- 彻底阻止对 `runScheduled` 闭包型任务从后台任务中心或 `BackgroundTaskCoordinator` 执行脱离调用方与写回守卫的「重试」/「重跑 / 一键重算」。
- 两个后台任务 UI 面板（`background_task_center_panel.dart` 与 `background_task_pipeline_panel.dart`）通过共享 `TaskCenterSummary.build` 自动隐藏闭包型任务的误导性「重试」/「重跑 / 一键重算」按钮，并在原因文案中明确引导用户返回原功能面板重新触发。
- 保留**所有非闭包型任务**（直接经 `scheduler.enqueue` 入队且由已注册 `BackgroundTaskRunner` 驱动的常规后台任务，以及 `RenderQueue` 导出任务）的原有「重试」/「重跑」能力与全部现有测试行为 100% 不变。

### 2.2 明确不做的事（边界）
- 本切片不改动任何 `runScheduled` 调用方（AI、代理、导入、重链、归档、胶片条、波形）的业务逻辑与写回守卫，也不尝试直接重放已失效闭包（其局部状态与代际守卫已过期）。
- 本切片不改动 `project_invalidation_bridge.dart` 的自动失效重入队路径（另立独立切片处理）。
- 本切片不改动任何诚实性门禁、不引入 `dart:io`、不修改任何现有测试文件。

## 3. 具体设计（仅改 `packages/studio_media_cache` 4 个文件）

1. **`packages/studio_media_cache/lib/src/scheduler/scheduler_exceptions.dart`**
   - 在 `BackgroundSchedulerErrorCode` 新增机器码：
     ```dart
     static const jobNotRerunnable = 'JOB_NOT_RERUNNABLE';
     ```
2. **`packages/studio_media_cache/lib/src/scheduler/background_job.dart`**
   - 新增常量与只读 getter（纯 Dart，零 `dart:io`，自动随 `metadata` 持久化并在 `rerunStaleJob` 复制）：
     ```dart
     const String kBackgroundJobClosureOwnedMetaKey = '_closureOwned';
     ```
     在 `BackgroundMediaJob` 上增加：
     ```dart
     bool get isClosureOwned => metadata[kBackgroundJobClosureOwnedMetaKey] == 'true';
     ```
3. **`packages/studio_media_cache/lib/src/scheduler/task_coordinator.dart`**
   - `runScheduled<T>(...)` 入队前构造 `taggedRequest`：完整复制 `BackgroundMediaJobRequest` 的全部 18 个字段（含 `jobId`、`fingerprint`、`priority`、`estimatedBytes`、`distanceToPlayheadMs`、`createdAt`、`sourceId`、`kind`、`dependsOn`、`requiredResources`、`writeLocks`、`targetClipId`、`userConfirmedWriteback`、`projectId`、`generation`、`progressIndeterminate`、`userInitiated`），仅在 `metadata` 中浅拷贝合并 `{...request.metadata, kBackgroundJobClosureOwnedMetaKey: 'true'}` 后交给 `scheduler.enqueue(taggedRequest)`（不修改调用方传入的 `request.metadata`）。
   - `retryFailed(String jobId)`：在调用 `scheduler.retryFailed(jobId)` **之前**检查 `final current = scheduler.job(jobId);`，若 `current != null && current.isClosureOwned`，直接抛出 `BackgroundSchedulerException(BackgroundSchedulerErrorCode.jobNotRerunnable, ...)`，保持原任务状态不变。
   - `rerunStaleJob(String jobId, ...)`：在调用 `scheduler.rerunStaleJob(...)` **之前**检查 `final current = scheduler.job(jobId);`，若 `current != null && current.isClosureOwned`，直接抛出 `BackgroundSchedulerException(BackgroundSchedulerErrorCode.jobNotRerunnable, ...)`，保持原任务 `stale` 标记不变且不创建孤儿任务。
   - `_runnerFor(BackgroundMediaJob job)`：当 `_jobRunners[job.jobId] == null` 且 `job.isClosureOwned` 时直接返回 `null`（永不退回 `_runners[job.kind]` 或 `defaultRunner`），形成防绕过双保险。
4. **`packages/studio_media_cache/lib/src/scheduler/task_center_view_model.dart`**
   - `TaskCenterSummary.build(...)` 中对 `BackgroundMediaJob`：
     - `canRetry: !job.isClosureOwned && (job.status == BackgroundMediaJobStatus.failed || job.status == BackgroundMediaJobStatus.blockedByDependency)`
     - `canRerunStaleBackground: !job.isClosureOwned && job.stale && !job.status.isActive`
   - `_reasonForBackgroundJob(...)`：
     - 若 `job.stale && !job.status.isActive` 且 `job.isClosureOwned`：返回 `已失效（${job.staleReason}），请返回原功能面板重新触发`（无 `staleReason` 时返回 `上游已变动，请返回原功能面板重新触发`）。
     - 若 `failed` / `blockedByDependency` 且 `job.isClosureOwned`：在原失败文案后追加 `；请返回原功能面板重新触发`。
     - 非闭包型任务文案与按钮逻辑 100% 保持原样。

## 4. 跨端 / 音频 / 字幕导出 / 美术设计影响核查

- **跨端**：纯 Dart（`studio_media_cache/lib/src/scheduler/`），零 `dart:io`，Web / Desktop / 移动端六端一致生效；`_closureOwned` 存入 `Map<String, String> metadata` 天然兼容持久化 JSON 编解码与向前/向后兼容。
- **音频 / 字幕导出**：本地 Whisper ASR、语音增强、字幕翻译、波形提取等闭包型任务失败或因上游变动失效后，不再在任务中心点击重试/重跑卡死在 `running` 或触发脱离写回守卫的伪成功；用户可依据原因提示回到对应面板重新触发。
- **美术设计**：`background_task_center_panel.dart` 与 `background_task_pipeline_panel.dart` 均复用 `TaskCenterSummary.build`，自动隐藏无效按钮并展示清晰中文原因，不破坏卡片布局、触控热区或暗色 Token。

## 5. 测试计划（仅新增测试文件，不改现有测试）

新增测试：
1. `packages/studio_media_cache/test/group_a_closure_job_retry_rerun_guard_20261230_test.dart`：
   - T1：`runScheduled` 自动写入 `_closureOwned: 'true'`（不修改调用方原 map），且保留 `request` 全部字段与去重行为。
   - T2：闭包型任务失败后，`TaskCenterSummary.build` 返回 `canRetry == false` 且原因含「返回原功能面板重新触发」；直接调用 `coordinator.retryFailed` 抛出 `JOB_NOT_RERUNNABLE`，原任务保持 `failed` 不卡 `running`。
   - T3：闭包型任务完成并被标为 `stale` 后，`TaskCenterSummary.build` 返回 `canRerunStaleBackground == false` 且原因含「返回原功能面板重新触发」；直接调用 `coordinator.rerunStaleJob` 抛出 `JOB_NOT_RERUNNABLE`，原任务保持 `stale == true` 且不产生新任务。
   - T4：即使已注册同 `BackgroundTaskKind` 通用 runner，绕过 `coordinator.retryFailed` 直接调用 `scheduler.retryFailed` + `reconcileWithScheduler()` 时，`_runnerFor` 仍不会执行脱离调用方的通用 runner。
   - T5：常规 `scheduler.enqueue`（非闭包型）任务的 `canRetry` / `canRerunStaleBackground`、`coordinator.retryFailed`、`coordinator.rerunStaleJob` 与原有中文原因文案 100% 保持不变。
2. `packages/studio_editor_ui/test/group_a_task_center_closure_job_ui_guard_20261230_test.dart`：
   - Widget 测试验证 `BackgroundTaskCenterPanel` 与 `BackgroundTaskPipelinePanel` 两个 UI 面板对失败/失效的闭包型任务均不渲染「重试」/「重跑」/「一键重算」按钮并显示引导文案，同时对常规非闭包型任务仍正常渲染对应按钮。

回归必跑：
- `packages/studio_media_cache/test/background_task_b1_test.dart`
- `packages/studio_media_cache/test/background_task_b3_view_model_test.dart`
- `packages/studio_media_cache/test/background_task_b4_e2e_stress_test.dart`
- `packages/studio_media_cache/test/group_a_step3_t20_t21_t22_scheduler_20261228_test.dart`
- `packages/studio_editor_ui/test/background_task_center_panel_m37_20261226_test.dart`
- `packages/studio_editor_ui/test/background_task_pipeline_panel_b5_20261227_test.dart`
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（带 `/tmp/sqlite-3541-step5`）
- `flutter analyze` 0 问题。
