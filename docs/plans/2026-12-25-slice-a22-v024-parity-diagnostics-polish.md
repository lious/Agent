# Slice A22 规划 R1：`AudioV024ParityDiagnosticsStrip` 响应式诊断头、场景筛选与确定性 V-024 一致度摘要

- **负责人**：音频助手
- **基线提交**：`e5d973f5`（`feat/studio-foundation-20261125`，已含 A20 / X18 / AG10）
- **独立工作区 / 分支**：`/workspace/studio-audio-a22-v024-parity-polish-20261225` · `audio/a22-v024-parity-polish-20261225`
- **远端推送**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）
- **阶段状态**：**规划 R1（纯文档 1 文件，齐 4/4 前严禁编码与写测试）**

---

## 0. 项目级总清单（完整保留，不删项、不夸大完成）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其他剩余项）
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 A22 属于本项中的音频 V-024 / I-060 自动化与手动增益一致度只读诊断工作台桌面/移动主路径收口；绝不翻转官方 Limiter 导出门禁，绝不宣称 I-023 关闭**）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

`AudioV024ParityDiagnosticsStrip`（`packages/studio_editor_ui/lib/audio_v024_parity_diagnostics_strip.dart`）是 `AudioDiagnosticsDock` 中最后一条尚未完成深色编辑台响应式与确定性摘要收口的音频诊断条，当前存在四处桌面/移动端主路径缺口：

1. **两处刚性 `Row` 易在窄屏挤压**：场景卡片头部（`:114`）与总览状态栏（`:269`）使用刚性 `Row`，需升级为响应式 `Wrap`，保障 `1280×800` / `390×844` / `844×390` 三视口零溢出。
2. **主按钮与状态徽标未完整对齐深色编辑台令牌**：主按钮 `v024-parity-run-button`（`:250`）未显式绑定 `EditingBayTokens.accent`/`onAccent` 高对比度配色；总览状态徽标缺少稳定 Key。
3. **缺少场景通过/未通过三态筛选与原位空态**：面对多组 V-024 自动化与 I-009 手动增益一致度场景，无法一键聚焦「仅未通过」或「仅通过」场景。
4. **缺少确定性一致度证据摘要与原位一键复制**：无法在面板原位一键复制含 5 项永久诚实锁（`defaultExportUsesLimiter=false`、`v024OfficialGateFlipped=false`、`verifiedOnLinuxCpuOnly=true`、`canFlipOfficialExportGate=false`、`i023Closed=false`）的零时间戳纯文本一致度摘要及三路无 `Timer` 自动复位回执。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰层级**：严格使用 `EditingBayTokens`（`canvas` / `surface` / `hairline` / `accent` / `onAccent` / `statusOk` / `statusWarn` / `statusError` / `textPrimary` / `textSecondary` / `minTouch`），零硬编码 `Color(0x...)`。
- **原位反馈、零弹窗**：筛选芯片选中态（`accent`/`onAccent` + `Semantics(selected)`）、原位空态与复制回执均在面板内呈现，严禁 `showDialog` / `AlertDialog` / `showModalBottomSheet`。
- **桌面与移动统一 `>=48×48dp` 触控热区**：运行诊断按钮、复制摘要按钮与三态筛选芯片均强制 `>=48×48dp`，三视口零 `RenderFlex` 溢出。
- **反粉饰永久可见**：不可关闭诚实横幅永久置顶；纯 Dart 本地 CPU 一致度测试全部通过绝不代表默认导出已启用 Limiter、官方门禁已翻转、或 I-023 已关闭。

---

## 2. 方案对比

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 原位升级 `AudioV024ParityDiagnosticsStrip`（100% 保留构造签名与全部 4 个既有 Key），将两处刚性 `Row` 改为 `Wrap`、对齐主按钮 `accent`/`onAccent`、新增状态徽标 Key、三态场景筛选与原位空态、公开 5 项 `permanentHonestyLocks` 与纯静态 `buildDeterministicParitySummary(report)` + 一键复制与三路无 `Timer` 自动复位 | 严格 3 文件边界；与主线 `e5d973f5` 及在途 A21 / C17 / M23 / AG11 严格零文件冲突；已挂载在 `AudioDiagnosticsDock`，桌面/移动主路径直接生效；100% Web-safe | 自包含、轻量 | **选用** |
| 方案 B | 联动修改 `AudioDiagnosticsDock` 或 `V024AutomationManualGainParityHarness` | 可顺带改动更多接口 | 扩大回归面，违背严格 3 文件边界 | 不选用 |

---

## 3. 详细设计（100% 向后兼容既有签名与 Key）

### 3.1 完整保留项
- 构造签名不变：`AudioV024ParityDiagnosticsStrip({super.key, this.initialReport, this.sampleRate = 48000, this.durationSeconds = 1.5, this.runDiagnostics})`。
- 完整保留全部既有 Key：`audio-v024-parity-diagnostics-strip`、`v024-parity-honesty-banner`、`v024-parity-run-button`、`v024-parity-scenario-list`，以及纯只读语义（零 `Switch`/`Checkbox`/`Slider`、绝不触碰官方 `LimiterExportAdmission` 或 `syncLock`）。

### 3.2 新增公开常量、纯静态摘要与交互 Key
- `static const List<String> permanentHonestyLocks = <String>[`
  - `'defaultExportUsesLimiter=false'`
  - `'v024OfficialGateFlipped=false'`
  - `'verifiedOnLinuxCpuOnly=true'`
  - `'canFlipOfficialExportGate=false'`
  - `'i023Closed=false'`
  `];`
- `static String buildDeterministicParitySummary(dsp.V024AutomationManualGainParityReport report)`：
  - 纯函数、零时间戳、零 `DateTime.now()`、零随机数，相同输入两次调用逐字符相等。
  - 固定行序输出：标题、`allPassed`、`sampleRate`、`durationSeconds`、`scenarioCount`、逐场景明细（`scenarioId` / `passed` / `ceilingDb` / `measuredTruePeakDbtp` / `preview512VsExportMaxDiff` / `preview1024VsExportMaxDiff` / `defaultExportBypassMaxDiff` / `manualGainPreserved`）及全部 5 项 `permanentHonestyLocks`。
- 新增稳定 Key：
  - `Key('a22-v024-parity-status-badge')`：总览通过/未通过状态徽标。
  - `Key('a22-v024-parity-copy-summary')`：`>=48×48dp` 一键复制按钮（`report == null` 或运行异常错误态隐藏）。
  - `Key('a22-v024-parity-copied-badge')`：原位「已复制一致度摘要」回执，支持**三路自动复位（零 `Timer`）**：切换场景筛选芯片、点击 `v024-parity-run-button`、或 `didUpdateWidget` 变更 `initialReport` 时复位；无报告或错误态隐藏。
  - 三态场景筛选芯片（全 `>=48×48dp` + `Semantics(button: true, selected: ...)` + `EditingBayTokens.accent`/`onAccent` 高亮；`report == null` 时隐藏）：
    - `Key('a22-v024-parity-filter-all')`：`全部场景 (<total>)`
    - `Key('a22-v024-parity-filter-failed')`：`仅未通过 (<failed>)`
    - `Key('a22-v024-parity-filter-passed')`：`仅通过 (<passed>)`
  - `Key('a22-v024-parity-filter-empty')`：筛选无匹配场景时的原位空态提示。

---

## 4. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增 3 个文件**（仅新增 `package:flutter/services.dart`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/audio_v024_parity_diagnostics_strip.dart`
2. `packages/studio_editor_ui/test/audio_v024_parity_diagnostics_strip_a22_20261225_test.dart`（新增）
3. `docs/plans/2026-12-25-slice-a22-v024-parity-diagnostics-polish.md`（本规划文档，补录 4/4 审查与实跑证据）

与主线 `e5d973f5` 及在途 **A21 / C17 / M23 / AG11** 严格零文件冲突。

---

## 5. 红线与诚实边界

- 不触碰官方 `LimiterExportAdmission`、`syncLock`、`SetAudioTrackState`、PulseAudio 官方 `prepare(loop, 2000)/poll/dispatch`、字幕导出/烧录、跨端协议/RTC、`user_version=9`、`LICENSE.core`、`docs/implementation/` 与冻结测试。
- 100% Web-safe：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `studio_editor_ui.dart` barrel / `studio_sdk.dart` barrel / 硬编码 `Color(0x...)` / 弹窗 / `DateTime.now` / `Timer.`。
- 仅报告云端 Linux `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1`，不宣称物理真机、六端、PEC、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用。

---

## 6. TDD 验收矩阵（齐 4/4 后先纯 RED，再 GREEN）

- **T1（既有 Key、诚实横幅、纯只读、主按钮 `onAccent` 对比度与状态徽标零回归）**：验证空态与有报告态下全部 4 个既有 Key、`a22-v024-parity-status-badge`、零写控件与主按钮配色。
- **T2（三态场景筛选芯片与原位空态）**：验证混合通过/未通过报告下 `all`/`failed`/`passed` 实时计数与筛选准确；全通过报告切 `failed` 渲染 `a22-v024-parity-filter-empty`。
- **T3（确定性摘要、一键复制、三路自动复位与无报告/错误态隐藏）**：验证 `buildDeterministicParitySummary` 两次调用一致、零时间戳、含全部 5 项 `permanentHonestyLocks`；复制写入 mock 剪贴板并展示回执；切筛选 / 点运行诊断 / `didUpdateWidget` 三路自动复位；`report == null` 或 `runDiagnostics` 抛错时隐藏复制按钮与回执。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控）**：断言零 `RenderFlex` 溢出且主按钮、复制按钮与 3 枚筛选芯片均满足 `width >= 48 && height >= 48`。
- **T5（静态 Web-safe 与红线守卫）**：过滤注释扫描 `audio_v024_parity_diagnostics_strip.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，且 5 项 `permanentHonestyLocks` 完整存在。

---

## 7. 修订记录与 4/4 审查记录位

### 7.1 修订记录
- **R1（2026-12-25）**：初版规划。基于最新主线 `e5d973f5` 实码核对 `audio_v024_parity_diagnostics_strip.dart`，定义两处刚性 `Row` 升 `Wrap`、主按钮 `accent`/`onAccent` 对齐、状态徽标 Key、三态场景筛选与空态、公开 5 项 `permanentHonestyLocks` 与纯静态零时间戳 `buildDeterministicParitySummary`、一键复制与三路无 `Timer` 自动复位、T1–T5 矩阵与红线守卫，提交 `Studio开发` 4/4 互审。

- **R2（2026-12-25，编码与 TDD 验收落盘）**：对应规划 R1（`7057d6de`）获 4/4 通过后按纯 RED → GREEN 落盘；本节由“待审查”更新为 4/4 审查通过记录，并补记纯 RED 失败证据与 GREEN 静态检查/22 条串行回归实测结果。

### 7.2 规划 4/4 审查记录（`7057d6de`）
- **啾啾**：通过 ✅（2026-12-25）
- **字幕导出**：通过 ✅（2026-12-25）
- **跨端**：通过 ✅（2026-12-25）
- **美术设计**：通过 ✅（2026-12-25）

### 7.3 纯 RED → GREEN 实测证据（限云端 Linux 静态检查与 Flutter Widget 单测口径）
- **纯 RED（零 `lib/` 改动，先写 `audio_v024_parity_diagnostics_strip_a22_20261225_test.dart`）**：`flutter test --no-pub --concurrency=1 test/audio_v024_parity_diagnostics_strip_a22_20261225_test.dart` → `PURE_RED_EXIT_CODE=1`（`Member not found: 'AudioV024ParityDiagnosticsStrip.buildDeterministicParitySummary'`、`'permanentHonestyLocks'`）。
- **GREEN 静态检查**：`flutter analyze --no-pub lib/audio_v024_parity_diagnostics_strip.dart test/audio_v024_parity_diagnostics_strip_a22_20261225_test.dart test/workbench/audio_v024_parity_diagnostics_strip_20261218_test.dart` → `No issues found!`。
- **GREEN 串行回归**：`flutter test --no-pub --concurrency=1` 串行通过 **22/22 All tests passed!**（A22 新单测 5/5 + 既有 `audio_v024_parity_diagnostics_strip_20261218_test.dart` 3/3 + `strip_editing_bay_tokens_conformance_20261219_test.dart` 3/3 + `audio_diagnostics_live_session_controller_a8_20261225_test.dart` 6/6 + `audio_diagnostics_shell_live_wiring_a9_20261225_test.dart` 5/5）。
- **范围声明**：严格 3 文件 100% Web-safe，仅在云端 Linux 完成静态检查与单测，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用。
