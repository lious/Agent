# Slice A20 规划 R1：`AudioI023SoakTrendStrip` 响应式趋势对比头部、五阶段增量筛选与确定性趋势摘要

- **负责人**：音频助手
- **基线提交**：`9a80f7b6`（`feat/studio-foundation-20261125`，已含 X17 / AG9 / A19）
- **独立工作区 / 分支**：`/workspace/studio-audio-a20-i023-soak-trend-polish-20261225` · `audio/a20-i023-soak-trend-polish-20261225`
- **远端推送**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）
- **阶段状态**：**代码已提交（4/4 规划通过 → 纯 RED → GREEN 全绿，待 4/4 独立只读代码复测）**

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
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 A20 属于本项中的音频 I-023 多轮 Soak 趋势对比桌面/移动主路径诊断工作台收口，不宣称 I-023 关闭**）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

`AudioI023SoakTrendStrip`（`packages/studio_editor_ui/lib/audio_i023_soak_trend_strip.dart`）已挂载在产品壳层 `AudioDiagnosticsDock` 中，用于只读对比基线与候选两次多轮 PulseAudio Soak 报告（`improved` / `unchanged` / `regressed` / `insufficientEvidence`）及 5 个生命周期阶段增量。当前存在三处桌面/移动端主路径缺口：

1. **窄屏刚性布局挤压**：顶栏标题与「重新对比趋势」按钮使用刚性 `Row(Expanded, OutlinedButton)`，且五阶段增量行使用刚性 3 列 `Row(SizedBox(width: 112), Expanded, Text)`，在 `390×844` 移动竖屏与桌面窄侧栏下易挤压折行失衡。
2. **缺少增量状态筛选**：出现局部阶段退化（如 `resume` 退化而其余阶段改善/持平）时，无法一键过滤「仅退化 / 仅改善 / 仅持平」，排障效率低。
3. **缺少确定性趋势摘要与原位一键复制**：无法在面板原位一键复制带 6 项永久诚实锁与 `pumpPolicy=pulse-event-poll-max2000us` 的零时间戳纯文本趋势摘要（且复制回执应在切换筛选、点击重新对比或输入刷新时自动复位，零弹窗）。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰层级**：严格沿用 `EditingBayTokens`（`canvas` / `surface` / `hairline` / `accent` / `onAccent` / `statusOk` / `statusWarn` / `statusError` / `statusInfo` / `textPrimary` / `textSecondary`），零硬编码 `Color(0x...)`。
- **原位反馈、零弹窗**：筛选芯片选中高亮（`accent`/`onAccent` + `Semantics(selected)`）、空态与复制回执均原位展示，严禁 `showDialog` / `AlertDialog` / `showModalBottomSheet`。
- **桌面与移动统一 `>=48×48dp` 触控热区**：全部新增筛选芯片、一键复制按钮与既有重新对比按钮均强制 `minWidth: 48, minHeight: 48`，适配 `1280×800` / `390×844` / `844×390` 零溢出。
- **反粉饰永久可见**：6 项不可关闭诚实声明始终置顶，退化阶段不可被总和掩盖，仅云端 Linux null-sink 趋势对比绝不代表真机硬件修复或 I-023 关闭。

---

## 2. 方案对比

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 将 `AudioI023SoakTrendStrip` 原位升级为 `StatefulWidget`（100% 保留构造签名与 4 个公开静态 Key），改造响应式 `Wrap` 头部/五阶段卡片、新增 4 态增量筛选芯片与空态、公开 6 项 `permanentHonestyLocks` 与纯静态 `buildDeterministicTrendSummary(report)` + 一键复制与三路自动复位回执 | 严格 3 文件边界；与在途 M22 / C16 / AG10 零文件冲突；已挂载在 `AudioDiagnosticsDock`，桌面/移动主路径直接生效；100% Web-safe | 无额外跨包改动，自包含轻量 | **选用** |
| 方案 B | 同步重构 `AudioI023UnderrunPhaseStrip` 与 `AudioV024ParityDiagnosticsStrip` | 一次改多条 strip | 扩大单切片回归面，违背严格 3 文件边界 | 不选用 |
| 方案 C | 在 `studio_sdk` 中新增趋势摘要文本格式化器 | 跨包复用 | UI 诊断文本属于编辑台表现层，沿用 A17–A19 的 UI 纯静态函数模式更一致 | 不选用 |

---

## 3. 详细设计（100% 向后兼容既有签名与 Key）

### 3.1 完整保留项
- 构造签名不变：`AudioI023SoakTrendStrip({super.key, required this.baseline, required this.candidate, this.baselineLabel = 'baseline', this.candidateLabel = 'candidate', this.onRecheckRequested})`。
- 完整保留既有 4 个公开静态 Key：`honestyBannerKey`、`verdictBadgeKey`、`recheckButtonKey`、`failClosedBlockKey`，及既有 `verdict=${report.verdict.name}`、`schema=${report.schema}`、Fail-Closed 拦截文案与 6 项诚实声明横幅。

### 3.2 新增公开常量与纯静态确定性趋势摘要
- `static const List<String> permanentHonestyLocks = <String>[`
  - `'clockSource=pulse-service-noninterpolated'`
  - `'physicalPresentationVerified=false'`
  - `'i023Closed=false'`
  - `'verifiedOnLinuxNullSinkOnly=true'`
  - `'singleRunPassIsSufficient=false'`
  - `'provesPhysicalHardwareFix=false'`
  `];`
- `static String buildDeterministicTrendSummary(I023PulseSoakTrendComparisonReport report)`：
  - 纯函数、零时间戳、零 `DateTime.now()`、零随机数，相同输入两次调用逐字符相等。
  - 固定行序输出：标题、`schema`、`verdict`、基线→候选对比行（轮次与间歇率及 Δ）、`regressedPhases`、`improvedPhases`、`blockingReasons`、5 阶段增量明细、以及 `pumpPolicy=pulse-event-poll-max2000us` + 全部 6 项 `permanentHonestyLocks`。

### 3.3 响应式头部、操作栏、四态增量筛选与复制回执
- **响应式顶栏（`Wrap`）**：标题 + 可选 `recheckButtonKey`（`>=48×48dp`）+（仅在 `failClosedError == null && report != null` 时显示）`>=48×48dp` 复制按钮 `Key('a20-i023-trend-copy-summary')`（「复制趋势证据摘要」）+ 原位回执 `Key('a20-i023-trend-copied-badge')`（「已复制趋势摘要」）。
- **三路自动复位（零 `Timer`）**：切换筛选芯片、点击 `recheckButtonKey`（复位后再触发 `widget.onRecheckRequested?.call()`）、或在 `didUpdateWidget` 检测到 `baseline` / `candidate` / `baselineLabel` / `candidateLabel` 变更时自动复位 `_copiedSummary = false`。Fail-Closed 态隐藏复制按钮、回执与筛选栏。
- **四态增量筛选芯片（`Wrap`，全 `>=48×48dp` + `Semantics(button: true, selected: ...)` + `EditingBayTokens.accent`/`onAccent` 高亮）**：
  - `Key('a20-i023-trend-filter-all')`：`全部阶段 (5)`
  - `Key('a20-i023-trend-filter-regressed')`：`仅退化 (<n>)`
  - `Key('a20-i023-trend-filter-improved')`：`仅改善 (<m>)`
  - `Key('a20-i023-trend-filter-unchanged')`：`仅持平 (<k>)`
  - 筛选为空时渲染原位空态 `Key('a20-i023-trend-filter-empty')`。
- **响应式五阶段卡片**：每行升级为带 `Key('a20-i023-trend-phase-${delta.phase.name}')` 的 `Wrap` 卡片，三视口零溢出。

---

## 4. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增 3 个文件**（仅新增 `package:flutter/services.dart`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/audio_i023_soak_trend_strip.dart`
2. `packages/studio_editor_ui/test/audio_i023_soak_trend_strip_a20_20261225_test.dart`（新增）
3. `docs/plans/2026-12-25-slice-a20-i023-soak-trend-polish.md`（本规划文档，补录 4/4 审查与实跑证据）

与在途 **M22 / C16 / AG10** 严格零文件冲突。

---

## 5. 红线与诚实边界

- 不触碰 PulseAudio 官方 `prepare(loop, 2000)/poll/dispatch`、V-024 limiter 门禁、`syncLock`、`SetAudioTrackState`、字幕导出/烧录、跨端协议/RTC、`user_version=9`、`LICENSE.core`、`docs/implementation/` 与冻结测试。
- 100% Web-safe：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `studio_editor_ui.dart` barrel / `studio_sdk.dart` barrel / 硬编码 `Color(0x...)` / 弹窗 / `DateTime.now` / `Timer.`。
- 仅报告云端 Linux `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1`，不宣称物理真机、六端、PEC、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用。

---

## 6. TDD 验收矩阵（齐 4/4 后先纯 RED，再 GREEN）

- **T1（既有 4 个 Key、6 项诚实声明与多判决态零回归）**：验证 `improved` / `regressed` / `insufficientEvidence` 下 `honestyBannerKey`、`verdictBadgeKey`、`recheckButtonKey` 及 5 个阶段卡片完整呈现。
- **T2（四态增量筛选芯片与空态）**：验证 `all`/`regressed`/`improved`/`unchanged` 计数准确；局部退化时切 `regressed` 仅见退化阶段；全改善或全持平时切 `regressed` 渲染 `a20-i023-trend-filter-empty`。
- **T3（确定性趋势摘要、一键复制、三路自动复位与 Fail-Closed 隐藏）**：验证 `buildDeterministicTrendSummary` 两次调用一致、零时间戳、含 `pumpPolicy=pulse-event-poll-max2000us` 与全部 6 项 `permanentHonestyLocks`；点击复制写入 mock 剪贴板并展示回执；切筛选 / 点击 `recheckButtonKey` / `didUpdateWidget` 三路均复位；Fail-Closed（如空 label）隐藏复制按钮与筛选栏。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控热区）**：断言零 `RenderFlex` 溢出且全部操作按钮与 4 个筛选芯片满足 `width >= 48 && height >= 48`。
- **T5（静态 Web-safe 与红线守卫）**：过滤注释扫描 `audio_i023_soak_trend_strip.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，且 6 项 `permanentHonestyLocks` 完整存在。

---

## 7. 修订记录与 4/4 审查记录位

### 7.1 修订记录
- **R1（2026-12-25）**：初版规划。基于最新主线 `9a80f7b6` 实码核对 `audio_i023_soak_trend_strip.dart`，定义响应式 `Wrap` 头部/五阶段卡片、4 态增量筛选与空态、公开 6 项 `permanentHonestyLocks`、纯静态零时间戳 `buildDeterministicTrendSummary`、一键复制与三路自动复位回执、T1–T5 矩阵与红线守卫，提交 `Studio开发` 4/4 互审。

### 7.2 规划 4/4 审查记录
- **跨端**：✅ 通过（2026-12-25）
- **啾啾**：✅ 通过（2026-12-25）
- **美术设计**：✅ 通过（2026-12-25）
- **字幕导出**：✅ 通过（2026-12-25）

### 7.3 云端 Linux RED → GREEN 实跑证据
- **纯 RED**：仅新增 `test/audio_i023_soak_trend_strip_a20_20261225_test.dart`，未改 `lib/`，`flutter test --no-pub --concurrency=1 test/audio_i023_soak_trend_strip_a20_20261225_test.dart` → `PURE_RED_EXIT_CODE=1`（缺失 `buildDeterministicTrendSummary` / `permanentHonestyLocks`）。
- **GREEN 静态检查**：`flutter analyze --no-pub lib/audio_i023_soak_trend_strip.dart test/audio_i023_soak_trend_strip_a20_20261225_test.dart test/workbench/audio_i023_soak_trend_strip_20261218_test.dart` → **`No issues found!`**。
- **GREEN 串行测试**：`flutter test --no-pub --concurrency=1`（A20 `5/5` + `workbench/audio_i023_soak_trend_strip_20261218_test.dart` `3/3` + `strip_editing_bay_tokens_conformance_20261219_test.dart` `3/3`）→ **`11/11 All tests passed!`**。
- **诚实范围声明**：以上结果仅代表云端 Linux 静态检查与 Flutter Widget 单测通过，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
