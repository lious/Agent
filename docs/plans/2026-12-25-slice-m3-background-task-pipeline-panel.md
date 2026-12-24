# Slice M3 规划：剪映式后台任务中心与队列管线内联面板 + M2 回退条收口

- **基线**：`5978ed40`（`origin/feat/studio-foundation-20261125`）
- **独立工作区 / 分支**：`/workspace/studio-art-m3-task-pipeline-20261225` / `art/m3-background-task-pipeline-panel-20261225`（`remote.origin.pushurl = DISABLED`）
- **负责**：美术设计

## 1. 剪映交互对齐与真实接口映射（零发明接口）
- **不阻塞、无弹窗**：直连 `controller.session.backgroundScheduler.snapshot()` 与既有 `buildTaskCenterSummary(controller)`，顶部汇总运行/排队/暂停/失效/失败计数、总进度条、全局暂停/恢复（`backgroundCoordinator.pauseAll()` / `resumeAll()`）、清理已完成（`clearFinished()`）及 `TaskCenterFilter` 筛选芯片。
- **DAG 串联叠加先后顺序**：每张任务卡片直接读取 `BackgroundMediaJob.dependsOn` 展示上游依赖链；上游失败时显示 `TaskCenterRowState.blockedByDependency` 阻塞徽标。
- **互斥排队提示**：读取 `BackgroundMediaJob.writeLocks`（同目标写锁互斥）、`requiredResources`（`TaskResourceSlot`）与 `waitReason`，以 `EditingBayTokens.statusWarn` 徽标清晰提示排队原因。
- **前序改动失效与重算**：当 `stale == true`（或 `staleExportJobIds` 命中）时展示 `staleReason` 并提供一键重算（后台任务走 `backgroundCoordinator.rerunStaleJob(id)`，导出任务走 `controller.reEnqueueStaleExport(id)`）；常驻「零烧录守卫」徽标说明字幕变更绝不连带失效视频代理/导出缓存。
- **统一进度 / 取消 / 重试**：单任务内联进度条、`attempt` 次数、`errorMessage`、取消（`backgroundCoordinator.cancel(id)` / `cancelRender(id)`）、重试（`retryFailed(id)` / `queue.retry(id)`），全部按钮 `>=48×48dp`（`EditingBayTokens.minTouch`）。
- **M2 非阻塞备注收口**：将 `AgentAppliedHistoryStrip` 提升到审批卡片外独立渲染（审批卡片关闭后仍可 1 步撤销），并在「新建会话」时同步清空 `_appliedHistory`。

## 2. 视觉与红线约束
- 100% Web-safe：零 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `Color(0x` / `showDialog` / `DateTime.now` / `Timer.`。
- 纯 `EditingBayTokens`：运行 `statusInfo`、等待/互斥/暂停/失效 `statusWarn`、失败/依赖阻塞 `statusError`、完成 `statusOk`、激活筛选与主操作 `accent`/`onAccent`。
- 三端自适应：`1280×800` / `390×844` / `844×390` 全交互 `>=48×48dp` 零溢出（云端 Linux Widget 本机口径，不宣称真机验收）。

## 3. R1 4/4 审查修改记录表
| 轮次 | 审查人 | 结论 | 关键要点与落地状态 |
| --- | --- | --- | --- |
| R1 | 啾啾 | 通过 ✅ | 核实 `BackgroundMediaJob` 真实字段与零冲突边界、收口 M2 回退条与 `harness.undoTimeline()` 文档说明 — 已全部落地 |
| R1 | 字幕导出 | 通过 ✅ | 确认零烧录边界（字幕变更不连带失效视频代理/导出缓存）与 C1/C2 零冲突 — 已落地常驻零烧录守卫徽标 |
| R1 | 音频 | 通过 ✅ | 确认零触碰 `native/` / Pulse / limiter / `syncLock` / A6 文件 — 已遵守 |
| R1 | 跨端 | 通过 ✅ | 确认 100% Web-safe 与三端 `>=48×48dp` 零溢出 — 已在 T6 静态与多视口断言 |
