# Slice X33 Plan R1: StreamingArchivePanel 剪映式深色流式归档面板与无障碍打磨

- **日期**：2026-12-27
- **负责助手**：`@跨端`
- **工作区 / 分支**：`/workspace/studio-x33-streaming-archive-panel-polish-20261227` · `kuaduan/x33-streaming-archive-panel-polish-20261227`
- **基线**：`origin/feat/studio-foundation-20261125`（本地共享基线 `f1390793`）
- **状态**：规划 R1（纯文档，零 `.dart` 改动；齐 4/4 审查通过前不编码）

## 一、双总清单定位（原样保留）
- **组 A（2026-12-18 五项）**：Undo/Redo、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试。
- **组 B（其余总清单）**：时间线预览与导出一致 PEC、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口、六端全量可视化交互测试。
- **本切片推进项**：直接推进 **组 A 第 3 项（跨端工程互通与归档）+ 组 B 第 2 项（美术设计与商业化 UI 工作台）+ 组 B 第 3 项（跨端专项线收口）**。

## 二、目标与剪映（CapCut / Jianying）交互对齐
- 对主壳双处挂载（`media_bin_panel.dart:390` 与 `cross_device_project_handoff_panel.dart:893`）的 `packages/studio_editor_ui/lib/streaming_archive_panel.dart` 进行原位剪映式深色工作台视觉、语义无障碍与诚实边界打磨。
- **零新增 import**（已含 `dart:async`、`package:flutter/services.dart`、`package:material_ui/material_ui.dart`、`workbench_editing_bay_theme.dart`、`workbench_session.dart`），100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`。
- **剪映深色内联交互对齐**：
  1. 100% 保留既有构造签名（仅追加可选 `VoidCallback? onSummaryCopied`）与全部 20 枚既有 `Key`（`streaming-archive-panel`、`streaming-archive-toggle`、`streaming-archive-status-badge`、`streaming-archive-unavailable`、`streaming-archive-mode-<name>`、`streaming-archive-mode-hint`、`streaming-archive-path-field`、`streaming-archive-unpack-dir-field`、`streaming-archive-offline-warning`、`streaming-archive-pack`、`streaming-archive-unpack`、`streaming-archive-copy-summary`、`streaming-archive-cancel`、`streaming-archive-copied-badge`、`streaming-archive-progress`、`streaming-archive-progress-text`、`streaming-archive-cancelled`、`streaming-archive-error`、`streaming-archive-result`、`streaming-archive-missing-list` 及 `streaming-archive-missing-<ref>`），全部通过静态公开 Key 常量暴露。
  2. 外层面板与交互表面统一升级为 `Material(clipBehavior: Clip.antiAlias)` 与 `EditingBayTokens` 深色配色 / `BorderRadius.circular(EditingBayTokens.cardRadius)`，零硬编码 `Color(0x...)`、零模态弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
  3. **无障碍 `Semantics(liveRegion: true)`**：为 `statusBadgeKey`（归档待命 / 运行中 / 已完成 / 已取消 / 错误 / 不可用多态状态）、`copiedBadgeKey`、`errorKey`、`resultKey`、`cancelledKey` 补齐 `Semantics(liveRegion: true)`。
  4. **统一按钮语义与热区**：展开/折叠切换头、全部归档模式切换芯片（`originals` / `proxies` 等）及 4 枚操作按钮（打包 / 解包 / 复制摘要 / 取消）统一 `MergeSemantics + Semantics(button: true, enabled: ..., selected: ...)` 与 `>=48×48dp`（`EditingBayTokens.minTouch`）触控热区。
  5. **6 项永久诚实锁与零时钟摘要**：公开 `static const List<String> permanentHonestyLocks`（`partialArchiveReportedComplete=false`、`cloudSyncClaimed=false`、`directRtcAvailable=false`、`verifiedOnCloudLinuxOnly=true`、`sixPlatformVerified=false`、`previewExportConsistent=false`），纳入零时钟 `buildDeterministicSummaryText(...)`（保留既有全部字段与顺序），零 `DateTime.now`/`Timer.`。
  6. **多路无 `Timer.` 自动复位 `_copied`**：在切换模式、触发打包/解包/取消、折叠/展开面板、或 `didUpdateWidget` 中 `port`/`session` 变更时自动复位 `_copied = false`。

## 三、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/streaming_archive_panel.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/streaming_archive_panel_x33_20261227_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-27-slice-x33-streaming-archive-panel-polish.md`（本规划文档）

与在途及已合入切片（X32 / C29 / M38 / U11 / B5 / A27）**零文件冲突**；不触碰字幕导出、音频 underrun、编辑器逆操作主路径、schema v9、`studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。

## 四、测试矩阵（纯 RED → GREEN）与既有串行回归
- **T1**：全部既有 20 枚 Key 兼容 + 静态公开 Key 存在 + `statusBadgeKey` 多态 `Semantics(liveRegion: true)`。
- **T2**：展开切换、模式芯片与 4 枚操作按钮（打包/解包/复制/取消）`MergeSemantics + Semantics(button, enabled, selected)` 与禁用态验证 + `errorKey`/`resultKey`/`cancelledKey`/`copiedBadgeKey` `liveRegion`。
- **T3**：零时钟 `buildDeterministicSummaryText` 幂等、6 项 `permanentHonestyLocks`、剪贴板复制 + `onSummaryCopied` + 多路无 `Timer.` 自动复位 `_copied`。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗、全部交互控件 `>=48×48dp`。
- **T5**：静态 Web-safe、红线（零 `dart:io`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗）与 6 项 `permanentHonestyLocks` 守卫。
- **既有串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/streaming_archive_panel_x33_20261227_test.dart`（新增）
  2. `test/streaming_archive_panel_x12_20261225_test.dart`
  3. `test/cross_device_project_handoff_panel_x17_20261225_test.dart`
  4. `test/cross_device_project_handoff_panel_x2_20261225_test.dart`
  5. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 五、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或云端同步完成。

## 六、变更与实证记录
- **R1（2026-12-27，初始规划）**：提交 `99faa1e0`，经 `@音频` `@美术设计` `@啾啾` `@字幕导出` 齐 4/4 只读审查通过。
- **R2（2026-12-27，纯 RED → GREEN 实现与云端 Linux 验证）**：
  - 纯 RED：`X33_PURE_RED_EXIT_CODE=1`（先增 `test/streaming_archive_panel_x33_20261227_test.dart`、零改 `lib/` 按预期因缺失 X33 公开 Key/诚实锁失败）。
  - 静态分析：`flutter analyze --no-pub lib/streaming_archive_panel.dart test/streaming_archive_panel_x33_20261227_test.dart` → `No issues found!`。
  - 串行 5 文件回归（`--concurrency=1`）：X33 `5` + X12 `5` + X17 `5` + X2 `6` + EditingBayTokens `3` → `24/24 All tests passed!`。
