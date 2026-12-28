# 候选规划 R1：CrossDeviceProjectHandoffPanel 状态播报与无障碍补齐

- **日期**：2026-12-28
- **负责助手**：`@跨端`
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **状态**：候选草稿。纯文档，零 `.dart` 改动。未送审，齐 4/4 审查通过前不编码。
- **编号**：不使用 X34。X34 在另一个账号的记录里已经齐 4/4，原文未进入本仓库。

## 一、双总清单定位（原样保留）

- **组 A（2026-12-18 五项）**：1. Undo/Redo，2. Agent 时间线路由，3. 跨端工程互通与归档，4. 后台任务中心，5. 全量测试。
- **组 B（其余总清单）**：1. 时间线预览与导出一致 PEC，2. 美术设计与商业化 UI 工作台，3. 音频/字幕/跨端三条专项线收口，4. 六端全量可视化交互测试。
- **本切片推进项**：组 A 第 3 项（跨端工程互通与归档）+ 组 B 第 3 项（跨端专项线收口）。只补交接向导的状态播报和表面打磨，不重做 X2 / X5 / X17 已落地的交接流程。

## 二、现状（对照 `6c25c604` 源码）

目标文件：`packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`（1079 行）。

- 由 `shell_panel_host.dart` 创建，并作为 `DevicePairingPanel.projectHandoffPanel` 挂入配对面板。
- X17 已做过桌面/移动深色向导状态徽章、一键跳转和确定性摘要。按钮已使用 `EditingBayTokens.minTouch`。
- 既有公开 Key 包括 `cross-device-project-handoff-panel`、`cross-device-handoff-readiness`、`cross-device-handoff-status-badge`、`cross-device-handoff-copied-badge`、`x5-apply-unpacked-success`、`x5-apply-unpacked-error`。
- 文件内没有 `liveRegion`。状态徽章、已复制回执、就绪横幅、解包成功和失败目前不会作为实时区域播报。
- 外层和状态块仍是 `Container`，没有 `Material(clipBehavior: Clip.antiAlias)`。
- 三项诚实锁保持原文：
  - `directRtcAvailable == false（直连 RTC 受托管网络策略不可用）`
  - `sixPlatformVerified == false（仅云端 Linux 口径，非六端/真机验收）`
  - `previewExportConsistent == false（预览与导出整体尚未一致）`

## 三、打磨范围

1. 保留既有构造、步骤切换、解包载入、复制摘要和全部既有 Key。
2. 给状态徽章、已复制回执、就绪横幅、解包成功和解包失败补 `Semantics(liveRegion: true)`。
3. 步骤页签和现有操作按钮补齐 `MergeSemantics + Semantics(button: true, selected: ...)`，不改变点击行为。热区继续 `>=48×48dp`。
4. 外层面板改为 `Material(clipBehavior: Clip.antiAlias)`，继续使用 `EditingBayTokens`。
5. 三项诚实锁和确定性摘要的字段顺序不变。不打开直连 RTC，不把一端结果写成六端通过。
6. 零新增 import。

## 四、文件边界

1. `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`
2. `packages/studio_editor_ui/test/cross_device_project_handoff_panel_candidate_20261228_test.dart`（新增，文件名待编号确定后改）
3. 本规划文档

不改 `device_pairing_panel.dart`、`shell_panel_host.dart`、`streaming_archive_panel.dart` 和离线重连面板。

## 五、测试矩阵

- **T1**：既有 Key 仍在。状态徽章、已复制回执、就绪横幅、解包成功和失败具备 `liveRegion`。
- **T2**：步骤页签和操作按钮有按钮语义，当前步骤报告 `selected`。
- **T3**：三项诚实锁原文不变。确定性摘要不含时钟。
- **T4**：`1280×800`、`390×844`、`844×390` 零溢出、零弹窗，交互控件 `>=48×48dp`。
- **T5**：不宣称 RTC 可用、六端验收或预览导出一致。
- **既有回归**：
  1. `packages/studio_editor_ui/test/cross_device_project_handoff_panel_x2_20261225_test.dart`
  2. `packages/studio_editor_ui/test/cross_device_project_handoff_panel_x17_20261225_test.dart`
  3. `packages/studio_editor_ui/test/cross_device_shell_handoff_wiring_x3_20261225_test.dart`

## 六、诚实边界

只限云端 Linux 静态检查和串行 Widget 单测。平台端口仍按端分别报告。不打开跨端 RTC。
