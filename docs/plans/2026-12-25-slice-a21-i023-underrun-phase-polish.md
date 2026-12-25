# Slice A21 规划 R1：`AudioI023UnderrunPhaseStrip` 响应式诊断头、五阶段告警筛选与确定性阶段摘要

- **负责人**：音频助手
- **基线提交**：`c11a250b`（`feat/studio-foundation-20261125`，已含 M22 + C16）
- **独立工作区 / 分支**：`/workspace/studio-audio-a21-i023-underrun-phase-polish-20261225` · `audio/a21-i023-underrun-phase-polish-20261225`
- **远端推送**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）
- **阶段状态**：**编码与云端 Linux 实跑完成（规划 R1 `c3732db3` 已齐 4/4，待代码 4/4 独立只读复测）**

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
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 A21 属于本项中的音频 I-023 分阶段 Underrun 诊断工作台桌面/移动主路径收口，不宣称 I-023 关闭**）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

`AudioI023UnderrunPhaseStrip`（`packages/studio_editor_ui/lib/audio_i023_underrun_phase_strip.dart`）已挂载在产品壳层 `AudioDiagnosticsDock` 中，用于只读分阶段评估 `I023PulsePhaseSample`（`startup` / `resume` / `seek` / `deviceRebind` / `steadyState`）。当前存在三处桌面/移动端主路径缺口：

1. **主操作按钮前景色对比度与诊断头状态徽标**：主按钮 `i023_phase_reevaluate_button` 当前使用 `EditingBayTokens.accent` 底色搭配 `textPrimary` 前景，需对齐 `EditingBayTokens.onAccent` 保障深色编辑台高对比度；状态徽标缺少稳定 Key，不利于排障定位。
2. **缺少五阶段告警筛选**：当仅某一生命周期阶段出现未恢复卡顿或 underrun 告警时，无法一键聚焦「仅告警阶段」或「仅洁净阶段」。
3. **缺少确定性阶段证据摘要与原位一键复制**：无法在面板原位一键复制含 `pumpPolicy=pulse-event-poll-max2000us` 与 5 项永久诚实锁的零时间戳纯文本阶段诊断摘要（且复制回执应在切换筛选、点击重新评估或 `didUpdateWidget` 样本刷新时三路自动复位，零弹窗、零 `Timer`）。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰层级**：严格使用 `EditingBayTokens`（`canvas` / `surface` / `hairline` / `accent` / `onAccent` / `statusOk` / `statusWarn` / `statusError` / `textPrimary` / `textSecondary` / `minTouch`），零硬编码 `Color(0x...)`。
- **原位反馈、零弹窗**：筛选芯片选中态（`accent`/`onAccent` + `Semantics(selected)`）、原位空态与复制回执均在面板内呈现，严禁 `showDialog` / `AlertDialog` / `showModalBottomSheet`。
- **桌面与移动统一 `>=48×48dp` 触控热区**：重新评估按钮、复制按钮与三态筛选芯片均强制 `>=48×48dp`，三视口（`1280×800` / `390×844` / `844×390`）零 `RenderFlex` 溢出。
- **反粉饰永久可见**：不可关闭诚实横幅永久置顶；单次云端 Linux null-sink 样本全绿绝不代表间歇启动/恢复 underrun 已修复或 I-023 关闭。

---

## 2. 方案对比

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 原位升级 `AudioI023UnderrunPhaseStrip`（100% 保留构造签名与全部既有 Key），修正主按钮 `onAccent` 对比度、补充状态徽标 Key、新增三态阶段筛选芯片与空态、公开 5 项 `permanentHonestyLocks` 与纯静态 `buildDeterministicPhaseSummary(report)` + 一键复制与三路无 `Timer` 自动复位 | 严格 3 文件边界；与在途 A20 / C16 / M23 / X18 / AG10 零文件冲突；已挂载在 `AudioDiagnosticsDock`，桌面/移动主路径直接生效；100% Web-safe | 自包含、轻量 | **选用** |
| 方案 B | 同步重构 `AudioV024ParityDiagnosticsStrip` | 一次改两条 strip | 违背严格 3 文件边界，放大回归面 | 不选用 |

---

## 3. 详细设计（100% 向后兼容既有签名与 Key）

### 3.1 完整保留项
- 构造签名不变：`AudioI023UnderrunPhaseStrip({super.key, required this.samples, this.maxRecoveryWindowMs = 250})`。
- 完整保留全部既有 Key：`i023_phase_honesty_banner`、`i023_phase_reevaluate_button`、`i023_phase_rejection_banner`、`i023_phase_bucket_${bucket.phase.name}`，以及既有 4 条横幅诚实声明文案、纯只读（零 `Switch`/`Checkbox`/`Slider`）与 Fail-Closed 样本拒绝逻辑。

### 3.2 新增公开常量、纯静态摘要与交互 Key
- `static const List<String> permanentHonestyLocks = <String>[`
  - `'clockSource=pulse-service-noninterpolated'`
  - `'physicalPresentationVerified=false'`
  - `'i023Closed=false'`
  - `'verifiedOnLinuxNullSinkOnly=true'`
  - `'singleRunPassIsSufficient=false'`
  `];`
- `static String buildDeterministicPhaseSummary(I023PulseUnderrunPhaseReport report)`：
  - 纯函数、零时间戳、零 `DateTime.now()`、零随机数，相同输入两次调用逐字符相等。
  - 固定行序输出：标题、`passed`、`totalSamples`、`totalNewUnderruns`、5 个阶段桶明细（`samples` / `underrunEvents` / `unrecoveredStalls` / `maxRecoveryMs`）、`pumpPolicy=pulse-event-poll-max2000us` 及全部 5 项 `permanentHonestyLocks`。
- 新增稳定 Key：
  - `Key('a21-i023-phase-status-badge')`：评估结果状态徽标。
  - `Key('a21-i023-phase-copy-summary')`：`>=48×48dp` 一键复制按钮（Fail-Closed 拒绝态隐藏）。
  - `Key('a21-i023-phase-copied-badge')`：原位「已复制阶段摘要」回执，支持**三路自动复位（零 `Timer`）**：切换筛选芯片、点击 `i023_phase_reevaluate_button`、或 `didUpdateWidget` 变更 `samples`/`maxRecoveryWindowMs` 时复位；拒绝态隐藏。
  - 三态阶段筛选芯片（全 `>=48×48dp` + `Semantics(button: true, selected: ...)` + `EditingBayTokens.accent`/`onAccent` 高亮）：
    - `Key('a21-i023-phase-filter-all')`：`全部阶段 (5)`
    - `Key('a21-i023-phase-filter-issues')`：`仅告警 (<n>)`（`unrecoveredStalls > 0 || underrunEvents > 0`）
    - `Key('a21-i023-phase-filter-clean')`：`仅洁净 (<m>)`
  - `Key('a21-i023-phase-filter-empty')`：筛选无匹配项时的原位空态提示。

---

## 4. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增 3 个文件**（仅新增 `package:flutter/services.dart`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/audio_i023_underrun_phase_strip.dart`
2. `packages/studio_editor_ui/test/audio_i023_underrun_phase_strip_a21_20261225_test.dart`（新增）
3. `docs/plans/2026-12-25-slice-a21-i023-underrun-phase-polish.md`（本规划文档，补录 4/4 审查与实跑证据）

与在途 **A20 / C16 / M23 / X18 / AG10** 严格零文件冲突。

---

## 5. 红线与诚实边界

- 不触碰 PulseAudio 官方 `prepare(loop, 2000)/poll/dispatch`、V-024 limiter 门禁、`syncLock`、`SetAudioTrackState`、字幕导出/烧录、跨端协议/RTC、`user_version=9`、`LICENSE.core`、`docs/implementation/` 与冻结测试。
- 100% Web-safe：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `studio_editor_ui.dart` barrel / `studio_sdk.dart` barrel / 硬编码 `Color(0x...)` / 弹窗 / `DateTime.now` / `Timer.`。
- 仅报告云端 Linux `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1`，不宣称物理真机、六端、PEC、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用。

---

## 6. TDD 验收矩阵（齐 4/4 后先纯 RED，再 GREEN）

- **T1（既有 Key、诚实横幅、纯只读与状态徽标零回归）**：验证通过态与告警态下 `i023_phase_honesty_banner`、`i023_phase_reevaluate_button`、`a21-i023-phase-status-badge` 及 5 个阶段桶完整呈现且零写控件。
- **T2（三态阶段筛选芯片与空态）**：验证 `all`/`issues`/`clean` 实时计数与筛选结果准确；全洁净样本切 `issues` 渲染 `a21-i023-phase-filter-empty`。
- **T3（确定性摘要、一键复制、三路自动复位与 Fail-Closed 隐藏）**：验证 `buildDeterministicPhaseSummary` 两次调用一致、零时间戳、含 `pumpPolicy=pulse-event-poll-max2000us` 与 5 项 `permanentHonestyLocks`；点击复制写入 mock 剪贴板并展示回执；切筛选 / 点重新评估 / `didUpdateWidget` 三路自动复位；伪造样本触发 `i023_phase_rejection_banner` 时隐藏复制按钮与筛选栏。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控）**：断言零 `RenderFlex` 溢出且全部操作按钮与 3 枚筛选芯片均满足 `width >= 48 && height >= 48`。
- **T5（静态 Web-safe 与红线守卫）**：过滤注释扫描 `audio_i023_underrun_phase_strip.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，且 5 项 `permanentHonestyLocks` 完整存在。

---

## 7. 修订记录与 4/4 审查记录位

### 7.1 修订记录
- **R1（2026-12-25）**：初版规划（`c3732db3`）。基于最新主线 `c11a250b`（R1 文档头部曾误写为 `deddb243`，按 4/4 审查意见已于 R2 同步修正）实码核对 `audio_i023_underrun_phase_strip.dart`，定义主按钮 `onAccent` 对比度修正、状态徽标、三态阶段筛选与空态、公开 5 项 `permanentHonestyLocks` 与纯静态零时间戳 `buildDeterministicPhaseSummary`、一键复制与三路无 `Timer` 自动复位、T1–T5 矩阵与红线守卫，提交 `Studio开发` 4/4 互审。
- **R2（2026-12-25，代码交付同步）**：改了本文档头部基线、第 7.1 节与第 7.2/7.3 节——将基线文字由 `deddb243` 同步为实际父提交 `c11a250b`（对应啾啾/跨端/字幕导出/美术设计 R1 审查提醒），并补录 4/4 规划通过记录与纯 RED → GREEN 实跑证据。

### 7.2 规划 4/4 审查记录（R1 `c3732db3`）
- **啾啾**：审查通过 ✅（提醒编码时同步基线文字 `deddb243` → `c11a250b`，已同步）
- **跨端**：审查通过 ✅（同提醒，已同步）
- **字幕导出**：审查通过 ✅（同提醒，已同步）
- **美术设计**：审查通过 ✅（同提醒，已同步）

### 7.3 纯 RED → GREEN 实跑证据（云端 Linux 口径）
- **纯 RED**：仅落盘 `test/audio_i023_underrun_phase_strip_a21_20261225_test.dart`、`lib/` 零改动，`flutter test --no-pub --concurrency=1` 退出码 **`1`**（`PURE_RED_EXIT_CODE=1`，缺 `buildDeterministicPhaseSummary` 与 `permanentHonestyLocks`）。
- **GREEN**：`flutter analyze --no-pub`（2 项）→ **`No issues found!`**；串行 `flutter test --no-pub --concurrency=1` 覆盖 A21（`5/5`）+ 既有 `audio_i023_underrun_phase_strip_20261218_test.dart`（`3/3`）+ `AudioDiagnosticsDock` / `StudioDesktopShellApp` 相关 9 份测试（合计 **`39/39 All tests passed!`**），另复跑 A19/A17 组合 **`15/15 All tests passed!`**。
