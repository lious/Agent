# Slice B6 规划：`ExportRailTaskbar` 剪映式深色导出侧栏与底栏任务条无障碍打磨

- **切片编号**：Slice B6（`jiujiu/b6-export-rail-taskbar-polish-20261227`）
- **独立工作区**：`/workspace/studio-jiujiu-b6-export-rail-taskbar-polish-20261227`
- **基线提交**：`3e4ccc41`（`feat/studio-foundation-20261125`）
- **负责人**：`@啾啾`
- **开发流程**：严格遵循 `docs/studio/DEVELOPMENT-PROCESS.md` 四步规范（规划设计 → 4/4 只读审核优化 → 纯 RED → GREEN TDD 编码 → 验证与 4/4 独立复测）。齐 4/4 审批前零 `.dart` 改动。

## 修改记录表

| 版本 | 日期 (UTC+8) | 变更内容 |
| --- | --- | --- |
| R1 | 2026-12-27 | 初稿：完成 `export_rail_taskbar.dart` 剪映式深色表面、无障碍语义、`>=48×48dp` 触控热区、6 项永久诚实锁与零时钟确定性摘要设计，提交 4/4 只读审查。 |
| R2 | 2026-12-27 | 规划 R1 `b1cb0ce2` 经音频、跨端、美术设计、字幕导出 4/4 只读审查通过后，按纯 RED → GREEN 完成编码；补录实证见文末「R2 编码实证」。令牌按 `EditingBayTokens` 真实常量名 `surface` / `surfaceRaised` / `hairline` / `cardRadius` 引用（采纳美术设计审查提示，规划正文中的 `panelSurface` / `borderSubtle` 并非真实常量名，未使用）。 |

## 双总清单完整保留（缺一不可）

### 组 A（2026-12-18 五项核心主线）
1. **Undo/Redo（事务化历史与面板编辑会话）** — 已推进 U1–U11，持续收口。
2. **Agent 时间线路由** — 已推进 AG1–AG20，持续按约束收口。
3. **跨端工程互通与归档** — 已推进 X1–X32，X33 规划审查中。
4. **后台任务中心** — **本切片 B6 直接推进**（继 B1–B5 / M37 后收口主壳挂载的导出侧栏与底部任务条 `export_rail_taskbar.dart`）。
5. **全量测试** — 按用户规则暂停至全部功能与 UI 收口后启动，避免返工。

### 组 B（剩余四项全局规划）
1. **时间线预览与导出一致性（PEC）** — **本切片 B6 强化导出队列诚实边界**，不宣称 PEC 达成。
2. **美术设计与商业化 UI 工作台** — **本切片 B6 直接推进**（剪映式深色工作台表面、抗锯齿裁剪、无障碍播报与 48dp 触控热区）。
3. **音频 / 字幕 / 跨端三条专项线收口** — C29 / M38 / X33 并行推进，本切片零文件冲突。
4. **六端全量可视化交互测试（每端独立 ≥10000 条）** — 暂缓至全部功能与 UI 收口后统一按平台目录落地执行。

## 目标与剪映交互对齐细节

`packages/studio_editor_ui/lib/export_rail_taskbar.dart` 直接挂载在主工作台壳 `desktop_workbench_shell.dart`，承担导出队列预设入队、单任务控制（开始/暂停/恢复/取消/重试/过期重入队）、导出右侧栏、交付检查宿主页以及底部非阻塞任务条。对照剪映深色专业工作台交互与无障碍规范，本切片在不新增任何 import、100% Web-safe、零模态弹窗前提下原位打磨：

1. **100% 向后兼容**：保留 `ProfessionalRenderQueueCore`、`ProfessionalExportRail`、`ProfessionalDeliveryCheckPanel`、`ProfessionalTaskBar`、`ProfessionalInterchangeRail`、`ProfessionalReviewRail` 全部既有构造签名、全部既有 `Key` 与文案约定；`pro-export-caption-burn` 继续保持纯诚实提示，绝不烧录字幕到 MP4 或预览。
2. **剪映式深色表面与抗锯齿裁剪**：
   - `ProfessionalRenderQueueCore` 内每条任务卡片（`pro-queue-job-${job.id}`）升级为基于 `EditingBayTokens`（`panelSurface` / `borderSubtle` / `cardRadius`）的 `Material(clipBehavior: Clip.antiAlias)` 深色表面。
   - `ProfessionalExportRail`、`ProfessionalDeliveryCheckPanel`、`ProfessionalTaskBar` 外层壳体补齐 `Material(clipBehavior: Clip.antiAlias)` 与 `EditingBayTokens` 配色令牌，零硬编码 `Color(0x...)`。
3. **无障碍实时播报与语义收敛**：
   - 为 `pro-queue-capability`、`pro-queue-results`、每条任务状态文本（`pro-queue-job-label-*` / `pro-queue-job-stale-*`）、`pro-export-burn-web-fail`、`pro-export-burn-unwired` 以及底栏任务状态摘要补齐 `Semantics(liveRegion: true)`。
   - 为 4 枚预设入队按钮（`pro-queue-enqueue-*`）、`pro-queue-run`、每条任务的 `开始/暂停/恢复/取消/重试` 按钮、`pro-delivery-check-open`、`m4-taskbar-tab-summary`、`m4-taskbar-tab-pipeline`、`pro-task-bar-open-export` 统一补齐 `MergeSemantics + Semantics(button: true, enabled: ..., selected: ...)` 与 `>=48×48dp`（`EditingBayTokens.minTouch`）触控热区。
4. **永久诚实锁与零时钟确定性摘要**：
   - 在 `ProfessionalRenderQueueCore` 公开 `static const Map<String, bool> permanentHonestyLocks`（6 项：`subtitleBurnInActive: false`、`defaultLimiterEnabled: false`、`previewExportConsistent: false`、`verifiedOnCloudLinuxOnly: true`、`sixPlatformVerified: false`、`directRtcAvailable: false`）。
   - 公开零时钟确定性静态方法 `static String buildDeterministicSummaryText(ProfessionalWorkbenchController controller)`，输出队列总数、按状态计数、过期任务数及 6 项诚实锁键值对，禁用 `DateTime.now` 与 `Timer.`。

## 严格 3 文件边界与零冲突声明

1. `packages/studio_editor_ui/lib/export_rail_taskbar.dart`
2. `packages/studio_editor_ui/test/export_rail_taskbar_b6_20261227_test.dart`（新增）
3. `docs/plans/2026-12-27-slice-b6-export-rail-taskbar-polish.md`（本规划，编码后 R2 补录实证）

与在途 **C29**（`caption_sidecar_bundle_export_strip.dart`）、**M38**（`proxy_prerender_workbench_bar.dart`）、**X33**（`streaming_archive_panel.dart`）零文件冲突；不触碰 `background_task_center_panel.dart`、`background_task_pipeline_panel.dart`、`desktop_workbench_shell.dart` 或任何跨端/音频/字幕业务核心。

## TDD 测试矩阵（T1–T5）与串行回归清单

- **T1（诚实锁与零时钟摘要）**：校验 `ProfessionalRenderQueueCore.permanentHonestyLocks` 6 项锁定值与 `buildDeterministicSummaryText(controller)` 在空队列/已入队/过期任务状态下的确定性输出。
- **T2（预设与队列控制 48dp 热区与按钮语义）**：渲染 `ProfessionalRenderQueueCore`，点击入队与任务动作后验证 `pro-queue-enqueue-*`、`pro-queue-run` 及单任务控制按钮均满足 `>=48×48dp` 且具备 `MergeSemantics + Semantics(button)`。
- **T3（实时播报 liveRegion 与抗锯齿深色表面）**：验证 `pro-queue-capability`、任务状态标签、`pro-export-burn-unwired` 等具备 `Semantics(liveRegion: true)`，且任务卡片与外层面板使用 `Material(clipBehavior: Clip.antiAlias)`。
- **T4（底栏任务条标签切换语义与热区）**：渲染 `ProfessionalTaskBar`，验证 `m4-taskbar-tab-summary`、`m4-taskbar-tab-pipeline`、`pro-task-bar-open-export` 的 `selected` 语义与 `>=48×48dp` 热区，并切换至管线视图无报错。
- **T5（字幕烧录诚实边界与无硬编码红线）**：验证切换 `pro-export-caption-burn` 仅显示诚实提示而不触发烧录，静态扫描零 `package:flutter/material.dart` / `dart:io` / `Timer.` / `DateTime.now` / 硬编码 `Color(0x...)`。

### 既有串行回归（路径均已在 `3e4ccc41` 核实存在）
1. `packages/studio_editor_ui/test/export_rail_taskbar_b6_20261227_test.dart`（新增 T1–T5）
2. `packages/studio_editor_ui/test/background_task_b2_workbench_test.dart`
3. `packages/studio_editor_ui/test/background_task_b3_task_center_test.dart`
4. `packages/studio_editor_ui/test/background_task_b4_e2e_workbench_test.dart`
5. `packages/studio_editor_ui/test/workbench_panel_mounting_m4_20261225_test.dart`
6. `packages/studio_editor_ui/test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 验证口径声明
本切片全部验证仅限云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter Widget 单测，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## R2 编码实证（2026-12-27，UTC+8）

- **审批**：规划 R1 `b1cb0ce2` 已获 `@音频`、`@跨端`、`@美术设计`、`@字幕导出` 4/4 只读审查通过后开工。
- **纯 RED**：仅新增 `test/export_rail_taskbar_b6_20261227_test.dart`、零改 `lib/`，`flutter test --no-pub --concurrency=1` → `B6_PURE_RED_EXIT_CODE=1`，失败原因为 `Member not found: 'permanentHonestyLocks'` / `'ProfessionalRenderQueueCore.buildDeterministicSummaryText'`。
- **实现**：
  - `ProfessionalRenderQueueCore` 公开 `static const Map<String, bool> permanentHonestyLocks`（6 项）与零时钟 `static String buildDeterministicSummaryText(ProfessionalWorkbenchController controller)`（`totalCount`、按 `RenderJobStatus` 各状态计数、`staleCount`、6 项诚实锁键值对）。
  - 任务卡片 `pro-queue-job-${job.id}` 由 `Card` 改为 `Material(clipBehavior: Clip.antiAlias)`，`surfaceRaised` + `hairline` 描边 + `cardRadius`；`ProfessionalExportRail`、`ProfessionalDeliveryCheckPanel` 外壳改为 `Clip.antiAlias` + `EditingBayTokens.surface`；`pro-task-bar` 补 `Clip.antiAlias`。
  - `pro-queue-capability`、`pro-queue-results`、`pro-queue-job-label-*` / `pro-queue-job-stale-*`、`pro-export-burn-web-fail`、`pro-export-burn-unwired`、底栏任务状态摘要补 `Semantics(liveRegion: true)`；两枚烧录诚实提示 Chip 另加 `MergeSemantics` 使 liveRegion 合并到芯片节点。
  - 4 枚预设入队按钮、`pro-queue-run`、单任务开始/暂停/恢复/取消/重试、`pro-delivery-check-open`、`m4-taskbar-tab-summary`、`m4-taskbar-tab-pipeline`、`pro-task-bar-open-export` 补 `MergeSemantics + Semantics(button, enabled, selected)` 与 `>=48×48dp` 热区；既有构造、Key、文案与回调保持不变。
  - `pro-export-caption-burn` 仍只切换诚实提示，不触发任何烧录。
- **GREEN**：B6 新增测试 `+5: All tests passed!`。
- **静态分析**：`flutter analyze --no-pub lib/export_rail_taskbar.dart test/export_rail_taskbar_b6_20261227_test.dart` → `No issues found!`。整包 `flutter analyze --no-pub` 仍有仓库既有告警（基线 130 条，本切片后 122 条，未新增）。
- **串行回归（`--concurrency=1`）**：B6 `5` + B2 `4` + B3 `4` + B4 `6` + M4 `7` + EditingBayTokens `3` → **`29/29 All tests passed!`**。
- **红线扫描**：库文件零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `Color(0x` / `showDialog` / `AlertDialog` / `DateTime.now` / `Timer.`，零新增 import，继续使用 `package:material_ui/material_ui.dart`。
- **口径**：仅限云端 Linux 静态检查与串行 Flutter Widget 单测，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
