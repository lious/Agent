# Slice M36 规划 R1：`ModelPackManagerPanel` 剪映式深色模型包管理面板、四态总览徽标与无障碍触控打磨

> **日期**：2026-12-26  
> **负责助手**：美术设计  
> **工作区 / 分支 / 基线**：`/workspace/studio-art-m36-model-pack-manager-dark-touch-20261226` · `art/m36-model-pack-manager-dark-touch-20261226` · 基线 `e5610241`（`origin push=DISABLED`）  
> **当前状态**：**代码已按纯 RED → GREEN 完成实现与验证（R2），提请 4/4 同伴独立只读复测**  
> **诚实口径声明**：本切片仅在云端 Linux CPU 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；零 MP4/预览烧录、不下载大模型权重、不存储用户 Hugging Face Token、不伪造 V-017 文件摘要、不授商业许可（`licenseStatus=unknown / allow_with_warning`），手动剪辑始终可用。

---

## 0. 全局路线图对齐（保留组 A / 组 B 双总清单）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片仅打磨模型包目录与传输面板的深色视觉与无障碍反馈，不改编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：本切片不改 Agent 路由代码）
3. **跨端工程互通与归档**（保留：100% Web-safe，不修改 `schemas/project.schema.json` 或 SQLite `user_version=9`）
4. **后台任务中心**（保留：保留既有 `EditorModelPackTransferController` 的 `Install`/`Resume`/`Pause`/`Cancel`/`Uninstall` 与进度条语义，不改后台任务队列协议）
5. **全量测试**（保留：本切片新增 M36 T1–T5，并串行回归 `model_pack_manager_ui_test.dart`、`model_pack_transfer_ui_test.dart`、`workbench/editing_bay/editing_bay_components_test.dart` 与 `strip_editing_bay_tokens_conformance_20261219_test.dart`；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致（PEC）**（保留：`previewExportConsistent=false` 诚实锁不变）
7. **美术设计与商业化 UI 工作台**（**本切片 M36 直接推进桌面/移动主壳 `shell_panel_host.dart` 真实挂载的 `ModelPackManagerPanel` 的剪映式高对比深色卡片层级、四态就绪徽标、无障碍触控与零时钟确定性目录摘要闭环**；完全原创素材与 `EditingBayTokens` 规范，零硬编码 `Color(0x...)`，零弹窗，`>=48×48dp` 触控）
8. **音频 / 字幕 / 跨端三条专项线收口**（保留：零触碰音频、字幕导出、跨端协议、barrel 或 schema）
9. **六端全量可视化交互测试**（保留：本切片仅限云端 Linux 静态与 Widget 单测，不宣称六端真机完成）

---

## 1. 现状核对与剪映（CapCut / Jianying）交互对齐

核对基线 `e5610241` 上 `packages/studio_editor_ui/lib/model_pack_manager.dart`（653 行，真实挂载于 `shell_panel_host.dart` 紧邻 `AiWorkbenchActionPanel`），其 `ModelPackManagerPanel` 已接入 `EditingBayTheme.wrap` 与 `EditingBayHonestyFrame`，具备本地包状态展示、可选传输控制（Install/Resume/Pause/Cancel/Uninstall + 进度条）、能力预检列表与 V-017 受限 Token 预检入口，但对照剪映深色专业剪辑台「模型与扩展管理」视觉层级与 M30–M35 统一规范存在五处明确缺口：

1. **顶部缺少剪映式四态目录总览徽标 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：用户展开面板时无法通过高对比语义色彩一眼区分当前模型包目录的汇总态：存在传输/受限错误（`transfer?.lastErrorCode != null || catalog.gatedErrorCode != null`）→ 异常告警；正在传输（`transfer?.isBusy == true`）→ 传输中；存在已就绪包（`readyCount > 0`）→ 已就绪（显示 `readyCount/totalCount`）；全部未就绪 → 未安装（本地手动剪辑可用）。
2. **模型包行、能力预检行与磁盘/传输区缺少 `EditingBayTokens` 深色分区卡片层级**：当前 `_packRow`、`officialEditorAiCapabilities` 的 `ListTile` 与 `_diskBanner` 均为裸排布，缺少 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)` + `EditingBayTokens.hairline` 描边 + `BorderRadius.circular(EditingBayTokens.cardRadius)` 的剪映式分组卡片与语义配色。
3. **全部操作按钮缺少 `MergeSemantics + Semantics(button: true, enabled: ...)`，横幅缺少 `liveRegion`**：`Install`/`Resume`/`Pause`/`Cancel`/`Uninstall` 与 `Submit token for gated preflight` 均为裸 `OutlinedButton`；`model-pack-license-banner`、`model-pack-disk-banner`、`model-pack-transfer-status-<id>` 与 `gated-error` 缺少 `Semantics(liveRegion: true)`。
4. **缺少公开 `permanentHonestyLocks`（5 项）与零时钟确定性目录摘要 `buildDeterministicCatalogSummary` + 一键复制闭环**：排障或验收时无法一键复制不含系统时钟、绝不包含任何原始 Token 的稳定目录摘要；`copySummaryKey` 点击后写剪贴板并展示 `copiedNoticeKey`（`liveRegion`），在 `_onChange()`（catalog/transfer 状态变更）或 `didUpdateWidget` 切换 `controller`/`transfer` 时无 `Timer` 自动复位。
5. **三视口（`1280×800`、`390×844`、`844×390`）零溢出与 `>=48×48dp` 触控**：标题行、状态徽标、磁盘摘要与传输按钮统一采用响应式 `Wrap` 并保持全部按钮 `>=48×48dp`（`EditingBayTokens.minTouch`）。

---

## 2. 编码边界与接口设计（齐 4/4 后实施，严格 3 文件）

### 2.1 允许变更文件清单（与主线 `e5610241` 及在途 C26 / X29 / M35 / AG18 严格零文件冲突）
1. `packages/studio_editor_ui/lib/model_pack_manager.dart`
2. `packages/studio_editor_ui/test/model_pack_manager_m36_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-m36-model-pack-manager-dark-touch.md`（R2 补录 4/4 审批与 RED → GREEN 证据）

### 2.2 兼容签名、新增 Key 与纯静态方法
- **100% 兼容构造签名**：`const ModelPackManagerPanel({super.key, this.controller, this.transfer, this.onSummaryCopied});`（仅新增可选 `final ValueChanged<String>? onSummaryCopied;`）；100% 保留全部控制器逻辑、Token 不落盘守卫、V-017 摘要不伪造规则及全部既有 Key（`model-pack-manager-panel`、`model-pack-license-banner`、`model-pack-manual-edit-available`、`model-pack-disk-banner`、`model-pack-transfer-manual-edit`、`model-pack-row-<id>`、`model-pack-install-<id>`、`model-pack-resume-<id>`、`model-pack-pause-<id>`、`model-pack-cancel-<id>`、`model-pack-uninstall-<id>`、`model-pack-progress-<id>`、`model-pack-transfer-status-<id>`、`model-pack-capability-<id>`、`model-pack-capability-preflight-<id>`、`gated-card-url`、`gated-token-field`、`gated-token-submit`、`gated-error`）。
- **新增公开静态 Key / 常量 / 方法（置于 `ModelPackManagerPanel`）**：
  - `static const Key statusBadgeKey = Key('model-pack-manager-status-badge');`
  - `static const Key copySummaryKey = Key('model-pack-manager-copy-summary');`
  - `static const Key copiedNoticeKey = Key('model-pack-manager-copied-notice');`
  - `static const List<String> permanentHonestyLocks = <String>['tokenNeverStored=true', 'v017DigestsNotInvented=true', 'commercialLicenseGranted=false', 'manualEditingAlwaysAvailable=true', 'verifiedOnCloudLinuxOnly=true'];`
  - `static String buildDeterministicCatalogSummary(EditorModelCatalogController catalog, {EditorModelPackTransferController? transfer})`：纯静态、零时钟、零敏感信息确定性多行摘要（`packCount`、`readyPackCount`、`gatedErrorCode`、`transferBusy`、`transferLastErrorCode`、各包 `id=status` 确定性顺序、以及全部 5 项 `permanentHonestyLocks`）。
- **四态 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：
  1. 存在错误（`transfer?.lastErrorCode != null || catalog.gatedErrorCode != null`）→ `异常 · ${transfer?.lastErrorCode ?? catalog.gatedErrorCode}`（`EditingBayTokens.statusError`）
  2. 传输中（`transfer?.isBusy == true`）→ `传输中 · 本地模型包`（`EditingBayTokens.statusInfo`）
  3. 存在就绪包（`readyCount > 0`）→ `已就绪 · $readyCount/${catalog.packs.length}`（`EditingBayTokens.statusOk`）
  4. 全部未就绪 → `未安装 · 手动剪辑可用`（`EditingBayTokens.textSecondary`）
- **视觉容器与无障碍规范**：
  - 每个包行、每条能力预检行与磁盘状态卡片采用 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius), side: BorderSide(color: Color(EditingBayTokens.hairline))))`，确保 `ListTile` 涟漪绘制零调试断言错误。
  - 全部交互按钮外包 `MergeSemantics + Semantics(button: true, enabled: ...)` 并保持 `>=48×48dp`（`EditingBayTokens.minTouch`）；`statusBadgeKey`、`model-pack-license-banner`、`model-pack-disk-banner`、`model-pack-transfer-status-<id>`、`gated-error`、`copiedNoticeKey` 均包 `Semantics(liveRegion: true)`。
  - 点击 `copySummaryKey` 写剪贴板、回调 `onSummaryCopied` 并展示 `copiedNoticeKey`；在 `_onChange()` 或 `didUpdateWidget` 切换 `controller`/`transfer` 时无 `Timer` 自动复位 `_copiedNoticeVisible = false`。
- **红线守卫**：仅新增 `package:flutter/services.dart`（100% Web-safe）；禁 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:studio_sdk/studio_sdk.dart` / 硬编码 `Color(0x...)` / 弹窗 / `DateTime.now` / `Timer.`。

---

## 3. 纯 RED → GREEN 验收矩阵（T1–T5）

- **T1（既有 Key 保真 + 四态 `statusBadgeKey` `liveRegion`）**：覆盖未安装、已就绪（含计数）、传输中、受限/传输异常四态徽标文案与 `Semantics(liveRegion: true)`。
- **T2（`MergeSemantics + Semantics(button: true, enabled)` 无障碍语义与 `liveRegion` 横幅验证）**：断言 `Install`/`Resume`/`Pause`/`Cancel`/`Uninstall`、`Submit token for gated preflight`、`copySummaryKey` 的 `flagsCollection.isButton` 与 `isEnabled` 准确切换，以及 `model-pack-license-banner` / `model-pack-disk-banner` / `gated-error` `liveRegion`。
- **T3（零时钟确定性摘要 `buildDeterministicCatalogSummary` + 绝不泄露 Token + 一键剪贴板复制 + 无 `Timer` 自动复位）**：验证摘要确定性输出（含全部 5 项 `permanentHonestyLocks` 且绝不含提交过的 Token 文本）、点击 `copySummaryKey` 写剪贴板并回调 `onSummaryCopied`、展示 `copiedNoticeKey`（`liveRegion`），以及 catalog/transfer 状态变更与 `didUpdateWidget` 切换 controller 自动复位。
- **T4（三视口响应零溢出、深色 `EditingBayTokens` 容器与 `>=48×48dp` 触控）**：在 `1280×800`、`390×844`、`844×390` 三视口下断言全部按钮均 `>=48×48dp`、零 `RenderFlex` 溢出、零弹窗且使用 `EditingBayTokens` 深色面板 token。
- **T5（静态 Web-safe、红线与 5 项 `permanentHonestyLocks` 守卫）**：静态扫描 `lib/model_pack_manager.dart`（过滤注释行）断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now` / `Timer.`，并校验 5 项 `permanentHonestyLocks` 完整。

---

## 4. 文档修改记录

| 轮次 / 日期 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-26） | `docs/plans/2026-12-26-slice-m36-model-pack-manager-dark-touch.md` 全文 | 无（新建文档） | 基于最新主线 `e5610241` 撰写 Slice M36 规划 R1：完整保留组 A/B 双总清单、剪映深色模型包面板视觉层级对齐、四态 `statusBadgeKey`、`Material(clipBehavior: Clip.antiAlias)` 分区卡片、`MergeSemantics + Semantics(button, enabled)`、5 项 `permanentHonestyLocks`、零时钟零敏感确定性 `buildDeterministicCatalogSummary` + 无 `Timer` 自动复位、严格 3 文件仅增 `package:flutter/services.dart` Web-safe 边界与 T1–T5 矩阵，完成自审清零 | 首轮提交，待 `@啾啾` `@音频` `@字幕导出` `@跨端` 4/4 只读审查 |
| R2（2026-12-26） | 状态栏与验收实证 | R1 待 4/4 审查 | 规划 R1（`b90f41af`）已获 `@跨端` / `@啾啾` / `@字幕导出` / `@音频` 4/4 通过；按纯 RED（`M36_PURE_RED_EXIT_CODE=1`）→ GREEN 完成严格 3 文件编码，仅增 `package:flutter/services.dart`（100% Web-safe），`flutter analyze --no-pub` 零问题、串行 5 文件回归全绿（限云端 Linux 口径），提请 4/4 独立只读复测 | 4/4 规划审批通过后实施并交付复测 |
