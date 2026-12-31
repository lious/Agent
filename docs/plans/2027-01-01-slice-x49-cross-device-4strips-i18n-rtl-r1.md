# Slice X49 规划 R1：跨端核心执行链路 4 块诊断条（分片 / 汇合 / 重试 / 断点续传）5 语种与阿语 RTL 接入

> **阶段声明**：本文件为 **纯规划设计文档（R1）**，本提交不改动任何 `.dart` 或生产代码。遵循先规划设计 → 自我审核优化 → 4/4 同行审查通过（含 `@啾啾` 放行）→ 严格纯 RED → GREEN TDD 编码与串行验证 → 4/4 独立代码复测 → `@啾啾` 统一合入 `feat/studio-foundation-20261125` 的四步流程。

**Goal**：在已完成 M47 动态皮肤 100% 清零（X45–X48）的基础上，为跨端算力调度核心执行链路的 4 块诊断条——`CrossDeviceWorkloadPartitionStrip`、`CrossDeviceChunkAssemblyStrip`、`CrossDeviceChunkRetryOrchestratorStrip`、`CrossDeviceWorkloadCheckpointResumeStrip`（合计 97 处硬编码中文 UI 文案）——完整接入 5 语种（`zh-CN` / `en` / `ja` / `es` / `ar`）与阿语 RTL 镜像布局及技术标识 LTR 守卫，且在无 `WorkbenchLocaleScope` 时默认 `zh-CN` 100% 保持既有中文文案与全部公开 `Key` 向后兼容。

**Architecture**：新增独立纯 Dart / Web-safe 强类型文案目录 `packages/studio_editor_ui/lib/cross_device_execution_4strips_i18n.dart`，直接复用 `WorkbenchLocaleScope.maybeOf(context)` 与 `packages/studio_i18n_a11y` 的 5 语种枚举及 RTL 判断，不修改任何共享 barrel 文件。4 块诊断条仅替换用户可见文案并包裹技术标识区间为 `Directionality(textDirection: TextDirection.ltr)`，不改变既有业务算法、剪贴板确定性机器摘要协议、`ValueKey`、`directRtcAvailable == false` 不可关闭诚实锁及 M47 动态皮肤令牌。

**Tech Stack**：Flutter / Dart（`packages/studio_editor_ui`、`packages/studio_i18n_a11y`、`package:material_ui/material_ui.dart`），云端 Linux 串行测试（`flutter test --no-pub --concurrency=1`）。

---

## 一、保留总清单（完整继承，严禁删减或替换）

### 1. 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（继续暂停）

### 2. 组 B（剩余总清单）
1. 时间线预览与导出一致（PEC）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（继续暂停）

### 3. 2026-12-31 两项商业化总清单（增补，不替代组 A / 组 B）
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规。

---

## 二、跨端 UI 5 语种 + RTL 盘点与 3 切片收口路线图

基于 `origin/feat/studio-foundation-20261125`（`1cede131`）实盘结果：`packages/studio_editor_ui/lib/*cross_device*.dart` 共 15 份文件（全部已完成 M47 动态皮肤清零），其中 3 份已在 X43 完成 5 语种 + RTL 接入（`cross_device_dispatch_diagnostics_dock.dart`、`cross_device_project_handoff_panel.dart`、`cross_device_panels_i18n.dart`），剩余 **12 块诊断条**按业务域拆分为 3 个零冲突切片依次收口：

- **Slice X49（本切片，97 处硬编码中文）**：核心执行链路 4 块——分片规划（25）、产物汇合（20）、失败重试编排（22）、检查点与断点恢复（30）。
- **Slice X50（后续）**：节点治理与审计包 4 块——`cross_device_lease_watchdog_strip.dart`、`cross_device_peer_drain_strip.dart`、`cross_device_peer_quarantine_strip.dart`、`cross_device_session_audit_bundle_strip.dart`。
- **Slice X51（后续）**：调度总览收口 4 块——`cross_device_multi_workload_scheduler_strip.dart`、`cross_device_execution_finalizer_strip.dart`、`cross_device_audit_handoff_comparator_strip.dart`、`cross_device_fleet_diagnostics_strip.dart`。

---

## 三、严格 7 文件范围与零冲突核验

经核对 `origin/feat/studio-foundation-20261125`（`1cede131`）`docs/plans/HANDOFF.md` 认领表及当前在途切片（`@美术设计` M59、`@音频` A46、`@字幕导出` C47、`@啾啾` PEC ③-b / ②-c），本切片严格限定以下 **7 个文件**，与其他助手全部切片 **零文件冲突**：

| # | 操作 | 精确路径 | 职责说明 |
| --- | --- | --- | --- |
| 1 | 新增 | `packages/studio_editor_ui/lib/cross_device_execution_4strips_i18n.dart` | 4 块核心执行链路诊断条的 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）强类型文案目录；复用 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 时默认 `zh-CN` 保持 100% 历史中文文案兼容 |
| 2 | 修改 | `packages/studio_editor_ui/lib/cross_device_workload_partition_strip.dart` | 25 处硬编码中文接入 `CrossDeviceExecution4StripsStrings`；技术标识（schema ID、微秒区间、`directRtcAvailable=false` 诚实标签等）包裹 `Key('x49_partition_technical_ltr')` LTR 守卫 |
| 3 | 修改 | `packages/studio_editor_ui/lib/cross_device_chunk_assembly_strip.dart` | 20 处硬编码中文接入 5 语种；技术标识（`sessionId`/`workloadId`/微秒进度/`directRtcAvailable=false` 诚实横幅）包裹 `Key('x49_assembly_technical_ltr')` LTR 守卫 |
| 4 | 修改 | `packages/studio_editor_ui/lib/cross_device_chunk_retry_orchestrator_strip.dart` | 22 处硬编码中文接入 5 语种；技术标识（`sessionId`/`workloadId`/避让节点 ID/`directRtcAvailable=false` 诚实横幅）包裹 `Key('x49_retry_technical_ltr')` LTR 守卫 |
| 5 | 修改 | `packages/studio_editor_ui/lib/cross_device_workload_checkpoint_resume_strip.dart` | 30 处硬编码中文接入 5 语种；技术标识（`sessionId`/`workloadId`/分片微秒区间 `artifactDigest`）包裹 `Key('x49_checkpoint_technical_ltr')` LTR 守卫 |
| 6 | 新增 | `packages/studio_editor_ui/test/cross_device_4strips_5locale_rtl_i18n_x49_20270101_test.dart` | T1–T6 自动化验证（无 Scope 默认兼容、5 语种热切换与英文展示层零 CJK、阿语 RTL × 浅色/高对比度浅色 × 3 视口零溢出与 4 处 LTR 守卫、Fail-Closed 与诚实锁 5 语种校验、静态红线守卫） |
| 7 | 本文件 | `docs/plans/2027-01-01-slice-x49-cross-device-4strips-i18n-rtl-r1.md` | R1 纯规划设计文档（实施后补录 R2 实测结果） |

### 明确不修改边界（红线保护）
- 不修改 `packages/studio_editor_ui/lib/studio_editor_ui.dart` 共享 barrel、`packages/studio_i18n_a11y/lib/studio_i18n_a11y.dart` 共享 barrel、`workbench_editing_bay_theme.dart`。
- 不修改任何已有确定性剪贴板摘要（`format*Summary` 等机器可读字段保持向后兼容）、公开 `ValueKey`、以及 4 块诊断条的 `directRtcAvailable == false` / `verifiedOnLinuxOnly == true` 不可关闭诚实锁。
- 不修改 `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`remainingAcceptance`、`docs/implementation/`、字幕导出与零烧录边界、音频 underrun / `SetAudioTrackState` / `syncLock`、或编辑器逆操作主路径。

---

## 四、剪映交互对齐与多语言 / RTL 设计细则

1. **剪映专业工作台多语言交互对齐**：
   - 状态徽章、筛选胶囊、主操作按钮（「重新规划分片」「收集待重试分片」「复制摘要」）、Fail-Closed 拦截横幅与空筛选提示全部随 `WorkbenchLocaleScope` 即时热切换，不重置当前筛选态或交互参数（如 `maxAttemptsPerChunk`、`excludeFailedPeers`、`fallbackToLocalOnExhausted`、`localRole`、`workloadKind`）。
   - 所有用户可见中文文案保持自然专业术语，严禁出现「剪映式」字样。
   - 保持全部交互控件 `>= 48×48dp` 触控目标、`MergeSemantics + Semantics(button, enabled, selected)`、`Semantics(liveRegion: true)` 与 `BorderRadius.circular(EditingBayTokens.cardRadius)`，继续 100% 沿用 `EditingBayPalette.of(context)`（零 `Color(0x` 硬编码、零静态 `EditingBayTokens` 颜色引用、零 `package:flutter/material.dart`、零 `showDialog`/`AlertDialog`）。
2. **阿语 RTL（`StudioLocale.ar`）镜像与技术标识 LTR 守卫**：
   - 在 `Directionality(textDirection: TextDirection.rtl)` 下，4 块诊断条的标题行、筛选栏、指标卡片、按钮行与列表项自动镜像排布，三档视口（`1280×900` 桌面宽屏、`1024×768` 中屏、`390×844` 窄屏）均无 `RenderFlex` 溢出。
   - 4 块诊断条内嵌的协议/微秒/标识符行分别使用显式 `Directionality(key: const Key('x49_<strip>_technical_ltr'), textDirection: TextDirection.ltr, child: ...)`，确保 `[startUs, endUs) us`、`studio.computeWorkloadPartition.v1`、`directRtcAvailable=false`、`sessionId`/`workloadId`/`artifactDigest` 在阿语 RTL 下不被双向算法反转错乱。
3. **默认向后兼容策略**：
   - 当调用方未外包 `WorkbenchLocaleScope` 时，`CrossDeviceExecution4StripsStrings.of(context)` 回退至 `StudioLocale.zhCn`，4 块诊断条的默认中文文案与既有测试断言 100% 一致，零破坏性变更。

---

## 五、TDD 实施步骤（待 4/4 审查通过后执行）

1. **严格纯 RED 阶段**（零 `lib/` 改动）：
   - 先仅新增 `packages/studio_editor_ui/test/cross_device_4strips_5locale_rtl_i18n_x49_20270101_test.dart`（T1–T6，仅依赖公开 widget、`WorkbenchLocaleScope`、`EditingBayThemeScope` 与 `Key` 断言，确保干净编译）。
   - 串行运行 `flutter test --no-pub --concurrency=1 test/cross_device_4strips_5locale_rtl_i18n_x49_20270101_test.dart`，确认 **T1 通过、T2–T5 真实断言失败（非编译错误）**，留存 `X49_PURE_RED_EXIT_CODE=1` 实证。
2. **GREEN 阶段**：
   - 新增 `cross_device_execution_4strips_i18n.dart` 并接入 4 块诊断条。
   - 串行运行 `flutter analyze --no-pub`（6 份改动/新增 Dart 文件零告警）。
   - 严格串行回归（`--concurrency=1`）：
     1. `test/cross_device_4strips_5locale_rtl_i18n_x49_20270101_test.dart`（T1–T6）
     2. `test/cross_device_4strips_dynamic_skin_x46_20270101_test.dart`
     3. `test/cross_device_workload_partition_strip_x22_20261225_test.dart`
     4. `test/cross_device_chunk_assembly_strip_x21_20261225_test.dart`
     5. `test/cross_device_chunk_retry_orchestrator_strip_x20_20261225_test.dart`
     6. `test/cross_device_workload_checkpoint_resume_strip_x26_20261226_test.dart`
     7. `test/cross_device_workload_checkpoint_resume_strip_20261219_test.dart`
3. **收尾核验**：确认 `git status` 干净、仅含严格 7 文件、`origin push=DISABLED`、`Grok Bot <grok-bot@example.invalid>`，提请 4/4 独立只读复测。

---

## 六、诚实口径声明

本切片验收口径仅限 **云端 Linux 静态检查与串行 Flutter Widget / 单元测试**，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机局域网/公网实测、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用（`directRtcAvailable == false` 永久锁定）或任意 ASS 无损往返。

---

## 七、R1 自我审核与修改记录

- **R1 自审检查（2027-01-01）**：
  1. 逐字核对 4 份目标源码行号与硬编码中文数（25 + 20 + 22 + 30 = 97 处）及全部既有回归测试路径，零占位符、零 TODO/TBD。
  2. 核对 `origin/feat/studio-foundation-20261125`（`1cede131`）`HANDOFF.md` 认领表及所有在途切片（`M59`/`A46`/`C47`/`PEC ③-b`/`PEC ②-c`），确认严格 7 文件零冲突、不触碰任何共享 barrel。
  3. 确认纯 RED 测试设计无需引用未建符号即可干净编译并稳定命中真实行为断言失败。

- **R2 实施与实测记录（2027-01-01，4/4 审查通过后按严格纯 RED → GREEN 完成）**：
  - **纯 RED**：未改 `lib/` 前仅新增 `cross_device_4strips_5locale_rtl_i18n_x49_20270101_test.dart`，串行实跑 → `X49_PURE_RED_EXIT_CODE=1`（`+2 -4`，T2/T3/T5/T6 真实断言失败，零编译错误）；
  - **GREEN**：新增 `cross_device_execution_4strips_i18n.dart` 并完成 4 块诊断条 97/97 处硬编码中文清零与 4 处技术 LTR 守卫（`x49_partition_technical_ltr`、`x49_assembly_technical_ltr`、`x49_retry_technical_ltr`、`x49_checkpoint_technical_ltr`）；
  - **静态检查**：`flutter analyze --no-pub` 6 项 → `No issues found!`；
  - **7 文件严格串行回归**（`--concurrency=1`：`x49` + `x46` + `x22` + `x21` + `x20` + `x26` + `checkpoint_resume_20261219`）→ 全绿通过。
