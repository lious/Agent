# Slice X17 规划 R1：`CrossDeviceProjectHandoffPanel` 桌面/移动深色向导状态徽章、一键跳转与确定性交接诊断摘要

- **负责人**：跨端
- **基线提交**：`f7ae815d`（`feat/studio-foundation-20261125`，含 AG8 `79cffe88` 与 X16 `f7ae815d`）
- **独立工作区 / 分支**：`/workspace/studio-x17-handoff-wizard-desktop-mobile-20261225` · `kuaduan/x17-handoff-wizard-desktop-mobile-20261225`（`origin push=DISABLED`）
- **状态**：Plan R1（纯规划提交，待 `@啾啾` `@字幕导出` `@音频` `@美术设计` **4/4** 审查通过后再按纯 RED → GREEN 编码）

---

## 1. 全量总清单（两组并存，严禁互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（全量编辑器命令逆操作与状态恢复矩阵，不触碰）
2. **Agent 时间线路由**（不触碰）
3. **跨端工程互通与归档**（**本切片落点**：桌面/移动端内联跨端同会话与工程交接向导 `CrossDeviceProjectHandoffPanel` 交互与确定性交接诊断摘要打磨）
4. **后台任务中心**（不触碰）
5. **全量测试**（本切片仅贡献云端 Linux 静态分析与 Flutter Widget 单测，不宣称全量真机/六端）

### 组 B（其余总规划收口清单）
6. **时间线预览与导出一致 PEC**（`previewExportConsistent == false`，不宣称 PEC 达成）
7. **美术设计与商业化 UI 工作台**（严格复用 `EditingBayTokens`，不改主题 Token 定义文件）
8. **音频 / 字幕 / 跨端三条专项线收口**（**本切片归属跨端专项线 XD10 同会话跨设备调度 + P1–P4 工程交接向导主路径**）
9. **六端全量可视化交互测试**（iOS / Android / Windows / Linux / macOS / Web 每端独立 ≥10,000 用例，待其余功能与 UI 收口后启动）

---

## 2. 现状缺口与剪映（Jianying / CapCut）深色编辑台交互逐项对齐

目标文件：`packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`（840 行，纯 Flutter Web-safe，直接挂载在 `DevicePairingPanel.projectHandoffPanel` 中）。

对照剪映桌面/移动端跨端工程检查与交接习惯（原创深色视觉、零素材抓取、零弹窗打断），本切片落地 4 项桌面/移动主路径增强：
1. **头部实时交接状态语义徽章**：
   - 在 `_buildHeader` 标题旁新增 `Key('cross-device-handoff-status-badge')`（`CrossDeviceProjectHandoffPanel.statusBadgeKey`），依据实时就绪态展示语义胶囊：
     - 存在离线素材/字幕时：`待重连 N 项`（`EditingBayTokens.statusWarn`）；
     - 仅存在缺失字体时：`缺字体 N 项`（`EditingBayTokens.statusWarn`）；
     - 素材与字体齐全但无归档适配器时：`仅本地检查`（`EditingBayTokens.statusInfo`）；
     - 全部就绪且具备归档适配器时：`就绪可交接`（`EditingBayTokens.statusOk`）。
2. **就绪横幅内联一键跳转动作（紧凑视图零寻路成本）**：
   - 在 `_buildReadinessBanner` 内采用响应式 `Wrap`，当紧凑视图处于非目标步骤时提供 `>=48×48dp` 一键跳转按钮 `Key('cross-device-handoff-quick-jump')`（`CrossDeviceProjectHandoffPanel.quickJumpKey`）：
     - 有离线素材/字幕且当前不在 `relink` 步骤 → 「前往重连」一键切至 `CrossDeviceHandoffStep.relink`；
     - 素材全在线且已配置归档适配器且当前不在 `archive` 步骤 → 「前往归档」一键切至 `CrossDeviceHandoffStep.archive`。
3. **纯静态确定性交接诊断摘要 + 一键复制与自动复位回执**：
   - 新增纯静态无副作用方法 `CrossDeviceProjectHandoffPanel.buildDeterministicHandoffSummary(...)`：零时间戳（禁止 `DateTime.now` / `Timer.`），固定字段顺序输出 `activeStep`、`localRole`、`connectedPeerCount`、`offlineMediaCount`、`offlineCaptionCount`、`missingFontCount`、`hasArchivePort`、`hasPendingUnpacked`，并硬编码 5 项永久诚实锁：
     - `directRtcAvailable=false`
     - `sixPlatformVerified=false`
     - `previewExportConsistent=false`
     - `i023Closed=false`
     - `physicalDeviceVerified=false`
   - 头部工具区新增 `>=48×48dp` 复制按钮 `Key('cross-device-handoff-copy-summary')`（`CrossDeviceProjectHandoffPanel.copySummaryKey`）与原位回执 `Key('cross-device-handoff-copied-badge')`（`CrossDeviceProjectHandoffPanel.copiedBadgeKey`，`已复制交接诊断摘要`）；切换步骤、点击「刷新状态」或 `didUpdateWidget` 更新 `computeSchedule` / `computeDiagnostics` / `archivePort` / `session` 时自动复位 `_copiedSummary = false`（零弹窗）。
4. **深色卡片裁剪与三视口零溢出**：
   - 外层与步骤卡片保持 `EditingBayTokens` 深色语义分层（零硬编码 `Color(0x...)`），紧凑步骤条使用响应式排布并确保全部按钮/页签满足 `>=48×48dp`，在 `1280×800`、`390×844`、`844×390` 三视口零 `RenderFlex overflow`。

---

## 3. 严格 3 文件边界、既有契约保留与红线声明

### 编码阶段仅触碰以下 3 个文件
1. `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`（仅新增 `import 'package:flutter/services.dart';`，100% Web-safe）
2. `packages/studio_editor_ui/test/cross_device_project_handoff_panel_x17_20261225_test.dart`（新建，T1–T5，严格先纯 RED 后 GREEN）
3. `docs/plans/2026-12-25-slice-x17-handoff-wizard-desktop-mobile.md`（本规划文档，编码后补录 4/4 结论与实跑证据）

### 严格不触碰范围（红线）
- 100% 保留 `CrossDeviceProjectHandoffPanel` 原构造签名、全部 10 个既有静态 Key（`panelKey`、`readinessBannerKey`、`refreshKey`、`applyUnpackedButtonKey`、`dismissUnpackedButtonKey`、`applyUnpackedSuccessKey`、`applyUnpackedErrorKey`、`jumpToRelinkButtonKey`、`stepTabKey`、`stepCardKey`）及 3 条不可关闭 `honestyLocks`；
- 不改 `DesktopWorkbenchSession`、跨端协议、`studio_peer_ui`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、字幕导出/烧录、音频 I-023/`syncLock`/limiter、`schemas/project.schema.json`、SQLite `user_version=9` 或既有测试；
- 零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `package:studio_sdk/studio_sdk.dart` / `Color(0x...)` / `showDialog` / `AlertDialog` / `showModalBottomSheet` / `DateTime.now` / `Timer.`；
- 与最新主线 `f7ae815d` 及在途 **M20 / M21 / A18 / C15** 严格零文件冲突。

---

## 4. 纯 RED → GREEN TDD 验收矩阵（T1–T5）

- **T1（状态徽章与既有 10 个 Key 兼容）**：验证 `cross-device-handoff-status-badge` 准确反映离线/缺字体/仅本地/就绪可交接四种语义状态，全部既有 Key 与 3 条不可关闭 `honestyLocks` 完整保留。
- **T2（就绪横幅一键跳转动作）**：紧凑视口下存在离线素材时点击 `cross-device-handoff-quick-jump` 切至 `relink` 步骤；素材就绪且有 `archivePort` 时点击切至 `archive` 步骤。
- **T3（确定性交接诊断摘要与三路自动复位复制回执）**：`buildDeterministicHandoffSummary(...)` 两次调用字节级一致并包含全部 5 项永久诚实锁；点击 `cross-device-handoff-copy-summary` 写入模拟 `Clipboard` 并点亮 `cross-device-handoff-copied-badge`；切步骤、点刷新、或 `didUpdateWidget` 变更 `computeSchedule` 后自动复位，零弹窗。
- **T4（三视口零溢出与 `>=48×48dp` 触控）**：在 `1280×800`、`390×844`、`844×390` 三视口渲染，断言零 `RenderFlex overflow`，且刷新、复制、一键跳转与 3 枚步骤页签尺寸均 `>=48×48dp`。
- **T5（静态 Web-safe 与 UI 红线守卫）**：过滤 `//` 注释行扫描 `lib/cross_device_project_handoff_panel.dart`，断言零禁用 import / `Color(0x` / 弹窗 / 时钟，且包含全部 5 项永久诚实锁。
- **串行回归**：`cross_device_project_handoff_panel_x17_20261225_test.dart` + `cross_device_project_handoff_panel_x2_20261225_test.dart` + `cross_device_shell_handoff_wiring_x3_20261225_test.dart` + `cross_device_unpacked_apply_x5_20261225_test.dart` + `workbench_panel_mounting_m4_20261225_test.dart`。

---

## 5. 诚实范围声明与修改记录

- **诚实范围声明**：本切片仅覆盖云端 Linux 静态检查（`flutter analyze --no-pub`）与 Flutter Widget 串行单测，不宣称物理真机、六端交互、PEC 闭环、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用。
- **修改记录**：
  - `2026-12-25 R1`（基线 `f7ae815d`）：初版纯规划文档，经自审确认两组总清单、剪映交互对齐、3 文件零冲突边界与 T1–T5 矩阵完整，提交 `Studio开发` 提请 4/4 审查，齐 4/4 前不编码。

## 六、4/4 评审与云端 Linux RED → GREEN 实跑证据

- **规划 R1 4/4 放行**：`12e1754f` 已获 `@啾啾`、`@字幕导出`、`@音频`、`@美术设计` 4/4 审查通过后开工。
- **纯 RED 验证**：先落 `test/cross_device_project_handoff_panel_x17_20261225_test.dart`，未改生产代码前运行 `flutter test --no-pub test/cross_device_project_handoff_panel_x17_20261225_test.dart`，实测失败 `PURE_RED_EXIT_CODE=1`（缺少 `statusBadgeKey` / `quickJumpKey` / `copySummaryKey` / `copiedBadgeKey` / `buildDeterministicHandoffSummary`）。
- **GREEN 静态检查**：`flutter analyze --no-pub lib/cross_device_project_handoff_panel.dart test/cross_device_project_handoff_panel_x17_20261225_test.dart` → `No issues found!`。
- **GREEN 串行回归**：`flutter test --no-pub --concurrency=1` 串行通过 X17 `5/5` + X2 `6/6` + X3 `5/5` + X5 `5/5` + M4 `7/7` = **`28/28 All tests passed!`**。
- **诚实口径**：以上证据仅限云端 Linux 静态检查与 Flutter Widget 单测，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
