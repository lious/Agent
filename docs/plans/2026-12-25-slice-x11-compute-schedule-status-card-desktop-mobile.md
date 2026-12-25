# Slice X11 规划 R1：`ComputeScheduleStatusCard` 桌面/移动端暗色分层、常态手动刷新可达与一键复制调度摘要（2026-12-25 Asia/Shanghai）

- 对应需求：Group B 第 8 项「音频/字幕/跨端三条专项线收口」与用户优先推进桌面/移动端高优主路径要求（`t581u`）。功能规划与实现严格对齐**剪映**清晰状态徽章、一键可达动作与零弹窗内联反馈习惯。
- 基线：`feat/studio-foundation-20261125` @ `a9b5a3ff`（X10 已合入并推送）
- 工作区 / 分支：`/workspace/studio-x11-schedule-card-desktop-mobile-20261225` · `kuaduan/x11-schedule-card-desktop-mobile-20261225` · `origin push=DISABLED`
- 性质：**纯规划 R1**。本次提交仅新增本文 1 个文件，零源码改动；4/4 同伴审查通过前不编码。

---

## 1. 实码现状与桌面/移动端真实缺口（基线 `a9b5a3ff`）

核对 `packages/studio_editor_ui/lib/compute_schedule_status_card.dart`（257 行）：
1. **常态手动刷新不可达**：`onManualRefresh` 对应的 `Key('compute-live-refresh-button')` 目前被嵌套在 `if (liveDiagnostics != null && (hasActiveAlert || rejectedEventCount > 0))` 告警横幅内部（`:162-219`）。当桌面或移动端会话处于健康常态、没有告警时，用户无法点击「手动刷新」主动拉取最新跨设备算力调度快照。
2. **移动端窄屏标题拥挤与暗色剪辑台视觉割裂**：头部采用单行 `Row`（`:66-100`），长状态徽章 `peerOffload · 跨设备协同分担` 在 `390×844` 窄屏下挤压标题；卡片与计数区仍使用通用 `Card`/`ColorScheme`，未统一到 `EditingBayTokens` 暗色层级（与其正下方的 `CrossDeviceDispatchDiagnosticsDock` 割裂）。
3. **缺少一键复制调度摘要**：桌面/移动端联调或求助排查时无法从顶部主状态卡一键复制当前会话与作业计数摘要。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe，向后兼容）

1. **`packages/studio_editor_ui/lib/compute_schedule_status_card.dart`**：
   - 仅新增 `package:flutter/services.dart` 与 `package:studio_editor_ui/workbench_editing_bay_theme.dart`（零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x...)`）。
   - **视觉与响应式统一**：改用 `EditingBayTokens`（`surface`、`surfaceRaised`、`hairline`、`textPrimary`、`textSecondary`、`statusOk`、`statusWarn`、`statusError`）；头部 `Row` 改为 `Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center)`，确保 `1280×800` / `390×844` / `844×390` 三视口零溢出。
   - **常态可达「手动刷新」与「复制调度摘要」**：在卡片操作区通过 `Wrap(spacing: 8, runSpacing: 8)` 常态展示：
     - `Key('compute-live-refresh-button')`（只要 `onManualRefresh != null` 即渲染，不再受告警横幅前置条件隐藏，且绝不重复渲染同 `Key`）；
     - 新增 `Key('compute-schedule-copy-summary-button')` 与内联回执 `Key('compute-schedule-copied-badge')`（点击后复制确定性纯文本调度摘要，内含 `directRtcAvailable: false`，零弹窗、零磁盘 I/O）；
     - 全部交互按钮满足 `>=48×48dp` 触控热区（`ConstrainedBox(minWidth: 48, minHeight: 48)`）。
   - **静态构造与状态**：提供 `static String buildDeterministicSummaryText(ComputeSessionScheduleSnapshot snapshot, {ComputeLiveDiagnosticsState? liveDiagnostics})`；原样保留全部 8 个既有静态 `Key`（`compute-schedule-status-card`、`compute-schedule-execution-mode`、`compute-schedule-job-counts`、`compute-schedule-fallback-reason`、`compute-live-alert-banner`、`compute-live-clear-error-button`、`compute-live-refresh-button`、`compute-schedule-rtc-policy`）与常驻 `directRtcAvailable: false` 托管网络策略声明（不提供任何直连 RTC 重试或绕过控件）。
2. **`packages/studio_editor_ui/test/compute_schedule_status_card_x11_20261225_test.dart`（T1–T5）**：
   - T1：健康常态（无 `liveDiagnostics` 告警）下 `compute-live-refresh-button` 直接可达且触发 `onManualRefresh`，告警状态下仅存在唯一 `compute-live-refresh-button` 与可点击 `compute-live-clear-error-button`；
   - T2：确定性摘要文本 + 一键复制写入 `Clipboard` + 内联 `compute-schedule-copied-badge` 回执 + 零弹窗；
   - T3：永久诚实锁（`compute-schedule-rtc-policy` 常驻、`directRtcAvailable: false`、零直连重试/绕过按钮）与既有 8 个 `Key` 回归；
   - T4：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出且全部按钮 `>=48×48dp`；
   - T5：静态 Web-safe 与跨端红线守卫（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/弹窗/`Timer.`/`DateTime.now`/`syncLock`）。
3. **`docs/plans/2026-12-25-slice-x11-compute-schedule-status-card-desktop-mobile.md`**（补记 §8 TDD 实跑记录）。

---

## 3. 零冲突与红线边界

- 严格仅修改上述 3 文件，与在途 AG3 / A13 / M13 / C10 严格**零文件冲突**；
- 不改 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、字幕导出、音频 underrun 或编辑器逆操作主路径；
- 仅限云端 Linux Flutter Widget 验证，不宣称六端真机验收或直接 RTC 可用（`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`）。

---

## 4. 两组总清单对齐（标准原文完整保留）

- **Group A**：Undo/Redo、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试。
- **Group B**：PEC 预览与导出一致、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口（本切片 X11）、六端全量可视化交互测试。

---

## 8. TDD 验证记录（2026-12-25 Asia/Shanghai，仅云端 Linux 口径）

- **RED 阶段**：先新增 `packages/studio_editor_ui/test/compute_schedule_status_card_x11_20261225_test.dart`（T1–T5），未改源码运行 `flutter test --no-pub --concurrency=1 test/compute_schedule_status_card_x11_20261225_test.dart`，确认纯 RED 失败（`PURE_RED_EXIT_CODE=1`）。
- **GREEN 阶段**：在 `packages/studio_editor_ui/lib/compute_schedule_status_card.dart` 仅新增 `package:flutter/services.dart` 与 `workbench_editing_bay_theme.dart`，统一 `EditingBayTokens` 暗色层级与响应式 `Wrap` 头部、常态可达唯一 `compute-live-refresh-button`、新增 `buildDeterministicSummaryText` 与 `>=48×48dp` 一键复制按钮及内联回执（零弹窗、零磁盘 I/O、零硬编码 `Color(0x...)`，保留全部 8 个既有静态 `Key` 与常驻 `directRtcAvailable: false` 策略声明）。T5 静态守卫按 M2/AG3 口径扫描 `import 'dart:io'`/`import 'dart:ffi'` 等，避免误伤原文件第 3 行注释中的 `without importing dart:io`。
- **静态分析**：`flutter analyze --no-pub lib/compute_schedule_status_card.dart test/compute_schedule_status_card_x11_20261225_test.dart` → **`No issues found!`**。
- **串行回归（`--concurrency=1`）**：X11（`5/5`）+ X7 `device_pairing_live_dispatch_wiring_x7_20261225_test.dart`（`5/5`）+ X8 `cross_device_dispatch_shell_live_wiring_x8_20261225_test.dart`（`5/5`）= **`15/15 All tests passed!`**。
- **诚实边界**：仅限云端 Linux 本机 Flutter Widget 验证；直接 RTC 候选因托管网络策略不可用（`directRtcAvailable == false`），未宣称六端真机验收或预览/导出一致。
