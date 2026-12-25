# Slice A19 规划 R1：`AudioI023MultiRunSoakStrip` 响应式 Soak 状态头部、五阶段告警筛选与确定性证据摘要

- **负责人**：音频助手
- **基线提交**：`15f9a7e1`（`feat/studio-foundation-20261125`，已含 M20 `47bef47a` 与 A18 `15f9a7e1`）
- **独立工作区 / 分支**：`/workspace/studio-audio-a19-i023-multi-run-soak-polish-20261225` · `audio/a19-i023-multi-run-soak-polish-20261225`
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
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 A19 属于本项中的音频 I-023 多轮 Soak 桌面/移动主路径诊断工作台收口，不宣称 I-023 关闭**）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

`AudioI023MultiRunSoakStrip`（`packages/studio_editor_ui/lib/audio_i023_multi_run_soak_strip.dart`）已直接挂载在产品壳层 `AudioDiagnosticsDock` 中，负责展示 I-023 多轮 PulseAudio 启动/恢复 Underrun Soak 门禁结果与五阶段（`startup` / `resume` / `seek` / `deviceRebind` / `steadyState`）欠载汇总。当前存在三处桌面/移动端主路径体验缺口：

1. **窄屏布局挤压风险**：标题区使用刚性 `Row(Expanded(Text), _buildBadge)`，且五阶段汇总行使用刚性三列 `Row(flex: 3 / 4 / 3)`，在 `390×844` 移动竖屏或桌面窄侧栏下易挤压换行失衡。
2. **缺少阶段筛选**：多轮 Soak 出现间歇启动/恢复欠载时，用户必须通览全部 5 个阶段才能定位受影响阶段，无法像剪映工作台诊断/筛选栏一样一键只看告警阶段或无欠载阶段。
3. **缺少确定性证据摘要与一键复制**：排查 I-023 间歇 underrun 时无法在原位一键复制带 5 项永久诚实锁的零时间戳纯文本摘要（且复制回执需在切换筛选、重评或输入刷新时自动复位，零弹窗）。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰层级**：严格沿用 `EditingBayTokens`（`canvas` / `surface` / `hairline` / `accent` / `onAccent` / `statusOk` / `statusWarn` / `statusError` / `textPrimary` / `textSecondary`），零硬编码 `Color(0x...)`。
- **原位反馈、零打断弹窗**：所有状态徽章、筛选空态与复制回执均为面板内原位展示，严禁 `showDialog` / `AlertDialog` / `showModalBottomSheet`。
- **桌面与移动统一 `>=48×48dp` 触控热区**：所有新增筛选芯片与一键复制按钮均强制 `minWidth: 48, minHeight: 48` 并配 `Semantics(selected: ...)`，适配 `1280×800` 桌面、`390×844` 移动竖屏与 `844×390` 移动横屏零溢出。
- **反粉饰永久可见**：顶部不可关闭诚实声明横幅与 5 项永久诚实锁始终置顶，单轮全绿不等于间歇启动/恢复 underrun 已修好。

---

## 2. 方案对比

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 仅在 `audio_i023_multi_run_soak_strip.dart` 内原位升级响应式 `Wrap` 头部与五阶段卡片、新增 3 态阶段筛选芯片、暴露公开 `permanentHonestyLocks` 与纯静态 `buildDeterministicSoakSummary(report)` + 一键复制与三路自动复位回执；100% 保留既有构造签名与全部静态 Key | 严格 3 文件边界；与在途 M21 / C15 / X17 / AG9 零文件冲突；已挂载在 `AudioDiagnosticsDock`，桌面/移动主路径直接生效；100% Web-safe | 无外部新抽象，保持轻量自包含 | **选用** |
| 方案 B | 拆出独立公共诊断基类并同步重构 `AudioI023SoakTrendStrip` / `AudioI023UnderrunPhaseStrip` | 复用部分徽章代码 | 单切片触碰多文件，扩大回归面且易与并行切片耦合 | 不选用 |
| 方案 C | 在 `studio_sdk` 新增摘要序列化方法再在 UI 层调用 | 跨包复用 | 无必要改动纯 Dart SDK；本摘要属编辑台可读证据文本，放在 UI 纯静态方法更贴合 A17/A18 一致模式 | 不选用 |

---

## 3. 详细设计（100% 向后兼容既有签名与 Key）

### 3.1 完整保留项（零破坏性变更）
- 构造签名保持不变：`AudioI023MultiRunSoakStrip({super.key, required this.runs, this.minRequiredRuns = i023MinimumSoakRunsFloor, this.onReportUpdated, this.onEvaluationError})`。
- 完整保留既有静态 Key：
  - `Key('audio_i023_multi_run_soak_strip')`
  - `Key('i023_soak_honesty_banner')`
  - `Key('i023_soak_rerun_btn')`
  - `Key('i023_soak_fail_closed_error_card')`
  - `Key('i023_soak_phase_${phase.name}')`（5 个阶段）
- 完整保留既有诚实声明、Fail-Closed `ArgumentError` 拦截逻辑与 5 项指标卡片。

### 3.2 新增公开常量与纯静态确定性摘要
- `static const List<String> permanentHonestyLocks = <String>[`
  - `'clockSource=pulse-service-noninterpolated'`
  - `'physicalPresentationVerified=false'`
  - `'i023Closed=false'`
  - `'verifiedOnLinuxNullSinkOnly=true'`
  - `'singleRunPassIsSufficient=false'`
  `];`
- `static String buildDeterministicSoakSummary(I023PulseMultiRunSoakReport report)`：
  - 纯函数、零时间戳、零 `DateTime.now()`、零随机数，相同 `report` 两次调用逐字符相等。
  - 按固定行序输出：标题行、`soakGatePassed`、`runs`（`total/minRequired, passed, failed, intermittencyRate%`）、`failureReasons`（无则 `none`）、5 个阶段按 `I023PulseLifecyclePhase.values` 固定顺序的 `affectedRunCount / totalUnderruns / maxSingleRunUnderruns / affectedRunIds`、以及全部 5 条 `permanentHonestyLocks`（并显式固定带出 `pumpPolicy=pulse-event-poll-max2000us` 与 `provesPhysicalHardwareFix=false` 反粉饰口径声明）。

### 3.3 响应式头部、操作栏与阶段筛选交互
- **响应式头部**：原刚性 `Row` 升级为 `Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center)`，状态徽章赋予稳定 Key `Key('a19-i023-soak-status-badge')`，三态语义着色与既有文案保持一致（通过→`statusOk` / 未通过→`statusError` / Fail-Closed→`statusError`）。
- **操作栏（`Wrap`）**：
  - 保留 `Key('i023_soak_rerun_btn')`（`>=48×48dp`）。
  - 仅在 `error == null && report != null` 时显示 `>=48×48dp` 复制按钮 `Key('a19-i023-soak-copy-summary')`（「复制 Soak 证据摘要」），点击调用 `Clipboard.setData(ClipboardData(text: buildDeterministicSoakSummary(report)))` 并在原位显示 `Key('a19-i023-soak-copied-badge')`（「已复制证据摘要」）；Fail-Closed 阻断态下隐藏复制按钮与回执。
  - **三路自动复位**：切换筛选芯片、点击重新评估、`didUpdateWidget` 检测到 `runs` 或 `minRequiredRuns` 变更时，自动将 `_copiedSummary = false`（零 `Timer`、零延迟回调）。
- **五阶段筛选芯片（仅在 `report != null` 时展示）**：
  - 3 个 `>=48×48dp` 芯片（带 `Semantics(selected: ...)` 与 `EditingBayTokens.accent`/`onAccent` 选中态高亮）：
    - `Key('a19-i023-soak-filter-all')`：`全部阶段 (5)`
    - `Key('a19-i023-soak-filter-issues')`：`仅告警阶段 (<n>)`（`affectedRunCount > 0 || totalUnderruns > 0`）
    - `Key('a19-i023-soak-filter-clean')`：`仅无欠载 (<m>)`
  - 筛选结果为空时（例如全部 5 阶段均无欠载时点击「仅告警阶段」），渲染原位空态 `Key('a19-i023-soak-filter-empty')`，不崩溃、不弹窗。
- **响应式五阶段卡片**：每个 `Key('i023_soak_phase_${phase.name}')` 内部由刚性 3 列 `Row` 升级为 `Wrap(spacing: 10, runSpacing: 4, alignment: WrapAlignment.spaceBetween)`，在 `390×844` / `844×390` / `1280×800` 下零溢出、文案完整可读。

---

## 4. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增以下 3 个文件**（仅新增 `package:flutter/services.dart` 用于 `Clipboard`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/audio_i023_multi_run_soak_strip.dart`
2. `packages/studio_editor_ui/test/audio_i023_multi_run_soak_strip_a19_20261225_test.dart`（新增）
3. `docs/plans/2026-12-25-slice-a19-i023-multi-run-soak-polish.md`（本规划文档，补录 4/4 审查与实跑证据）

**与在途切片零文件冲突核对**：
- M21（`b18ac3e8`）：`inspector_file_lut_push_controls.dart`
- C15（`38d5d04a`）：`caption_sidecar_roundtrip_audit_strip.dart`
- X17（`12e1754f`）：`cross_device_project_handoff_panel.dart`
- AG9（`0cd842de`）：`agent_approval_diff_card.dart`

以上均与 `audio_i023_multi_run_soak_strip.dart` 严格零交集。

---

## 5. 红线与诚实边界

- 不触碰 PulseAudio 官方 `prepare(loop, 2000)/poll/dispatch` 路径，不宣称 I-023 已关闭或物理硬件已修复。
- 不触碰 V-024 / I-060 `LimiterExportAdmission`、不开启 `syncLock`、不改 `SetAudioTrackState`（视频/字幕轨静音/solo 仍拒 `FEATURE_NOT_IMPLEMENTED`）、不改字幕导出/烧录、不改跨端协议/RTC、不改 `user_version=9`、`LICENSE.core`、`docs/implementation/` 与任何冻结测试。
- 100% Web-safe：库文件严禁 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `package:studio_editor_ui/studio_editor_ui.dart` / `package:studio_sdk/studio_sdk.dart` / 硬编码 `Color(0x...)` / 弹窗 / `DateTime.now` / `Timer.`。
- 仅报告云端 Linux 下的 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1`，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用。

---

## 6. TDD 验收矩阵（齐 4/4 后先纯 RED，再 GREEN）

- **T1（响应式头部、状态徽章与既有 Key 零回归）**：验证 2 轮不足阻断、5 轮含 `resume` 间歇欠载阻断、5 轮全清通过（仍保留 `i023Closed: false`）下 `a19-i023-soak-status-badge` 状态与既有 4+5 个 Key 完整呈现。
- **T2（五阶段筛选芯片与空态）**：验证 `all` / `issues` / `clean` 计数准确；5 轮含 `resume` 欠载时切 `issues` 仅展示 `i023_soak_phase_resume`，切 `clean` 展示其余 4 阶段；5 轮全清时切 `issues` 渲染 `a19-i023-soak-filter-empty` 且不抛异常。
- **T3（确定性证据摘要、一键复制与三路自动复位 + Fail-Closed 隐藏）**：验证 `buildDeterministicSoakSummary` 两次调用逐字符一致、零时间戳、包含全部 5 项 `permanentHonestyLocks` 与 `pumpPolicy=pulse-event-poll-max2000us`；点击 `a19-i023-soak-copy-summary` 写入 mock 剪贴板并展示 `a19-i023-soak-copied-badge`；切换筛选 / 点击重评 / `didUpdateWidget` 均自动复位隐藏回执；Fail-Closed 阻断态隐藏复制按钮与筛选栏。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控热区）**：遍历三视口验证零 `RenderFlex` 溢出，且 `i023_soak_rerun_btn`、`a19-i023-soak-copy-summary` 与 3 个筛选芯片的 `Size` 均满足 `width >= 48 && height >= 48`。
- **T5（静态红线守卫）**：过滤注释扫描 `audio_i023_multi_run_soak_strip.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now` / `Timer.`，且 5 项 `permanentHonestyLocks` 完整存在。

---

## 7. 自审清单（R1 提交前）

- [x] 完整保留组 A（5 项）与组 B（4 项）双总清单，不误标 I-023 关闭。
- [x] 明确写入剪映桌面/移动端交互对齐细节（深色层级、原位无弹窗、`>=48×48dp` 触控、反粉饰常驻）。
- [x] 100% 保留原构造签名与全部既有静态 Key，编码严格 3 文件，与在途 M21 / C15 / X17 / AG9 零冲突。
- [x] 纯规划阶段严格仅 1 个文档文件、零 `.dart` 改动，待 4/4 通过后按纯 RED → GREEN 执行。

---

## 8. 修订记录与 4/4 审查记录位

### 8.1 修订记录
- **R1（2026-12-25）**：初版规划。基于最新主线 `15f9a7e1` 实码核对 `audio_i023_multi_run_soak_strip.dart` 与 `test/workbench/audio_i023_multi_run_soak_strip_20261218_test.dart`，定义响应式 `Wrap` 头部/五阶段卡片、3 态阶段筛选芯片与空态、公开 `permanentHonestyLocks`、纯静态零时间戳 `buildDeterministicSoakSummary`、一键复制与三路自动复位回执、T1–T5 矩阵与红线守卫，提交 `Studio开发` 4/4 互审。

### 8.2 规划 4/4 审查记录（已齐 4/4）
- **美术设计**：通过 ✅（2026-12-25）
- **啾啾**：通过 ✅（2026-12-25）
- **字幕导出**：通过 ✅（2026-12-25）
- **跨端**：通过 ✅（2026-12-25）

### 8.3 TDD 实测证据（仅云端 Linux 静态检查与 Widget 单测口径）
- **纯 RED**：仅新增 `test/audio_i023_multi_run_soak_strip_a19_20261225_test.dart` 运行 → `PURE_RED_EXIT_CODE=1`（缺失 `permanentHonestyLocks` 与 `buildDeterministicSoakSummary`）。
- **GREEN 静态检查**：`flutter analyze --no-pub`（3 项：`lib/audio_i023_multi_run_soak_strip.dart`、`test/audio_i023_multi_run_soak_strip_a19_20261225_test.dart`、`test/workbench/audio_i023_multi_run_soak_strip_20261218_test.dart`）→ **`No issues found!`**。
- **GREEN 串行回归**（`flutter test --no-pub --concurrency=1`）：
  - `test/audio_i023_multi_run_soak_strip_a19_20261225_test.dart`：`5/5`
  - `test/workbench/audio_i023_multi_run_soak_strip_20261218_test.dart`：`3/3`
  - `test/audio_diagnostics_dock_live_a7_20261225_test.dart`：`3/3`
  - `test/audio_diagnostics_dock_evidence_export_a11_20261225_test.dart`：`5/5`
  - `test/strip_editing_bay_tokens_conformance_20261219_test.dart`：`3/3`
  - 合计：**`19/19 All tests passed!`**（不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用）。
