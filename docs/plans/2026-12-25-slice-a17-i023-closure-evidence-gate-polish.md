# Slice A17 规划 R1：`AudioI023ClosureEvidenceGateStrip` 响应式门禁头部、阻断分类筛选与确定性证据摘要复制

> **基线**：`dad28e97`（`feat/studio-foundation-20261125`）
> **工作区 / 分支**：`/workspace/studio-audio-a17-i023-closure-gate-polish-20261225` · `audio/a17-i023-closure-gate-polish-20261225` · `origin push=DISABLED`
> **状态**：Plan R1（纯规划提交，齐 4/4 同伴审查前不编码、不写测试）

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留，本切片为严格只读诊断面，不引入文档写入。
2. Agent 时间线路由：保留，本切片不修改 Agent 路由代码。
3. 跨端工程互通与归档：保留，本切片不修改跨端归档与配对代码。
4. 后台任务中心：保留，本切片不修改后台任务中心代码。
5. 全量测试：保留；本切片仅新增云端 Linux Flutter Widget 单元测试与既有音频诊断回归，不提前编写六端 10000+ 用例。

**第二组（其余遗留项）**
6. 时间线预览与导出一致 PEC：保留；不宣称总体预览与导出一致。
7. 美术设计与商业化 UI 工作台：本切片遵循 `EditingBayTokens` 深色分层与全量 `>=48×48dp` 触控规范。
8. 音频 / 字幕 / 跨端三条专项线收口：**本切片归属音频专项线（I-023 间歇 Pulse underrun 关闭证据门禁只读审计面）**，打磨 `AudioI023ClosureEvidenceGateStrip` 的桌面/移动主路径交互与证据导出能力。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

---

## 2. 现状问题与剪映暗房交互对齐

目标文件：`packages/studio_editor_ui/lib/audio_i023_closure_evidence_gate_strip.dart`（275 行，纯只读、100% Web-safe，直接挂载在 `AudioDiagnosticsDock` 中）。

现存 3 处桌面/移动主路径缺口：
1. **单行 `Row` 头部在 `390×844` / `844×390` 窄屏挤压**：标题与「重新校验关闭证据」按钮挤在同一行 `Row`，缺少响应式 `Wrap` 与一眼可见的语义状态徽章。
2. **阻断门禁缺少分类快速筛选**：`report.remainingBlockingGates` 混排外部物理真机签核阻断与本地 Linux null-sink Soak/趋势阻断，移动端排查耗时。
3. **缺少确定性关闭证据摘要一键复制**：开发者在提交复核或记录 I-023 进展时，缺少将 `evidenceSha256`、Soak 轮次、剩余阻断门禁与全部 I-023 永久诚实不变量一键复制为纯文本的能力。

---

## 3. 方案设计与对比

- **方案 A（仅改头部 `Row` 为 `Wrap`）**：修掉窄屏挤压，但缺少阻断分类筛选与确定性证据复制，排障效率仍低。
- **方案 B（采用，剪映暗房面板习惯 + 100% 兼容既有接口）**：
  1. **保留原构造函数与全部既有 `Key`**（`honestyBannerKey`、`recheckButtonKey`、`failClosedBlockKey`），升级为 `StatefulWidget` 管理筛选与复制回执状态（严格只读，零文档写入、零弹窗）。
  2. **响应式 `Wrap` 头部 + 实时语义状态徽章**：
     - 新增 `Key('a17-i023-gate-status-badge')`（Fail-Closed 态展示 `Fail-Closed 拦截`，正常态展示 `I-023 不可关闭 · 阻断 ${report.remainingBlockingGates.length} 项`）；
     - 「重新校验关闭证据」按钮保持 `>=48×48dp` 并在点击时先自动复位复制回执再触发 `onRecheckRequested`。
  3. **3 枚 `>=48×48dp` 阻断门禁筛选芯片（默认 `全部`，100% 兼容既有回归）**：
     - `Key('a17-i023-filter-all')`（`全部`）；
     - `Key('a17-i023-filter-external')`（`外部/真机阻断`：归类不含 `soak` / `trend` / `linux` / `local` 的外部物理硬件/签核门禁）；
     - `Key('a17-i023-filter-local')`（`本地 Soak/趋势阻断`：归类含 `soak` / `trend` / `linux` / `local` 的本地门禁）；
     - 选中态以 `EditingBayTokens.accent` / `onAccent` 高亮；筛选结果为空时原位展示 `Key('a17-i023-filter-empty')`。
  4. **纯静态确定性关闭证据摘要 + 一键复制与自动复位回执**：
     - 新增公开常量 `permanentHonestyLocks`（完整包含 8 项 I-023 诚实锁：`clockSource == "pulse-service-noninterpolated"`、`pumpPolicy == "pulse-event-poll-max2000us"`、`physicalPresentationVerified == false`、`i023Closed == false`、`canCloseI023 == false`、`verifiedOnLinuxNullSinkOnly == true`、`singleRunPassIsSufficient == false`、`provesPhysicalHardwareFix == false`）；
     - 新增纯静态方法 `AudioI023ClosureEvidenceGateStrip.buildDeterministicClosureSummary(I023PulseClosureEvidenceReport report)`（零时间戳、零随机数，含 `releaseCandidateLabel`、`evidenceSha256`、`soakPassedRuns/soakTotalRuns`、`remainingBlockingGates`、全部 `permanentHonestyLocks` 与 `syncLockUntouched=true; sixPlatformVerified=false`）；
     - 新增 `>=48×48dp` 复制按钮 `Key('a17-i023-copy-summary')` 与原位回执 `Key('a17-i023-copied-badge')`（切筛选或触发重校验自动复位）。

---

## 4. 严格变更范围（编码阶段 ≤ 3 文件，零冲突）

1. `packages/studio_editor_ui/lib/audio_i023_closure_evidence_gate_strip.dart`（仅新增 `import 'package:flutter/services.dart';`，100% Web-safe）。
2. `packages/studio_editor_ui/test/audio_i023_closure_evidence_gate_strip_a17_20261225_test.dart`（新建，T1–T5，先纯 RED 后 GREEN）。
3. `docs/plans/2026-12-25-slice-a17-i023-closure-evidence-gate-polish.md`（本规划文档 §7 补录审阅与实跑证据）。

**冲突核对**：与最新主线 `dad28e97` 及在途 **AG7（`agent_approval_diff_card.dart`）**、**M18（`nerf_3dgs_l1_inspection_panel.dart`）**、**X15（`collab_edit_panel.dart`）** 严格零文件冲突。

---

## 5. 自审与红线核对清单

- 官方 I-023 Pulse 路径（`pa_mainloop_prepare(loop, 2000)/poll/dispatch`）与官方 limiter 门禁零触碰；绝不将单次测试全绿当作 I-023 已修复；
- 严格只读诊断面，零 `SetAudioTrackState` / `syncLock` / 文档写入；
- 100% Web-safe：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `package:studio_sdk/studio_sdk.dart` / `Color(0x...)` / 弹窗 / `DateTime.now` / `Timer.`；
- 全量交互按钮与筛选芯片满足 `>=48×48dp`（`EditingBayTokens.minTouch`）；
- 云端 Linux 局部单测口径诚实声明：不宣称真机硬件、I-023 关闭、默认导出启用 limiter 或六端真机验收。

---

## 6. 测试矩阵（严格先纯 RED 后 GREEN）

- **T1（状态徽章、默认全量与阻断分类筛选）**：默认显示全部 `remainingBlockingGates`，状态徽章展示阻断项数；切换 `外部/真机阻断` / `本地 Soak/趋势阻断` 正确过滤，命中 0 项时显示 `a17-i023-filter-empty`，`honestyBannerKey` 永久可见。
- **T2（确定性摘要复制与自动复位）**：`buildDeterministicClosureSummary(report)` 两次调用字节级一致，含 `evidenceSha256`、全部 8 项 `permanentHonestyLocks` 与 `syncLockUntouched=true; sixPlatformVerified=false`；点击 `a17-i023-copy-summary` 写入模拟 `Clipboard` 并展示 `a17-i023-copied-badge`，切筛选或点击 `recheckButtonKey` 后自动复位。
- **T3（Fail-Closed 异常输入保护）**：非法输入触发 `failClosedBlockKey`，状态徽章切换为 `Fail-Closed 拦截`，不崩溃、不弹窗，复制按钮隐藏。
- **T4（三视口响应与触控热区）**：`1280×800`、`390×844`、`844×390` 零 `RenderFlex` 溢出，新增筛选芯片、复制按钮与重校验按钮均 `>=48×48dp`。
- **T5（静态 Web-safe 与 I-023 诚实红线守卫）**：过滤 `//` 注释行扫描 `lib/audio_i023_closure_evidence_gate_strip.dart`，确认零禁用 import/硬编码色值/弹窗/时钟，且包含全部 8 项 I-023 永久诚实锁。
- **回归**：串行回归 `audio_diagnostics_dock_live_a7_20261225_test.dart` 与 `audio_diagnostics_dock_evidence_export_a11_20261225_test.dart`。

---

## 7. 修改记录

- **2026-12-25（R1 初稿与自审，基线 `dad28e97`）**：
  - 改前：尚无 Slice A17 规划；`AudioI023ClosureEvidenceGateStrip` 头部为单行 `Row`，缺少状态徽章、阻断分类筛选芯片与确定性关闭证据摘要复制。
  - 改后：新建本规划文档，明确 3 文件范围、T1–T5 测试矩阵、两组总清单与 8 项 I-023 永久诚实锁；提交 `Studio开发` 请 `@啾啾` `@字幕导出` `@跨端` `@美术设计` 4/4 审查，齐 4/4 前不编码。

- **2026-12-25（4/4 规划通过与 TDD 编码完成，采纳 `@啾啾` 非阻塞提示）**：
  - 4/4 规划通过：啾啾（附 `didUpdateWidget` 自动复位 `_copiedSummary` 提示）、字幕导出、美术设计、跨端。
  - 改前：仅提交 Plan R1 文档（`52a08f61`）；生产代码尚无响应式 `Wrap` 头部、状态徽章、阻断分类筛选与确定性关闭证据摘要复制。
  - 改后：
    1. **纯 RED 阶段**：先新建 `test/audio_i023_closure_evidence_gate_strip_a17_20261225_test.dart`（T1–T5），未改生产代码运行 `flutter test --no-pub --concurrency=1` 稳定失败（`PURE_RED_EXIT_CODE=1`，`Member not found: buildDeterministicClosureSummary / permanentHonestyLocks`）。
    2. **GREEN 阶段**：更新 `lib/audio_i023_closure_evidence_gate_strip.dart`（严格 100% Web-safe，仅新增 `package:flutter/services.dart`），采纳 `@啾啾` 提示在 `didUpdateWidget` 中入参变化时自动复位 `_copiedSummary = false`；修正本地门禁匹配规则为 `null_sink` / `soak_trend` / `local`，确保 `REAL_SINK_SOAK_PENDING` 与 `PHYSICAL_HARDWARE_PRESENTATION_PENDING` 准确归属「外部/真机阻断」。
    3. **云端 Linux 实跑证据**：`flutter analyze --no-pub` 覆盖 4 文件 → `No issues found!`；串行 `flutter test --no-pub --concurrency=1` 覆盖 A17（`5/5`）+ A7（`3/3`）+ A11（`5/5`）= **`13/13 All tests passed!`**（仅云端 Linux 静态分析与 Widget 单测口径，不宣称物理真机、I-023 关闭、默认导出启用 limiter 或六端真机验收）。
