# 音频 I-023 Slice 5 纯文档规划：多轮启动/恢复 Pulse Underrun 间歇性聚合与浸泡门禁评估器（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、字幕导出、跨端、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = `3c157b67`（已含 I-023 Slices 1–4 实码 `i023_pulse_telemetry_summary.dart` 与 `i023_pulse_underrun_phase_classifier.dart`）。
> **工作区 / 分支**：`/workspace/studio-audio-i023-slice5-plan-20261218` · `audio/i023-slice5-multi-run-soak-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本批仅在 `packages/studio_sdk/lib/src/audio/` 纯 Dart 层提供多轮运行结果的间歇性统计与浸泡门禁评估，编码阶段仅在云端 Linux 本地纯 Dart 测试；**明确拒绝「单次全绿即视为间歇启动/恢复 underrun 已修好」的粉饰口径，恒守 `clockSource == "pulse-service-noninterpolated"`、`physicalPresentationVerified == false`、`i023Closed == false`、`verifiedOnLinuxNullSinkOnly == true`、`singleRunPassIsSufficient == false`，绝不宣称 I-023 已关闭或真机物理声卡/六端已验收**。

---

## 1. 背景与当前缺口（对照 `3c157b67` 实码）

1. **已有能力**：
   - `i023_pulse_telemetry_summary.dart`（Slices 1–3）提供单次运行遥测聚合；
   - `i023_pulse_underrun_phase_classifier.dart`（Slice 4）提供单次运行内五阶段（`startup`/`resume`/`seek`/`deviceRebind`/`steadyState`）分桶与伪造 `clockSource` fail-closed 拦截。
2. **当前缺口**：
   - I-023 的核心风险在于**间歇性启动/恢复 underrun**——单次运行全绿并不能证明问题已修好，也无法量化多次重复启停下的间歇复现率（intermittency rate）、最坏突发窗口、以及究竟是 `startup`、`resume`、`seek` 还是 `deviceRebind` 阶段在偶发抖动。
   - 缺少一个独立的纯 Dart 多轮浸泡评估器，把 N 轮（硬性下限 `minRequiredRuns >= 5`）独立运行记录交给 `I023PulseUnderrunPhaseClassifier.evaluate` 逐轮归类，并按 fail-closed 规则产出确定性的多轮浸泡门禁报告（`studio.audio.i023MultiRunSoak.v1`）。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增独立纯 Dart 子库 `packages/studio_sdk/lib/src/audio/i023_pulse_multi_run_soak_evaluator.dart`（+ `studio_sdk.dart` 1 行导出），组合调用既有 `I023PulseUnderrunPhaseClassifier.evaluate` 逐轮评估并汇总多轮间歇率、按阶段受影响轮次与最坏突发 | 零 `dart:io`/`dart:ffi`/`package:flutter/`（可被 UI/Web 直接按子库路径导入，保持 Web-safe）；零改动既有 Pulse 主循环（`pa_mainloop_prepare(loop, 2000)/poll/dispatch`）、`AUDIO_QUEUE_LIMIT`、`SetAudioTrackState` 与 `syncLock`；硬性强制 `minRequiredRuns >= 5`，彻底阻断「1 轮全绿即放行」 | **采用** |
| 方案 B | 直接修改 `i023_pulse_underrun_phase_classifier.dart` 增加多轮状态字段 | 混淆单轮分类器与多轮浸泡门禁职责，影响 UI Batch 9 对 Slice 4 的既有字段契约 | 否决 |
| 方案 C | 在 native C++ Pulse 测试夹具中用 `sleep` 轮询实现多轮统计 | 违反「不用无条件 sleep 绕过官方 prepare/poll/dispatch」红线且无法供纯 Dart/Web 诊断面板复用 | 否决 |

---

## 3. 详细设计与文件清单（编码阶段仅改 3 文件）

### 3.1 文件清单
1. **新增**：`packages/studio_sdk/lib/src/audio/i023_pulse_multi_run_soak_evaluator.dart`（纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`，Web-safe）
2. **更新**：`packages/studio_sdk/lib/studio_sdk.dart`（新增 1 行 `export 'src/audio/i023_pulse_multi_run_soak_evaluator.dart';`）
3. **新增**：`packages/studio_sdk/test/i023_pulse_multi_run_soak_evaluator_20261218_test.dart`

### 3.2 核心类型与契约
- `I023PulseSoakRunInput`：`runId`（非空唯一）、`samples`（`List<I023PulsePhaseSample>`）。
- `I023PulsePhaseSoakSummary`：每个 `I023PulseLifecyclePhase` 的 `affectedRunCount`、`affectedRunIds`（确定性排序）、`totalUnderruns`、`maxSingleRunUnderruns`。
- `I023PulseMultiRunSoakReport`（`schema: 'studio.audio.i023MultiRunSoak.v1'`）：
  - `totalRuns`、`minRequiredRuns`（硬性下限 `>= 5`）、`passedRuns`、`failedRuns`、`intermittencyRate`（`failedRuns / totalRuns`）；
  - `soakGatePassed`（仅当 `totalRuns >= minRequiredRuns` 且 `failedRuns == 0` 且无伪造 `clockSource` / 非法样本时为 `true`）；
  - `failureReasons`（确定性排序：`INSUFFICIENT_SOAK_RUNS`、`INTERMITTENT_UNDERRUN_DETECTED:<phase>`、`INVALID_RUN_TELEMETRY:<runId>` 等）；
  - `phaseSummaries`（覆盖全部 5 个阶段）；
  - 固定诚实口径字段：`clockSource == 'pulse-service-noninterpolated'`、`physicalPresentationVerified == false`、`i023Closed == false`、`verifiedOnLinuxNullSinkOnly == true`、`singleRunPassIsSufficient == false`；
  - 确定性 `toJson()`。
- `I023PulseMultiRunSoakEvaluator.evaluate(List<I023PulseSoakRunInput> runs, {int minRequiredRuns = 5})`：
  - `minRequiredRuns < 5` 或存在空/重复 `runId` 时 fail-closed 抛 `ArgumentError`；
  - 逐轮调用 `I023PulseUnderrunPhaseClassifier.evaluate`，捕获并记录任何单轮伪造 `clockSource` 或非法负值样本为失败轮次（绝不静默跳过）。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | 单轮或少于 5 轮全绿必须判失败（反粉饰门禁） | 1 轮或 4 轮全零 underrun 仍返回 `soakGatePassed == false`、`failureReasons` 含 `INSUFFICIENT_SOAK_RUNS`、`singleRunPassIsSufficient == false`；5 轮全绿返回 `soakGatePassed == true`，但 `i023Closed == false`、`physicalPresentationVerified == false`、`verifiedOnLinuxNullSinkOnly == true` 恒成立 |
| T2 | 5 轮中仅第 4 轮 `startup`/`resume` 偶发 underrun 的间歇捕获与确定性 `toJson()` | `totalRuns == 5`、`passedRuns == 4`、`failedRuns == 1`、`intermittencyRate == 0.2`、`soakGatePassed == false`、`phaseSummaries` 准确标注受影响轮次与最大单轮突发；双次 `jsonEncode(report.toJson())` 字节完全一致 |
| T3 | Fail-closed 负向矩阵 | `minRequiredRuns < 5`、空 `runId`、重复 `runId` 均抛 `ArgumentError`；任一轮含伪造 `clockSource` 导致 `soakGatePassed == false` 且 `failedRuns` 准确递增，绝不跳过 |

验证命令（编码阶段执行）：
- `rg -n "dart:io|dart:ffi|package:flutter/" packages/studio_sdk/lib/src/audio/i023_pulse_multi_run_soak_evaluator.dart`（0 命中）
- `dart analyze` 涉及 3 文件（0 issues）
- `dart test packages/studio_sdk/test/i023_pulse_multi_run_soak_evaluator_20261218_test.dart packages/studio_sdk/test/i023_pulse_underrun_phase_classifier_20261218_test.dart`

---

## 5. 红线与边界
- **严守官方 Pulse 路径**：不改 `pa_mainloop_prepare(loop, 2000)/poll/dispatch`、不加无条件 `sleep`、不改 `AUDIO_QUEUE_LIMIT`、`SetAudioTrackState`、`syncLock`、`LimiterExportAdmission`。
- **零跨线改动**：不触碰 `packages/studio_audio_dsp/`（与 V-024 Slice 4 `cadf66c6` 零文件冲突）、`packages/studio_document/`、`packages/studio_editor_ui/`、`packages/studio_peer_*`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/` 与冻结测试。

---

## 6. 自审清单

| 检查项 | 结论 |
| --- | --- |
| 引用的既有 API 是否全部已在 `3c157b67` 实码核对？ | 是：`I023PulseUnderrunPhaseClassifier.evaluate`、`I023PulsePhaseSample`、`I023PulseLifecyclePhase` 均已核实。 |
| 是否纯 Dart、Web-safe（零 `dart:io`/`dart:ffi`/`package:flutter/`）？ | 是，可按独立子库路径直接导入。 |
| 是否与我方待审 V-024 Slice 4（`cadf66c6`）及全部队友分支零文件冲突？ | 是。 |
| 是否硬性阻断「1 轮全绿即宣告修好」并保持全部诚实口径字段关闭？ | 是。 |
| 本次提交是否零产品代码、零测试代码？ | 是，仅新增本文档。 |

---

## 7. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `i023-pulse-multi-run-soak-evaluator-plan-20261218.md` | 全文新增 | I-023 已有单轮分阶段分类器（Slice 4），缺少多轮重复启动/恢复的间歇率统计与硬性 `minRequiredRuns >= 5` 浸泡门禁 | 基于 `3c157b67` 起草纯 Dart `I023PulseMultiRunSoakEvaluator` 规划（`studio.audio.i023MultiRunSoak.v1`，3 文件、3 组 TDD 用例、反粉饰多轮门禁）；纯文档、零产品代码、未推送 | 推进 I-023 间歇启动/恢复 underrun 诚实验证闭环；四步流程 Stage 1 送四家互审 |
