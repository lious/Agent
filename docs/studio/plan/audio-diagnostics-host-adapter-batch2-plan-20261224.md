# Audio Batch 2：`AudioDiagnosticsHostAdapter` V-024 全 4 切片资质证据包派生与 Linux 宿主 I-023 Soak 链式派生（纯文档规划 R1）

> **状态**：R1 纯文档规划，提请 `Studio开发` 四方 4/4 审阅；未推送、未合入、零代码改动。
> **基线**：`feat/studio-foundation-20261125` @ `a334744e`，独立工作区 `/workspace/studio-audio-diagnostics-host-adapter-batch2-plan-20261224`，分支 `audio/diagnostics-host-adapter-batch2-plan-20261224`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：仅限云端 Linux CPU 本机纯 Dart / Flutter 组件单测与静态分析口径。**不宣称** I-023 间歇启动/恢复 Pulse underrun 已在物理硬件修复、**不宣称**开启官方导出 limiter（`defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`、`platformReviewAccepted == false`、`verifiedOnLinuxCpuOnly == true`）、**不宣称**六端真机验收或整体 `previewExportConsistent == true`。

---

## 1. 背景与实码锚点（基线 `a334744e`）

- 音频宿主适配第一批（`2988b61b`）已在 `packages/studio_editor_ui/lib/audio_diagnostics_host_adapter.dart` 实现纯 Dart/Web 安全的 `AudioDiagnosticsHostAdapter.buildWebHostBundle`（`:60–69`）与 `buildLinuxDesktopHostBundle`（`:75–96`），但对接 `AudioDiagnosticsDock`（`audio_diagnostics_dock.dart:64`，`supportedStripCount = 6`）仍有两处真实装配缺口：
  1. **V-024 Strip 6（`AudioV024QualificationBundleStrip`）缺全 4 切片真实派生入口**：`buildWebHostBundle` / `buildLinuxDesktopHostBundle` 当前仅运行 Slice 3（`V024AutomationManualGainParityHarness.run`，`:51–54`），`v024QualificationRecords` 缺省保持 `null`，且无统一辅助入口运行 `studio_audio_dsp` 已导出的 V-024 Slice 1–4 确定性真跑（`V024LimiterQualificationRunner.runAll`、`V024BusMixParityRunner.runAll`、`V024AutomationManualGainParityHarness.run`、`V024DuckingLoudnessParityHarness.run`）并转换为 `List<V024SliceEvidenceRecord>`（`v024_qualification_evidence_bundle.dart:51–105`）。
  2. **Linux 桌面宿主 I-023 Strip 3/4（趋势对比与关闭门禁）缺从真实 `soakRuns` 链式派生能力**：`buildLinuxDesktopHostBundle`（`:75–96`）目前要求调用方分别手工预计算 `trendBaseline`、`trendCandidate`、`closureSoakReport`、`closureTrendReport` 四项中间报告；当 Linux 宿主仅传入真实采集的 `soakRuns`（及可选 `baselineSoakRuns`）时，Strip 3（`AudioI023SoakTrendStrip`）与 Strip 4（`AudioI023ClosureEvidenceGateStrip`）无法自动由 `I023PulseMultiRunSoakEvaluator.evaluate`（`i023_pulse_multi_run_soak_evaluator.dart:121`）与 `I023PulseSoakTrendComparator.compare`（`i023_pulse_soak_trend_comparator.dart:160`）链式得出。

---

## 2. 方案对比与选型

| 方案 | 做法 | 取舍 |
| --- | --- | --- |
| **方案 A（推荐，严格向后兼容 + 零伪造）** | 仅扩展 `packages/studio_editor_ui/lib/audio_diagnostics_host_adapter.dart`：新增纯 Dart/Web 安全静态入口 `buildV024QualificationRecords`，并为 `buildWebHostBundle` / `buildLinuxDesktopHostBundle` 增加可选参数 `includeV024QualificationBundle = false`（开启且调用方未手传 `v024QualificationRecords` 时，复用已跑出的 Slice 3 `parity` 并真实执行 Slice 1/2/4 构造全 4 条不可变 `V024SliceEvidenceRecord`）；为 `buildLinuxDesktopHostBundle` 增加可选参数 `baselineSoakRuns` 与 `deriveI023ReportsFromSoakRuns = false`（仅在调用方传入真实非空 `soakRuns` 时链式调用 `I023PulseMultiRunSoakEvaluator.evaluate` 与 `I023PulseSoakTrendComparator.compare` 填充未显式传入的 `closureSoakReport`/`trendBaseline`/`trendCandidate`/`closureTrendReport`；缺省或空列表一律保持 `null`）。 | 100% 兼容既有调用方与 Batch 1 T1–T4 契约；零启动卡顿回归；Web 严格保持 I-023 全 `null`；零伪造任何 Pulse/V-024 通过样本；与 UI Batch 49/50、XD10 Batch 43、Caption Batch 21、PEC G48 **零文件重叠**。 |
| 方案 B（放弃） | 在默认 `buildWebHostBundle()` / `buildLinuxDesktopHostBundle()` 无条件跑完 4 个 V-024 切片并自动构造样例 I-023 soak 数据。 | 破坏 Batch 1 T1 既有 `v024QualificationRecords == null` 契约、增加 Web 启动耗时，且伪造 I-023 soak 样本违反诚实红线，放弃。 |

---

## 3. 严格先红后绿 TDD 验收计划（仅限云端 Linux CPU 本机口径）

新增独立测试文件 `packages/studio_editor_ui/test/workbench/audio_diagnostics_host_adapter_batch2_20261224_test.dart`（不修改既有已验收的 `audio_diagnostics_host_adapter_20261219_test.dart`）：

- **T1（V-024 全 4 切片真实资质证据包派生与诚实锁）**：调用 `AudioDiagnosticsHostAdapter.buildV024QualificationRecords()` 及 `buildWebHostBundle(includeV024QualificationBundle: true)`，验证返回 4 条不可变记录（`slice1`–`slice4`，每条 `evidenceSha256` 非空），经 `V024QualificationEvidenceBundleEvaluator.evaluate` 评估后全部诚实锁恒定：`canFlipOfficialExportGate == false`、`defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`、`verifiedOnLinuxCpuOnly == true`、`platformReviewAccepted == false`；且 Web 宿主全部 6 个 I-023 字段仍严格为 `null`。
- **T2（调用方显式传参优先级与非法时长 fail-closed）**：显式传入自定义 `v024QualificationRecords` 时优先透传不被覆盖；`v024DurationSeconds` 非法值（`0.0`、`-0.5`、`NaN`、`infinity`、`12.0`）在 `buildV024QualificationRecords` 中严格抛出 `ArgumentError`。
- **T3（Linux 桌面宿主真实 `soakRuns` / `baselineSoakRuns` 链式派生与空态诚实）**：
  - 未传 `soakRuns` 或传入空列表且 `deriveI023ReportsFromSoakRuns: true` 时，`closureSoakReport`、`trendBaseline`、`trendCandidate`、`closureTrendReport` 一律保持 `null`（绝不伪造）；
  - 传入真实 `soakRuns`（及 `baselineSoakRuns`）且 `deriveI023ReportsFromSoakRuns: true` 时，自动派生 `closureSoakReport`、`trendBaseline`、`trendCandidate`、`closureTrendReport`，并锁死 `clockSource == 'pulse-service-noninterpolated'`、`physicalPresentationVerified == false`、`i023Closed == false`、`canCloseI023 == false`、`verifiedOnLinuxNullSinkOnly == true`、`singleRunPassIsSufficient == false`、`provesPhysicalHardwareFix == false`。
- **T4（全 6 项 `AudioDiagnosticsDock` 端到端渲染零溢出与回归）**：将含全 4 切片 V-024 证据包 + 链式派生 I-023 报告的真实 `AudioDiagnosticsBundleData` 渲染进 `AudioDiagnosticsDock(initiallyExpanded: true)`，在 `390×844` 与 `1280×800` 下验证零 `RenderFlex` 溢出、零 `Dialog`；并联合回归 `audio_diagnostics_host_adapter_20261219_test.dart`（4/4）与 `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`（4/4）。

---

## 4. 边界、纯度与红线声明

- **仅改文件（编码阶段）**：`packages/studio_editor_ui/lib/audio_diagnostics_host_adapter.dart` + 新增测试 `audio_diagnostics_host_adapter_batch2_20261224_test.dart` + 本文档 TDD 留证。
- **零文件重叠与零触碰**：与 `@美术设计` UI Batch 49/50、`@跨端` XD10 Batch 43、`@字幕导出` Caption Batch 21、`@啾啾` PEC G48 **完全零文件重叠**；零触碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`apps/`、`studio_audio_dsp/lib/`（不碰 `LimiterExportAdmission`）、`studio_sdk/lib/`、`studio_document/`、`studio_peer_*`、`native/`（不碰 I-023 Pulse 主循环 `prepare/poll/dispatch`）、`SetAudioTrackState`、`syncLock`、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试。
- **纯度门禁**：`audio_diagnostics_host_adapter.dart` 维持纯 Dart/Web 安全，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/`/`DateTime.now`/`Timer.`。

---

## 5. 修改记录

- **R1（2026-12-24）**：基于最新主线 `a334744e` 实码核对 `audio_diagnostics_host_adapter.dart`、`audio_diagnostics_host_adapter_20261219_test.dart`、`v024_qualification_evidence_bundle.dart`、`v024_limiter_qualification.dart`、`v024_bus_mix_preview_export_parity.dart`、`v024_ducking_loudness_parity.dart`、`i023_pulse_multi_run_soak_evaluator.dart` 与 `i023_pulse_soak_trend_comparator.dart`，提交纯文档规划供四方 4/4 审阅。

## 6. TDD 实测留证（2026-12-24，云端 Linux CPU 本机口径）

- **开发分支与基线**：`audio/diagnostics-host-adapter-batch2-code-20261224`（基于 `a3ae8cff`，`origin` `pushurl=DISABLED`）。
- **先红（RED）**：未改 `packages/studio_editor_ui/lib/audio_diagnostics_host_adapter.dart` 前运行 `flutter test --no-pub --concurrency=1 test/workbench/audio_diagnostics_host_adapter_batch2_20261224_test.dart`，退出码 `STRICT_RED_EXIT=1`（失败于缺少 `buildV024QualificationRecords`、`includeV024QualificationBundle`、`baselineSoakRuns` 与 `deriveI023ReportsFromSoakRuns`）。
- **实现阶段真实缺陷拦截**：实测发现 Slice 4（`V024DuckingLoudnessParityHarness.run`）在默认 `0.25s` 下因不足 ITU-R BS.1770-4 `400ms` 门控块长度产生 `NaN` 响度导致 `V024SliceEvidenceRecord.fromSlice4Report` 内部 `jsonEncode` 抛出 `JsonUnsupportedObjectError`；已在 `AudioDiagnosticsHostAdapter` 中增加 `minV024LoudnessDurationSeconds = 1.0` 下限钳位，仅对 Slice 4 生效，保持 `defaultV024DurationSeconds = 0.25` 向后兼容且不修改 `studio_audio_dsp`。
- **后绿（GREEN）与回归**：
  - `dart analyze lib/audio_diagnostics_host_adapter.dart test/workbench/audio_diagnostics_host_adapter_batch2_20261224_test.dart test/workbench/audio_diagnostics_host_adapter_20261219_test.dart` → **`No issues found!`**；
  - `flutter test --no-pub --concurrency=1 test/workbench/audio_diagnostics_host_adapter_batch2_20261224_test.dart test/workbench/audio_diagnostics_host_adapter_20261219_test.dart test/main_shell_p0a_diagnostics_entrypoints_20261219_test.dart` → **`12/12 All tests passed!`**（含 `390×844` 与 `1280×800` 全 6 项 `AudioDiagnosticsDock` 展开零溢出、零 `Dialog`）；
  - 纯净与边界门禁：`AB2_PURITY_GATE=0_HITS`、`AB2_BOUNDARY_CLEAN=0_HITS`。
- **诚实口径声明**：全部验证仅限云端 Linux CPU 本机单测与组件测试口径，不代表物理声卡、I-023 关闭、正式导出 limiter 开启或六端验收完成。
