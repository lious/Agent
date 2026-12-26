# Slice X27 规划 R1：`CrossDeviceSessionAuditBundleStrip` 剪映式审计证据包状态徽标、无障碍筛选与零时钟确定性摘要打磨

> **负责人**：跨端助手（Studio 跨端与多设备专项线 / XD10）  
> **独立工作区 / 分支**：`/workspace/studio-x27-audit-bundle-polish-20261226` · `kuaduan/x27-audit-bundle-polish-20261226`  
> **基线提交**：`d8f0c485`（`feat/studio-foundation-20261125`，已含 M32 / C23 / M31 / X25 / C22 / AG15）  
> **推送保护**：`origin push=DISABLED`（严守不自动推送、不变基、不合入 `main`、不 force-push）  
> **当前状态**：**代码已按纯 RED → GREEN 完成实现与云端 Linux 验证（R2，提请 4/4 独立只读复测）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用（`directRtcAvailable=false` 托管网络策略永久生效）或任意 ASS 无损往返。

---

## 0. 项目级总清单（两组总清单完整并行保留，不删项、不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片为只读 XD10 审计证据包展示与验签 UI，不改编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：AG1–AG15 已合入，AG16 在途；本切片不触碰 Agent 路由文件）
3. **跨端工程互通与归档**（**本切片 X27 直接推进桌面/移动主壳 `CrossDeviceDispatchDiagnosticsDock` 中已挂载的同会话跨端计算审计证据包 `CrossDeviceSessionAuditBundleStrip` 剪映式交互、无障碍语义与零时钟确定性摘要闭环**；不修改 `schemas/project.schema.json` 或 SQLite `user_version=9`）
4. **后台任务中心**（保留：审计证据包验签、哈希链展开、负载筛选与确定性摘要复制均在工作台内联完成，零阻塞弹窗）
5. **全量测试**（保留：本切片新增 X27 T1–T5 并串行回归 Batch 21 + 遥测投影 + EditingBayTokens Conformance；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**（`previewExportConsistent=false`，保持敞口）
7. **美术设计与商业化 UI 工作台**（本切片对齐 `EditingBayTokens.surfaceRaised` / `accent` / `onAccent` / `cardRadius` 深色剪映编辑台层级与 `>=48×48dp` 触控，不改主题文件）
8. **音频 / 字幕 / 跨端三条专项线收口**（**本切片直接推进跨端 XD10 专项线**；零触碰音频/I-023/`syncLock`、字幕导出/`CaptionStore`/零烧录）
9. **六端全量可视化交互测试**（每端独立 ≥10,000 用例；在云端 Linux 下先覆盖 `1280×800` / `390×844` / `844×390` 三视口零溢出与 `>=48×48dp` 触控，不宣称六端真机完成）

---

## 1. 现状核对与剪映（CapCut / Jianying）交互对齐

`CrossDeviceSessionAuditBundleStrip`（`packages/studio_editor_ui/lib/cross_device_session_audit_bundle_strip.dart`，723 行，UI Batch 21）已真实挂载在 `CrossDeviceDispatchDiagnosticsDock`（L1197）中，负责同会话跨端计算审计证据包的组装、防篡改验签（`bundleSha256`）、跨批次哈希证据链展开与工作负载状态筛选。对照最新主线 `d8f0c485` 实码，存在四项明确缺口：

1. **缺少剪映式四态语义状态徽标 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：标题区与错误卡缺少统一的可播报主状态徽标，读屏用户无法第一时间获知审计证据包当前处于「校验阻断 / 已阻断需介入 / 进行中/可重试 / 全部可提交」。
2. **筛选芯片、哈希链折叠头与工作负载行缺少显式读屏语义与高对比深色层级**：`xd10_audit_filter_*` 芯片选中态仅使用淡透明底且缺少 `MergeSemantics + Semantics(button: true, selected)`；`xd10_audit_hash_chain_toggle` 与 `xd10_audit_workload_*` 缺少 `MergeSemantics + Semantics(button: true, ...)`；空筛选容器无稳定 Key 且未统一使用 `EditingBayTokens.surfaceRaised` / `cardRadius`。
3. **缺少一键复制零时钟确定性审计摘要（`copySummaryKey` / `copiedBadgeKey`）**：开发者和排障者在移动端或桌面检查器需要直接复制一份与 `bundleSha256`、负载统计及 5 项永久诚实锁一致的纯文本确定性摘要，用于跨端排障留档；同时在验签阻断错误卡下必须 **Fail-Closed 隐藏** 复制入口，并在筛选/展开哈希链/选择负载/`didUpdateWidget` 变更时 **无 `Timer` 自动复位** 已复制状态。
4. **缺少公开 `permanentHonestyLocks` 静态列表**：底部 3 枚不可关闭诚实锁徽标未同步暴露为可静态审计的公开常量，且部分容器仍散落硬编码圆角 `12`/`8`/`6`（应统一为 `EditingBayTokens.cardRadius`）。

---

## 2. 变更边界与公开符号（编码阶段严格 3 文件，仅新增 `package:flutter/services.dart`）

1. **`packages/studio_editor_ui/lib/cross_device_session_audit_bundle_strip.dart`**（100% Web-safe，仅新增 `package:flutter/services.dart`）：
   - **100% 保留**：
     - 默认构造 `CrossDeviceSessionAuditBundleStrip({super.key, required this.sessionId, required this.finalizationReceipts, this.multiWorkloadSchedule, this.drainPlans = const [], this.checkpoints = const [], this.resumePlans = const [], this.onAuditVerified, this.onSelectWorkload})` 与 `CrossDeviceSessionAuditBundleStrip.fromBundleJson({super.key, required String this.rawBundleJson, this.onAuditVerified, this.onSelectWorkload})` 全部签名与行为。
     - 全部既有 Key：`xd10_audit_bundle_strip`、`xd10_audit_bundle_error_card`、`xd10_audit_hash_chain_toggle`、`xd10_audit_hash_chain_panel`、`xd10_audit_filter_all`、`xd10_audit_filter_ready`、`xd10_audit_filter_in_progress`、`xd10_audit_filter_blocked`、`xd10_audit_workload_${summary.workloadId}`，以及底部 3 枚既有诚实锁徽标文案。
   - **新增公开静态符号（挂在 `CrossDeviceSessionAuditBundleStrip`）**：
     - `static const Key statusBadgeKey = Key('xd10_audit_bundle_status_badge');`
     - `static const Key filterEmptyKey = Key('xd10_audit_bundle_filter_empty');`
     - `static const Key copySummaryKey = Key('xd10_audit_bundle_copy_summary');`
     - `static const Key copiedBadgeKey = Key('xd10_audit_bundle_copied_badge');`
     - `static const List<String> permanentHonestyLocks = <String>['directRtcAvailable=false', 'verifiedOnLinuxOnly=true', 'sixPlatformVerified=false', 'physicalDeviceVerified=false', 'previewExportConsistent=false'];`
     - `static String buildDeterministicAuditSummary({required ComputeSessionAuditBundle bundle, required ComputeSessionAuditVerificationResult verification})`（纯静态零时钟确定性摘要，包含会话 ID、审计状态、验签结果、`bundleSha256`、负载计数、远端/本地回退分片数、排空节点数、恢复分片数及全部 5 项 `permanentHonestyLocks`）。
   - **四态 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：
     - 错误卡（`_resolved.hasError`）：`状态：校验阻断`（`statusError`）
     - `ComputeSessionAuditStatus.blockedRequiresIntervention`：`状态：已阻断需介入`（`statusError`）
     - `ComputeSessionAuditStatus.inProgressOrRetryable`：`状态：进行中/可重试`（`statusWarn`）
     - `ComputeSessionAuditStatus.allReadyToCommit`：`状态：全部可提交`（`statusOk`）
   - **剪映深色高对比与无障碍语义**：
     - 4 枚筛选芯片改用 `EditingBayTokens.accent` / `onAccent` 高对比选中态与 `surfaceRaised` 未选中态，统一 `BorderRadius.circular(EditingBayTokens.cardRadius)`、`>=48×48dp`，并包裹 `MergeSemantics + Semantics(button: true, selected: selected)`。
     - 哈希证据链开关包裹 `MergeSemantics + Semantics(button: true, selected: _showHashChain)`；工作负载行包裹 `MergeSemantics + Semantics(button: true)`；空筛选引导卡挂 `filterEmptyKey`（`surfaceRaised` + `cardRadius`）。
     - 正常态标题 `Wrap` 增加 `copySummaryKey`（`>=48×48dp`、`MergeSemantics + Semantics(button: true)`）与 `copiedBadgeKey`（`Semantics(liveRegion: true)`）；错误卡 Fail-Closed 隐藏 `copySummaryKey`；切换筛选、展开/收起哈希链、点击工作负载行或 `didUpdateWidget` 输入变化时无 `Timer` 自动复位 `_copiedSummary = false`。
2. **`packages/studio_editor_ui/test/cross_device_session_audit_bundle_strip_x27_20261226_test.dart`**（新增 T1–T5）。
3. **`docs/plans/2026-12-26-slice-x27-audit-bundle-polish.md`**（本规划文档，R2 补录 4/4 审批与纯 RED → GREEN 验证证据）。

---

## 3. 零冲突与红线核对

- **零冲突**：与最新主线 `d8f0c485` 及在途 **X26 / C24 / M33 / A23 / AG16** 严格零文件重叠；不改动 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`studio_peer_ui`、`schemas/project.schema.json` 或 SQLite `user_version=9`。
- **红线**：100% Web-safe（禁 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:studio_sdk/studio_sdk.dart`）、零硬编码 `Color(0x...)`、零弹窗（`showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）、零 `DateTime.now`/`Timer.`、严守 `directRtcAvailable=false` 与全部 5 项永久诚实锁。

---

## 4. TDD 测试矩阵（齐 4/4 后严格纯 RED → GREEN）

- **T1（两套构造与全部既有 Key 保真 + 四态 `statusBadgeKey` + `Semantics(liveRegion: true)` + 错误卡 Fail-Closed 隐藏复制）**：覆盖 `allReadyToCommit`、`inProgressOrRetryable`、`blockedRequiresIntervention` 及篡改 JSON 错误卡四态徽标文案与 `liveRegion` 语义，确认错误卡不渲染 `copySummaryKey`。
- **T2（无障碍 `MergeSemantics + Semantics(button: true, selected)` 芯片/折叠头/负载行语义 + `filterEmptyKey` 诚实空态）**：校验 Flutter 3.32+ `flagsCollection` 选中态切换与空筛选时渲染 `filterEmptyKey`。
- **T3（零时钟确定性摘要 `buildDeterministicAuditSummary` + 一键剪贴板复制 + 多路径无 `Timer` 自动复位）**：验证点击 `copySummaryKey` 写入剪贴板并显示 `copiedBadgeKey`（`liveRegion`），随后切换筛选 / 展开哈希链 / 点击工作负载行 / `didUpdateWidget` 输入变更均自动复位 `_copiedSummary = false`。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零 `RenderFlex` 溢出与全量交互目标 `>=48×48dp`）**：覆盖正常态（含哈希链展开与已复制徽标）与错误卡三视口零溢出及 `>=48×48dp` 触控校验。
- **T5（静态 Web-safe、红线与 5 项 `permanentHonestyLocks` 守卫）**：静态扫描 `lib/cross_device_session_audit_bundle_strip.dart` 断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，并校验 5 项 `permanentHonestyLocks` 完整。

串行回归清单（GREEN）：`cross_device_session_audit_bundle_strip_x27_20261226_test.dart` + `cross_device_session_audit_bundle_strip_20261219_test.dart` + `xd10_shell_strip_telemetry_projection_20261219_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`。

---

## 5. 文档修改记录

| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2026-12-26 | 基于最新主线 `d8f0c485` 撰写 Slice X27 规划初稿：完整保留组 A/B 双总清单、剪映式四态语义徽标、高对比深色芯片无障碍语义、零时钟确定性摘要与 Fail-Closed 错误卡隐藏、严格 3 文件 Web-safe 边界与 T1–T5 矩阵，完成自审清零，提请 4/4 只读审查 |
| R2 | 2026-12-26 | 齐 4/4 规划审查（`@啾啾` `@美术设计` `@音频` `@字幕导出`）后严格执行纯 RED（`X27_PURE_RED_EXIT_CODE=1`）→ GREEN 实现：仅增 `package:flutter/services.dart`，`X27_REDLINE: CLEAN`，`flutter analyze --no-pub` `No issues found!`，串行 4 文件回归（X27 `5` + Batch 21 `3` + 遥测投影 `4` + EditingBayTokens `3`）`15/15 All tests passed!` |
