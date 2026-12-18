# 音频 I-023 Slice 6 纯文档规划：多轮 Pulse Soak 基线/候选回归对比器 `I023PulseSoakTrendComparator`（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、字幕导出、跨端、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = `8e5910fe`（已合入 I-023 Slices 1–5 实码与 V-024 Slices 1–5 实码）。
> **工作区 / 分支**：`/workspace/studio-audio-i023-slice6-plan-20261218` · `audio/i023-slice6-soak-trend-comparator-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本批仅在 `packages/studio_sdk/lib/src/audio/` 纯 Dart Web-safe 子库层对比两次多轮 Pulse null-sink soak 报告（`baseline` vs `candidate`）的五阶段 underrun 变化趋势；**官方 Pulse 路径仍严格为 `pa_mainloop_prepare(loop, 2000)/poll/dispatch`（不改 C++、绝不用非阻塞 `iterate` + 无条件 `sleep` 绕过），恒守 `clockSource == 'pulse-service-noninterpolated'`、`physicalPresentationVerified == false`、`i023Closed == false`、`verifiedOnLinuxNullSinkOnly == true`、`singleRunPassIsSufficient == false` 与 `provesPhysicalHardwareFix == false`，绝不宣称 I-023 已关闭或真机物理声卡已验收**。

---

## 1. 背景与当前缺口（对照 `8e5910fe` 实码）

1. **已有能力**：
   - Slice 3 (`i023_pulse_telemetry_summary.dart`)：单次 Pulse 遥测汇总与反粉饰诚实字段；
   - Slice 4 (`i023_pulse_underrun_phase_classifier.dart`)：按五阶段（`coldStart` / `seekResume` / `pauseResume` / `steadyPlayback` / `drain`）分类定位间歇 underrun；
   - Slice 5 (`i023_pulse_multi_run_soak_evaluator.dart`)：多轮（硬门禁 `minRequiredRuns >= 5`）间歇 underrun soak 评估与 `INSUFFICIENT_SOAK_RUNS` 反粉饰阻断。
2. **当前缺口**：
   - 当后续对音频预填充/恢复策略做参数微调或代码回归时，虽可分别跑出 `baseline` 与 `candidate` 两份 `I023PulseMultiRunSoakReport`，但缺少一个**纯 Dart、Web-safe、防掩盖退化的基线/候选五阶段回归对比器**：
     1. 若 `candidate` 在 `steadyPlayback` 少了 2 次 underrun，却在 `coldStart` 或 `seekResume` 多了 1 次 underrun，仅看总和会误判为「改善」；
     2. 若任意一侧不足 5 轮（`totalRuns < 5` 或 `minRequiredRuns < 5`），必须严格判 `insufficientEvidence`，杜绝拿单轮/少轮偶发全绿宣称改善；
     3. 需要确定性 `toJson()` 输出，供工作台只读诊断条与后续 CI 回归门禁直接消费。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增独立纯 Dart 子库 `packages/studio_sdk/lib/src/audio/i023_pulse_soak_trend_comparator.dart`（**不改** `studio_sdk.dart` barrel 与 Slices 3–5 既有文件），消费两份 `I023PulseMultiRunSoakReport` 并产出 `I023PulseSoakTrendComparisonReport`（`studio.audio.i023PulseSoakTrendComparison.v1`） | 零平台 I/O、FFI 或 Flutter 依赖（全端 Web-safe，`studio_editor_ui` 可直接子库导入）；零改动 Pulse C++ 与既有文件；与全部队友分支零文件冲突 | **采用** |
| 方案 B | 在 `i023_pulse_multi_run_soak_evaluator.dart` 内直接塞入双报告对比逻辑 | 混杂单批 soak 评估与跨批次回归对比职责，扩大回归面 | 否决 |
| 方案 C | 用 Shell/Python 脚本对比两份 JSON | 无法在 Web/Flutter 工作台与 Dart 编译期复用强类型 fail-closed 契约 | 否决 |

---

## 3. 详细设计与文件清单（编码阶段仅改 2 个代码/测试文件 + 留存本文档）

### 3.1 文件清单
1. **留存规划文档**：`docs/studio/plan/i023-pulse-soak-trend-comparator-plan-20261218.md`
2. **新增纯 Dart 子库**：`packages/studio_sdk/lib/src/audio/i023_pulse_soak_trend_comparator.dart`（**不改** `studio_sdk.dart` barrel，零平台 I/O/FFI/Flutter 导入）
3. **新增 TDD 单测**：`packages/studio_sdk/test/audio/i023_pulse_soak_trend_comparator_20261218_test.dart`

### 3.2 核心类型与契约
- `enum I023SoakTrendVerdict { improved, unchanged, regressed, insufficientEvidence }`
- `I023PhaseTrendDelta`：`phase`（`I023PulseUnderrunPhase`）、`baselineAffectedRunCount`、`candidateAffectedRunCount`、`deltaAffectedRunCount`、`baselineTotalUnderruns`、`candidateTotalUnderruns`、`deltaTotalUnderruns`、`baselineMaxSingleRunUnderruns`、`candidateMaxSingleRunUnderruns`、`deltaMaxSingleRunUnderruns`、`regressed`（任一 `delta > 0` 即为 `true`）。
- `I023PulseSoakTrendComparisonReport`（`schema: 'studio.audio.i023PulseSoakTrendComparison.v1'`）：
  - `baselineLabel`、`candidateLabel`、`baselineTotalRuns`、`candidateTotalRuns`、`baselineIntermittencyRate`、`candidateIntermittencyRate`、`deltaIntermittencyRate`；
  - `verdict`、`regressedPhases`（确定性排序）、`improvedPhases`（确定性排序）、`blockingReasons`（确定性排序，含 `BASELINE_INSUFFICIENT_RUNS` / `CANDIDATE_INSUFFICIENT_RUNS` / `PHASE_REGRESSION:<phase>`）；
  - `phaseDeltas`（固定覆盖全部 5 个 `I023PulseUnderrunPhase`）；
  - 六项硬编码诚实字段：`clockSource == 'pulse-service-noninterpolated'`、`physicalPresentationVerified == false`、`i023Closed == false`、`verifiedOnLinuxNullSinkOnly == true`、`singleRunPassIsSufficient == false`、`provesPhysicalHardwareFix == false`；
  - 确定性 `toJson()`。
- `I023PulseSoakTrendComparator.compare({required I023PulseMultiRunSoakReport baseline, required I023PulseMultiRunSoakReport candidate, String baselineLabel = 'baseline', String candidateLabel = 'candidate'})`：
  - **Fail-Closed 校验**：空白标签、或任一报告伪造 `clockSource != 'pulse-service-noninterpolated'` / `physicalPresentationVerified == true` / `i023Closed == true` / `singleRunPassIsSufficient == true` 时立即抛 `ArgumentError`；
  - **反粉饰判定优先级**：
    1. 任一侧 `totalRuns < 5` 或 `minRequiredRuns < 5` → `verdict = insufficientEvidence`（附 `BASELINE_INSUFFICIENT_RUNS` / `CANDIDATE_INSUFFICIENT_RUNS`）；
    2. 任一阶段出现退化（`deltaTotalUnderruns > 0 || deltaAffectedRunCount > 0 || deltaMaxSingleRunUnderruns > 0`）或 `candidateIntermittencyRate > baselineIntermittencyRate` → `verdict = regressed`（绝不用其他阶段的改善掩盖单阶段退化）；
    3. 零退化且至少一阶段改善或 `candidateIntermittencyRate < baselineIntermittencyRate` → `verdict = improved`；
    4. 其余 → `verdict = unchanged`。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | 5 轮以上真实改善与无变化对比 | `baseline` 存在间歇 `coldStart`/`seekResume` underrun、`candidate` 5 轮全清零时，`verdict == improved`、`regressedPhases` 为空、`improvedPhases` 精确列出改善阶段，但仍恒锁 `i023Closed == false` 与 `provesPhysicalHardwareFix == false`；双次 `jsonEncode(report.toJson())` 逐字节一致 |
| T2 | 防掩盖单阶段退化 & 少于 5 轮反粉饰阻断 | (a) `candidate` 总 underrun 减少但 `seekResume` 新增 1 次 underrun → 必须判 `regressed` 并记录 `PHASE_REGRESSION:seekResume`；(b) 任意一侧仅 3 轮全绿 → 必须判 `insufficientEvidence` 并记录 `CANDIDATE_INSUFFICIENT_RUNS` / `BASELINE_INSUFFICIENT_RUNS` |
| T3 | Fail-Closed 负向矩阵 | 空白标签、伪造 `clockSource`、伪造 `i023Closed == true` / `physicalPresentationVerified == true` / `singleRunPassIsSufficient == true` 均抛 `ArgumentError` |

---

## 5. 红线与自审清单

| 检查项 | 结论 |
| --- | --- |
| 是否纯 Dart、Web-safe（零平台 I/O、FFI、Flutter 导入）且不改 `studio_sdk.dart` barrel？ | 是。 |
| 是否零触碰 Pulse C++ `prepare/poll/dispatch`、`LimiterExportAdmission`、`SetAudioTrackState`、`syncLock`、字幕/UI/跨端与 schema v9？ | 是。 |
| 是否从结构上杜绝「少于 5 轮宣称改善」与「跨阶段净和掩盖单阶段退化」？ | 是。 |
| 本次提交是否仅 1 份纯文档、零产品代码、零测试代码、未推送？ | 是。 |

---

## 6. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `i023-pulse-soak-trend-comparator-plan-20261218.md` | 全文新增（R1） | I-023 Slice 5 已有单批多轮 soak 评估器，缺少基线/候选五阶段回归对比器与防单阶段退化掩盖门禁 | 基于 `8e5910fe` 起草纯 Dart `I023PulseSoakTrendComparator` 规划（`studio.audio.i023PulseSoakTrendComparison.v1`，T1–T3 TDD 矩阵，不动 barrel，纯文档、零产品代码、未推送） | 延续 I-023 反粉饰工程闭环；四步流程 Stage 1 送四家互审 |
| 2026-12-18 | `i023-pulse-soak-trend-comparator-plan-20261218.md` | §3.2 / §4 / §6 修改记录（R2） | 规划初稿中五阶段枚举示例写为 `I023PulseUnderrunPhase`（`coldStart`/`seekResume`/`pauseResume`/`steadyPlayback`/`drain`） | 采纳 @美术设计 审阅提示，编码严格对齐 `8e5910fe` 实码 `I023PulseLifecyclePhase`（`startup` / `resume` / `seek` / `deviceRebind` / `steadyState`），基于 `8e5910fe` 完成先红后绿 TDD 编码与全量 `i023_pulse_*` 回归 | 对应 @美术设计 R1 实码枚举对齐提示 |
