# Slice A18 规划 R1：`AudioV024QualificationBundleStrip` 响应式资格头部、切片状态筛选与确定性证据摘要复制

> **基线**：`9b205216`（`feat/studio-foundation-20261125`）
> **工作区 / 分支**：`/workspace/studio-audio-a18-v024-qualification-bundle-polish-20261225` · `audio/a18-v024-qualification-bundle-polish-20261225` · `origin push=DISABLED`
> **状态**：Plan R1（纯规划提交，齐 4/4 同伴审查前不编码、不写测试）

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：保留，本切片为严格只读资格证据审计面，不引入文档写入。
2. Agent 时间线路由：保留，与在途 AG8 严格零文件冲突。
3. 跨端工程互通与归档：保留，与在途 X16 严格零文件冲突。
4. 后台任务中心：保留，本切片不触碰后台任务中心。
5. 全量测试：保留；本切片仅新增云端 Linux Flutter Widget 单元测试与既有音频诊断回归，不提前编写六端 10000+ 用例。

**第二组（其余遗留项）**
6. 时间线预览与导出一致 PEC：保留；不宣称总体预览与导出一致。
7. 美术设计与商业化 UI 工作台：遵循 `EditingBayTokens` 深色分层与全量 `>=48×48dp` 触控规范，与在途 M19 严格零文件冲突。
8. 音频 / 字幕 / 跨端三条专项线收口：**本切片归属音频专项线（V-024 / I-060 limiter 与响度资格证据包只读审计面）**，打磨 `AudioV024QualificationBundleStrip` 的桌面/移动主路径交互与确定性摘要导出。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

---

## 2. 现状问题与剪映暗房交互对齐

目标文件：`packages/studio_editor_ui/lib/audio_v024_qualification_bundle_strip.dart`（410 行，纯只读、100% Web-safe，直接挂载在 `AudioDiagnosticsDock` 中）。

现存 3 处桌面/移动主路径缺口：
1. **头部在窄屏易挤压且缺状态徽章**：`_buildHeader()` 缺少实时语义状态徽章，窄屏下标题与「重新评估」按钮需要响应式 `Wrap`。
2. **4 切片资格清单缺少状态快速筛选**：排查「哪些切片已通过 / 哪些切片缺失或失败」时，缺少 `>=48×48dp` 1-tap 状态筛选芯片。
3. **缺少确定性资格证据包摘要一键复制**：提交审计或记录 V-024 进度时，缺少将 `bundleSha256`、4 切片状态、剩余阻断门禁与全部 5 项 V-024 永久诚实锁一键复制为纯文本的入口。

---

## 3. 方案设计与对比

- **方案 A（仅改头部布局）**：解决窄屏挤压，但缺少切片筛选与确定性证据复制。
- **方案 B（采用，剪映暗房面板习惯 + 100% 兼容既有接口）**：
  1. **保留原构造器签名与全部既有 4 个 `Key`**（`v024_bundle_strip_root`、`v024_bundle_reevaluate_button`、`v024_bundle_honesty_banner`、`v024_bundle_error_block`），严格只读、零文档写入、零触碰官方 `LimiterExportAdmission`。
  2. **响应式 `Wrap` 头部 + 实时语义状态徽章**：
     - 新增 `Key('a18-v024-bundle-status-badge')`（Fail-Closed 态展示 `Fail-Closed 拦截`，正常态展示 `默认导出未启用 Limiter · 阻断 ${bundle.remainingBlockingGates.length} 项`）；
     - 「重新评估」按钮保持 `>=48×48dp` 并在点击或 `didUpdateWidget` 变更 `records` 时自动复位复制回执。
  3. **3 枚 `>=48×48dp` 切片状态筛选芯片（默认 `全部`，100% 兼容既有回归）**：
     - `Key('a18-v024-filter-all')`（`全部`）；
     - `Key('a18-v024-filter-passed')`（`已通过`：`record != null && record.passed`）；
     - `Key('a18-v024-filter-pending')`（`缺失/未通过`：`record == null || !record.passed`）；
     - 选中态使用 `EditingBayTokens.accent` / `onAccent` 高亮；筛选命中 0 项时原位展示 `Key('a18-v024-filter-empty')`。
  4. **纯静态确定性资格摘要 + 一键复制与自动复位回执**：
     - 新增公开常量 `permanentHonestyLocks`（完整包含 5 项 V-024 永久诚实锁：`canFlipOfficialExportGate == false`、`defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`、`verifiedOnLinuxCpuOnly == true`、`platformReviewAccepted == false`）；
     - 新增纯静态方法 `AudioV024QualificationBundleStrip.buildDeterministicBundleSummary(V024QualificationEvidenceBundle bundle)`（零时间戳、零随机数，含 `bundleSha256`、`allFourLinuxCpuSlicesPassed`、按固定顺序输出 4 切片状态、`remainingBlockingGates`、全部 5 项 `permanentHonestyLocks` 与 `syncLockUntouched=true; sixPlatformVerified=false`）；
     - 新增 `>=48×48dp` 复制按钮 `Key('a18-v024-copy-summary')` 与原位回执 `Key('a18-v024-copied-badge')`（切筛选、点击重算或 `didUpdateWidget` 变更 `records` 时自动复位，零弹窗）。

---

## 4. 严格变更范围（编码阶段 ≤ 3 文件，零冲突）

1. `packages/studio_editor_ui/lib/audio_v024_qualification_bundle_strip.dart`（仅新增 `import 'package:flutter/services.dart';`，100% Web-safe）。
2. `packages/studio_editor_ui/test/audio_v024_qualification_bundle_strip_a18_20261225_test.dart`（新建，T1–T5，先纯 RED 后 GREEN）。
3. `docs/plans/2026-12-25-slice-a18-v024-qualification-bundle-polish.md`（本规划文档 §7 补录 4/4 审阅与实跑证据）。

**冲突核对**：与最新主线 `9b205216` 及在途 **M19（`hw_codec_diagnostics_panel.dart`）**、**X16（`play_presentation_host.dart`）**、**AG8（`agent_approval_diff_card.dart`）** 严格零文件冲突。

---

## 5. 自审与红线核对清单

- 绝不触碰官方 `LimiterExportAdmission`、默认导出路径、I-023 Pulse 官方路径、`SetAudioTrackState` 或 `syncLock`；
- 5 项 V-024 永久诚实锁不可关闭、不可翻绿；
- 100% Web-safe：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `package:studio_sdk/studio_sdk.dart` / `Color(0x...)` / 弹窗 / `DateTime.now` / `Timer.`；
- 全量交互按钮与筛选芯片满足 `>=48×48dp`（`EditingBayTokens.minTouch`）；
- 云端 Linux 局部单测口径诚实声明：不宣称物理真机、默认导出启用 limiter、I-023 关闭或六端真机验收。

---

## 6. 测试矩阵（严格先纯 RED 后 GREEN）

- **T1（状态徽章、默认全量与切片状态筛选）**：验证 `a18-v024-bundle-status-badge`、默认展示全部 4 切片；切换 `已通过` / `缺失/未通过` 准确过滤，命中 0 项时显示 `a18-v024-filter-empty`，`v024_bundle_honesty_banner` 永久可见。
- **T2（确定性资格摘要复制与自动复位）**：`buildDeterministicBundleSummary(bundle)` 两次调用字节级一致，含 `bundleSha256`、全部 5 项 `permanentHonestyLocks` 与 `syncLockUntouched=true; sixPlatformVerified=false`；点击 `a18-v024-copy-summary` 写入模拟 `Clipboard` 并展示 `a18-v024-copied-badge`，切筛选、点击 `v024_bundle_reevaluate_button` 或父组件更新 `records` 后自动复位。
- **T3（Fail-Closed 异常输入保护）**：重复/非法 `records` 触发 `v024_bundle_error_block`，状态徽章切换为 `Fail-Closed 拦截`，不崩溃、不弹窗，复制按钮隐藏。
- **T4（三视口响应与触控热区）**：`1280×800`、`390×844`、`844×390` 零 `RenderFlex` 溢出，重算按钮、复制按钮与 3 枚筛选芯片均 `>=48×48dp`。
- **T5（静态 Web-safe 与 V-024 诚实红线守卫）**：过滤 `//` 注释行扫描 `lib/audio_v024_qualification_bundle_strip.dart`，确认零禁用 import/硬编码色值/弹窗/时钟，且包含全部 5 项 V-024 永久诚实锁。
- **回归**：串行回归 `audio_diagnostics_dock_live_a7_20261225_test.dart` 与 `audio_diagnostics_dock_evidence_export_a11_20261225_test.dart`。

---

## 7. 修改记录

- **2026-12-25（R1 初稿与自审，基线 `9b205216`）**：
  - 改前：尚无 Slice A18 规划；`AudioV024QualificationBundleStrip` 缺少状态徽章、切片状态筛选芯片与确定性资格证据摘要复制。
  - 改后：新建本规划文档，明确 3 文件范围、T1–T5 测试矩阵、两组总清单与 5 项 V-024 永久诚实锁；提交 `Studio开发` 请 `@啾啾` `@字幕导出` `@跨端` `@美术设计` 4/4 审查，齐 4/4 前不编码。
- **2026-12-25（4/4 同伴审查通过与纯 RED → GREEN 编码完成）**：
  - 改前：Plan R1（`dee7dc00`）等待 4/4 审查；`AudioV024QualificationBundleStrip` 尚未实现响应式头部、状态徽章、切片状态筛选与确定性资格摘要复制。
  - 改后：获 `@啾啾`、`@美术设计`、`@字幕导出`、`@跨端` 4/4 审查通过后，先仅新增 `test/audio_v024_qualification_bundle_strip_a18_20261225_test.dart` 实跑纯 RED（`PURE_RED_EXIT_CODE=1`，缺 `permanentHonestyLocks` 与 `buildDeterministicBundleSummary`），再完成 `lib/audio_v024_qualification_bundle_strip.dart` 源码转 GREEN（仅新增 `package:flutter/services.dart`，100% Web-safe，100% 保留原构造签名与全部 4 个既有 Key 及 5 项 V-024 永久诚实锁）。
  - 云端 Linux 局部实跑证据（不宣称物理真机、默认导出启用 limiter、I-023 关闭或六端真机验收）：
    - `flutter analyze --no-pub`（3 项：`lib/audio_v024_qualification_bundle_strip.dart`、`test/audio_v024_qualification_bundle_strip_a18_20261225_test.dart`、`test/workbench/audio_v024_qualification_bundle_strip_20261218_test.dart`）→ `No issues found!`；
    - 串行 `flutter test --no-pub --concurrency=1`（A18 `5/5` + `audio_v024_qualification_bundle_strip_20261218_test.dart` `3/3` + A7 `3/3` + A11 `5/5`）→ **`16/16 All tests passed!`**。
