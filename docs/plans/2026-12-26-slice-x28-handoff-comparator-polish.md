# Slice X28 规划 R1：`CrossDeviceAuditHandoffComparatorStrip` 剪映式审计交接对比状态徽标、无障碍筛选与零时钟确定性摘要打磨

> **负责人**：跨端助手  
> **独立工作区 / 分支**：`/workspace/studio-x28-handoff-comparator-polish-20261226` · `kuaduan/x28-handoff-comparator-polish-20261226`  
> **基线提交**：`f5bd075e`（`feat/studio-foundation-20261125`，已含 X26 / AG16 / M33 / M32 / C23）  
> **推送保护**：`origin push=DISABLED`（严守不自动推送、不合入 `main`、不 force-push）  
> **当前状态**：**代码已按纯 RED → GREEN 完成实现与云端 Linux 验证（R2，提请 4/4 独立只读复测）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用（`directRtcAvailable=false`）或任意 ASS 无损往返；零 MP4/预览烧录。

---

## 0. 项目级总清单（两组总清单完整并行保留，不删项、不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片为同会话审计交接对比只读视图与确定性摘要复制打磨，不修改编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：不修改 `agent_approval_diff_card.dart` 与 Agent 能力路由表）
3. **跨端工程互通与归档**（**本切片 X28 直接推进 XD10 同会话跨端计算审计交接对比条 `CrossDeviceAuditHandoffComparatorStrip` 在桌面/移动主壳的剪映式状态总览、无障碍筛选与零时钟确定性摘要复制闭环**；不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或 `studio_peer_ui` 协议层）
4. **后台任务中心**（保留：全部操作与错误提示均内联渲染，零阻塞弹窗）
5. **全量测试**（保留：本切片新增 X28 T1–T5 并串行回归 Batch 22 对比条单测 + XD10 遥测投影 + `EditingBayTokens` Conformance；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**（`previewExportConsistent=false`，保持敞口）
7. **美术设计与商业化 UI 工作台**（严格复用 `EditingBayTokens` 既有深色编辑台 token：`canvas`/`surface`/`surfaceRaised`/`hairline`/`accent`/`onAccent`/`statusOk`/`statusWarn`/`statusError`/`cardRadius`/`minTouch`，零硬编码 `Color(0x...)`，不修改 `workbench_editing_bay_theme.dart`）
8. **音频 / 字幕 / 跨端三条专项线收口**（**推进跨端 XD10 专项线主壳检查器体验闭环**；零触碰音频/I-023/V-024/`syncLock` 与字幕导出/`CaptionStore`/零烧录）
9. **六端全量可视化交互测试**（每端独立 ≥10,000 用例；按用户要求延后至功能与 UI 收口后执行，本切片仅覆盖云端 Linux 三视口 Widget 单测）

---

## 1. 现状核对与剪映（CapCut / Jianying）交互对齐

核对最新主线 `f5bd075e` 上 `packages/studio_editor_ui/lib/cross_device_audit_handoff_comparator_strip.dart`（659 行），已完整接入 `ComputeSessionAuditHandoffComparator` 并具备双包/双信封 Fail-Closed 校验、Δ KPI、SHA-256 摘要折叠与 5 分类筛选，但对照剪映深色专业检查器习惯与已落地的 X26 / X27 仍有四处可打磨缺口：
1. **缺少剪映式四态语义总览徽标 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：错误卡与正常对比卡顶部尚无统一的读屏自动播报总览徽标，无法一眼分辨「校验阻断 / 存在回退或漂移 / 完全一致 / 单调安全推进」。
2. **筛选芯片、哈希折叠头与变更行缺少 `MergeSemantics + Semantics(button: true, selected)` 及高对比深色层次**：5 枚筛选芯片（`全部变更`/`推进`/`回退`/`清单漂移`/`增删`）、`xd10_handoff_hash_toggle` 与变更行未暴露 `Semantics(button: true, selected)`，选中芯片使用淡蓝半透底+蓝字对比度偏弱，且筛选空态容器缺少稳定 `filterEmptyKey`，圆角混用 `12/8` 未统一收敛到 `EditingBayTokens.cardRadius`。
3. **缺少零时钟确定性对比摘要一键复制**：排查跨端交接差异时无法一键复制确定性文本摘要（含会话 ID、单调安全性、状态迁移、4 项 Δ KPI、变更计数、`comparisonSha256`/`baselineBundleSha256`/`candidateBundleSha256` 前缀与 5 项诚实锁），且错误卡须 Fail-Closed 隐藏复制按钮，复制反馈徽标须在切筛选/切摘要折叠/选负载行/`didUpdateWidget` 四路径无 `Timer` 自动复位。
4. **诚实锁未暴露静态可审计 `permanentHonestyLocks`**：底部 3 枚既有诚实锁徽标需 100% 保留，同时暴露 5 项 `permanentHonestyLocks` 常量用于静态红线守卫。

---

## 2. 变更边界与公开符号（编码阶段严格 3 文件，仅增 `package:flutter/services.dart`，100% Web-safe）

### 修改文件清单（严格 3 文件）
1. `packages/studio_editor_ui/lib/cross_device_audit_handoff_comparator_strip.dart`
2. `packages/studio_editor_ui/test/cross_device_audit_handoff_comparator_strip_x28_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-x28-handoff-comparator-polish.md`（R2 补录 4/4 审批与纯 RED → GREEN 实跑证据）

### 严格兼容与新增公开符号
- **100% 保留**：双构造签名 `CrossDeviceAuditHandoffComparatorStrip(...)` 与 `CrossDeviceAuditHandoffComparatorStrip.fromEnvelopeJsonPair(...)`、全部回调 `onComparisonReady` / `onSelectWorkload`、全部既有 Key（`xd10_handoff_comparator_strip`、`xd10_handoff_comparator_error_card`、`xd10_handoff_hash_toggle`、`xd10_handoff_filter_all`、`xd10_handoff_filter_progressed`、`xd10_handoff_filter_regressed`、`xd10_handoff_filter_drift`、`xd10_handoff_filter_added_removed`、`xd10_handoff_workload_<id>`）及底部 3 枚既有诚实锁文案。
- **新增公开静态符号（`CrossDeviceAuditHandoffComparatorStrip`）**：
  - `static const Key statusBadgeKey = Key('xd10_handoff_comparator_status_badge');`
  - `static const Key filterEmptyKey = Key('xd10_handoff_comparator_filter_empty');`
  - `static const Key copySummaryKey = Key('xd10_handoff_comparator_copy_summary');`
  - `static const Key copiedBadgeKey = Key('xd10_handoff_comparator_copied_badge');`
  - `static const List<String> permanentHonestyLocks = <String>['directRtcAvailable=false', 'verifiedOnCloudLinuxOnly=true', 'sixPlatformVerified=false', 'physicalDeviceVerified=false', 'previewExportConsistent=false'];`
  - `static String buildDeterministicComparisonSummary(ComputeSessionAuditHandoffComparison c)`：纯静态、零时钟确定性多行摘要（`sessionId`、`monotonicSafe`、`identical`、状态迁移、`deltaReady`/`deltaBlocked`/`deltaRemote`/`deltaLocalFallback`、5 类变更计数、`comparisonSha256`/`baselineBundleSha256`/`candidateBundleSha256`、`permanentHonestyLocks`）。
- **四态 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：
  - 错误卡 → `'状态：校验阻断'`（`EditingBayTokens.statusError`）
  - `!comparison.isMonotonicSafe` → `'状态：存在回退或漂移'`（`EditingBayTokens.statusError`）
  - `comparison.identical` → `'状态：完全一致'`（`EditingBayTokens.textSecondary`）
  - 其余（`comparison.isMonotonicSafe && !comparison.identical`）→ `'状态：单调安全推进'`（`EditingBayTokens.statusOk`）
- **视觉与无障碍对齐**：选中筛选芯片使用 `EditingBayTokens.accent` 背景 + `EditingBayTokens.onAccent` 文字，未选中与卡片采用 `EditingBayTokens.surfaceRaised` / `surface` 与统一 `EditingBayTokens.cardRadius`；5 枚筛选芯片、哈希折叠头、复制按钮与变更行全部包裹 `MergeSemantics + Semantics(button: true, selected: ...)` 并满足 `>=48×48dp` 触控。
- **Fail-Closed 与无 `Timer` 多路复位**：错误卡不渲染 `copySummaryKey`；点击复制写入 `Clipboard` 并展示 `copiedBadgeKey`（`Semantics(liveRegion: true)`）；在切换筛选、切换哈希折叠、点击变更行及 `didUpdateWidget` 输入变化时自动置 `_copiedSummary = false`。
- **零冲突与红线**：与最新主线 `f5bd075e` 及在途 **X27 / A23 / C24 / C25 / AG17 / M34** 严格零文件冲突；仅新增 `package:flutter/services.dart`，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`studio_sdk`/硬编码 `Color(0x...)`/弹窗/`DateTime.now`/`Timer.`。

---

## 3. 纯 RED → GREEN 验收矩阵（T1–T5）

- **T1（既有 Key 保真 + 四态 `statusBadgeKey` `liveRegion` + 错误卡 Fail-Closed 隐藏复制）**：覆盖错误卡（篡改信封/跨会话）、存在回退或漂移、完全一致、单调安全推进四态徽标文案与 `Semantics(liveRegion: true)`，并校验错误卡隐藏 `copySummaryKey`。
- **T2（`MergeSemantics + Semantics(button, selected)` 与 `filterEmptyKey` 诚实空态）**：校验 5 枚筛选芯片、哈希折叠头与变更行的 `flagsCollection` 语义，并验证切换到空分类时渲染 `filterEmptyKey`。
- **T3（零时钟确定性摘要 + 一键复制 + 四路径无 `Timer` 自动复位）**：验证 `buildDeterministicComparisonSummary` 确定性输出、点击 `copySummaryKey` 写入剪贴板并呈现 `copiedBadgeKey`（`liveRegion`），以及切筛选 / 切摘要折叠 / 选变更行 / `didUpdateWidget` 四路径自动复位。
- **T4（三视口零溢出与 `>=48×48dp` 触控）**：在 `1280×800`、`390×844`、`844×390` 三视口断言零 `RenderFlex overflow` 且全部交互控件 `>=48×48dp`。
- **T5（静态 Web-safe、红线与 5 项 `permanentHonestyLocks` 守卫）**：静态扫描源文件断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零时钟，并校验 5 项 `permanentHonestyLocks`。

串行回归命令（GREEN 后执行）：
- `flutter analyze --no-pub lib/cross_device_audit_handoff_comparator_strip.dart test/cross_device_audit_handoff_comparator_strip_x28_20261226_test.dart`
- `flutter test --no-pub --concurrency=1 test/cross_device_audit_handoff_comparator_strip_x28_20261226_test.dart test/cross_device_audit_handoff_comparator_strip_20261219_test.dart test/xd10_shell_strip_telemetry_projection_20261219_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart`

---

## 4. 文档修改记录

| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2026-12-26 | 基于最新主线 `f5bd075e` 撰写 Slice X28 规划初稿：完整保留组 A/B 双总清单、剪映深色编辑台交互对齐、四态 `statusBadgeKey`、`filterEmptyKey`、`MergeSemantics + Semantics(button, selected)`、5 项 `permanentHonestyLocks`、零时钟确定性摘要与 4 路径无 `Timer` 复位、严格 3 文件 Web-safe 边界与 T1–T5 矩阵，完成自审清零，提请 4/4 只读审查 |
| R2 | 2026-12-26 | 齐 4/4 规划审查（`@美术设计` `@啾啾` `@音频` `@字幕导出`）后严格执行纯 RED（`X28_PURE_RED_EXIT_CODE=1`）→ GREEN 实现：仅增 `package:flutter/services.dart`，`X28_REDLINE: CLEAN`，`flutter analyze --no-pub` `No issues found!`，串行 4 文件回归（X28 `5` + Batch 22 `3` + 遥测投影 `4` + EditingBayTokens `3`）`15/15 All tests passed!` |
