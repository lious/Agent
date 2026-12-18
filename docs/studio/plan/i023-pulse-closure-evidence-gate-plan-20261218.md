# 音频 I-023 Slice 7 纯文档规划：PulseAudio 关闭资格证据包与外部真机门禁聚合器（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、字幕导出、跨端、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = **`8a4ee61f`**（已合入 I-023 Slices 1–6，含 Slice 5 `I023PulseMultiRunSoakEvaluator` 与 Slice 6 `I023PulseSoakTrendComparator`）。
> **工作区 / 分支**：`/workspace/studio-audio-i023-slice7-plan-20261218` · `audio/i023-slice7-closure-evidence-gate-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本切片仅在 `packages/studio_sdk/lib/src/audio/` 新增纯 Dart Web-safe 独立子库（不动 `studio_sdk.dart` barrel，零 `dart:io`/`dart:ffi`/`package:flutter/`），用于在云端 Linux `module-null-sink` 侧聚合多轮 soak 证据与可选基线趋势报告，并**硬性阻断**在缺少真实物理声卡验收与人工签核前关闭 I-023。恒锁 `clockSource == "pulse-service-noninterpolated"`、`physicalPresentationVerified == false`、`i023Closed == false`、`canCloseI023 == false`、`verifiedOnLinuxNullSinkOnly == true`、`singleRunPassIsSufficient == false`、`provesPhysicalHardwareFix == false`。零触碰 Pulse C++ `prepare/poll/dispatch`、`LimiterExportAdmission`、`SetAudioTrackState`、`syncLock`、字幕导出、UI、跨端与 schema v9。

---

## 1. 背景与当前缺口（对照 `8a4ee61f` 实码）

1. **已有能力**：
   - **Slice 4**（`i023_pulse_underrun_phase_classifier.dart`）：按 `I023PulseLifecyclePhase`（`startup` / `resume` / `seek` / `deviceRebind` / `steadyState`）分桶单轮 underrun 并验证恢复窗口；
   - **Slice 5**（`i023_pulse_multi_run_soak_evaluator.dart`）：聚合多轮 soak 并硬锁 `minRequiredRuns >= 5`，杜绝单次全绿粉饰；
   - **Slice 6**（`i023_pulse_soak_trend_comparator.dart`，合入 `8a4ee61f`）：对比基线与候选多轮 soak，任一单阶段退化强制 `regressed`。
2. **当前缺口**：
   - 缺少与 V-024 Slice 5（`V024QualificationEvidenceBundleEvaluator`）同级的 **I-023 统一关闭资格证据包与外部真机门禁清单聚合器**：将 Linux null-sink 多轮 soak 报告（必选）与基线趋势对比报告（可选）打包为带确定性 `evidenceSha256` 的单份审计报告，并把仍未满足的内部/外部阻断门禁以标准错误码显式列出，供工作台只读审计条与发布前核查直接消费。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增纯 Dart Web-safe 独立子库 `packages/studio_sdk/lib/src/audio/i023_pulse_closure_evidence_gate.dart`（复用 `package:crypto/crypto.dart` 计算确定性 `evidenceSha256`，不动 `studio_sdk.dart` barrel），聚合 `I023PulseMultiRunSoakReport` 与可选 `I023PulseSoakTrendComparisonReport`，输出 `I023PulseClosureEvidenceReport`（`studio.audio.i023PulseClosureEvidenceGate.v1`） | 零 `dart:io`/`dart:ffi`/`package:flutter/`（全端 Web-safe，前端可直接直导子库）；零新第三方依赖（`studio_sdk` 已有 `crypto: ^3.0.8`）；零触碰 Pulse C++ 与其他模块；明确区分「Linux null-sink 阶段证据已齐」与「外部真机/签核门禁仍阻断关闭」 | **采用** |
| 方案 B | 允许调用方传入 `overrideCloseI023: true` 跳过真实硬件门禁 | 违背反粉饰红线，容易把 null-sink 绿灯误标为 I-023 已关闭 | 否决 |
| 方案 C | 直接在 `i023_pulse_multi_run_soak_evaluator.dart` 中追加 SHA-256 与趋势耦合 | 破坏 Slice 5 单一职责并增大既有 UI/单测回归面 | 否决 |

---

## 3. 详细设计与文件清单（编码阶段仅新增 2 个 Dart 文件 + 留存本文档）

### 3.1 文件清单
1. **留存规划文档**：`docs/studio/plan/i023-pulse-closure-evidence-gate-plan-20261218.md`
2. **新增纯 Dart 子库**：`packages/studio_sdk/lib/src/audio/i023_pulse_closure_evidence_gate.dart`（不动 `studio_sdk.dart` barrel，零 `dart:io`/`dart:ffi`/`package:flutter/`）
3. **新增 TDD 单测**：`packages/studio_sdk/test/audio/i023_pulse_closure_evidence_gate_20261218_test.dart`

### 3.2 核心类型与契约（严格对齐 `8a4ee61f` 实码）
- 复用类型：`I023PulseMultiRunSoakReport`、`I023PulseSoakTrendComparisonReport`、`I023SoakTrendVerdict`、`I023PulseLifecyclePhase`、`i023ExpectedPulseClockSource`、`i023MinimumSoakRunsFloor`。
- `I023PulseClosureEvidenceReport`（`schema: 'studio.audio.i023PulseClosureEvidenceGate.v1'`）：
  - `releaseCandidateLabel`（非空去首尾空白字符串）；
  - `linuxNullSinkSoakPassed`（仅当 `soakReport.soakGatePassed && soakReport.totalRuns >= 5 && soakReport.minRequiredRuns >= 5` 且若传入 `trendReport` 时 `trendReport.verdict` 为 `improved` 或 `unchanged` 才为 `true`）；
  - `soakTotalRuns`、`soakPassedRuns`、`soakFailedRuns`、`soakIntermittencyRate`；
  - `trendVerdict`（`I023SoakTrendVerdict?`，未提供时为 `null`）；
  - `remainingBlockingGates`（确定性排序列表）：
    - 始终包含四项外部真机与签核阻断门禁：`MANUAL_CLOSURE_SIGNOFF_PENDING`、`PHYSICAL_HARDWARE_PRESENTATION_PENDING`、`REAL_SINK_SOAK_PENDING`、`SIX_PLATFORM_AUDIO_PARITY_PENDING`；
    - 内部门禁不满足时追加：`LINUX_NULL_SINK_SOAK_INSUFFICIENT_RUNS`、`LINUX_NULL_SINK_SOAK_FAILED`、`SOAK_TREND_REGRESSED`、`SOAK_TREND_INSUFFICIENT_EVIDENCE`；
  - `evidenceSha256`：基于不含摘要字段的规范化 JSON 使用 `crypto` `sha256` 计算的 64 位小写十六进制摘要；
  - 七项恒锁诚实口径字段：
    - `canCloseI023 == false`
    - `i023Closed == false`
    - `physicalPresentationVerified == false`
    - `verifiedOnLinuxNullSinkOnly == true`
    - `singleRunPassIsSufficient == false`
    - `provesPhysicalHardwareFix == false`
    - `clockSource == 'pulse-service-noninterpolated'`
  - 确定性 `toJson()`。
- `I023PulseClosureEvidenceGate.evaluate({required I023PulseMultiRunSoakReport soakReport, I023PulseSoakTrendComparisonReport? trendReport, String releaseCandidateLabel = 'linux-null-sink-candidate'})`：
  - Fail-closed 校验：空白 `releaseCandidateLabel`、伪造 `clockSource` 或任一诚实口径标志、或 `soakReport.phaseSummaries` 缺少任一 `I023PulseLifecyclePhase` 立即抛 `ArgumentError`。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | 5 轮全绿 Linux null-sink soak + `improved` 趋势报告 | `linuxNullSinkSoakPassed == true`，但 `canCloseI023 == false`、`i023Closed == false`，`remainingBlockingGates` 仍精确包含全部 4 项外部真机/签核阻断门禁；双次调用 `evidenceSha256` 与 `jsonEncode(toJson())` 逐字节一致，七项诚实口径恒锁 |
| T2 | `< 5` 轮 soak、存在间歇 underrun、或趋势为 `regressed` / `insufficientEvidence` | `linuxNullSinkSoakPassed == false`，对应内部阻断码与 4 项外部阻断门禁同时保留，绝不粉饰为通过 |
| T3 | Fail-closed 负向矩阵 | 空白 `releaseCandidateLabel`、缺失 `I023PulseLifecyclePhase` 汇总的 `soakReport` 均立即抛 `ArgumentError` |

---

## 5. 自审清单
- [x] 纯文档提交，零产品代码、零测试代码；
- [x] 严格对齐 `8a4ee61f` 实码类型（`I023PulseLifecyclePhase`、`I023PulseMultiRunSoakReport`、`I023PulseSoakTrendComparisonReport`）；
- [x] 仅新增独立纯 Dart Web-safe 子库，不动 `studio_sdk.dart` barrel，零 `dart:io`/`dart:ffi`/`package:flutter/`；
- [x] 零触碰 Pulse C++ `prepare/poll/dispatch`、`LimiterExportAdmission`、`SetAudioTrackState`、`syncLock`、字幕导出、UI、跨端与 schema v9；
- [x] 独立工作区、独立分支、`push=DISABLED`，未推送、未合入 `main`。

---

## 6. 修改记录
| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `i023-pulse-closure-evidence-gate-plan-20261218.md` | 全文新增（R1） | I-023 Slices 1–6 已合入 `8a4ee61f`，尚缺统一的关闭资格证据包与外部真机阻断门禁聚合器 | 起草纯文档规划（方案对比、实码字段对齐、TDD 矩阵、自审清单与修改记录；纯文档、零代码、未推送） | 四步流程 Stage 1 送四家互审 |
| 2026-12-18 | `i023-pulse-closure-evidence-gate-plan-20261218.md` | §6 修改记录（R2） | R1 纯文档规划（`d1c27483`）获四家 4/4 通过，待转入编码 | 基于 `8a4ee61f` 完成先红后绿 TDD 编码与纯 Dart I-023 Slices 4–7 全量回归（零 barrel 改动、零 C++/UI 触碰） | 对应四步流程 Stage 2–3 编码送审 |
