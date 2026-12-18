# Studio P0 UI Batch 14 纯文档规划：I-023 关闭证据门禁只读审计条 & XD10 失败分片重试编排条（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`，**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入**）。待 `Studio开发` 群四位队友（啾啾、字幕导出、音频、跨端）互审 4/4 通过后再基于届时最新主线按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = **`af4886cb`**（已合入音频 I-023 Slice 7 `63344a8a` 与跨端 Batch 16 `af4886cb`）。
> **工作区 / 分支**：`/workspace/studio-art-ui-batch14-plan-20261218` · `art/ui-batch14-i023-closure-and-retry-orchestrator-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **唯一编码范围**：`packages/studio_editor_ui/`（纯 Flutter/Dart，使用 `package:material_ui/material_ui.dart`，零平台 I/O、零 FFI，与 Batch 13 及全体队友分支零冲突）。
> **诚实口径**：本批仅在云端 Linux 本地通过 `dart analyze` + `flutter test --no-pub` 验证 UI 接线，**绝不宣称六端真机验收或 I-023 已关闭（恒锁七项 I-023 诚实口径与 4 项外部真机/签核阻断门禁），绝不提供重试或绕过直接 RTC 的开关（恒锁 `directRtcAvailable == false` 与 `verifiedOnLinuxOnly == true`），不触碰任何音频/跨端/字幕导出底层或 schema v9**。

---

## 1. 目标与选型对比

将主线 `af4886cb` 新合入的两项纯 Dart 核心能力接入高对比深色工作台行内条（零弹窗、全触控目标 `>=48×48dp`）：

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 在 `packages/studio_editor_ui/lib/` 新增两个独立纯 Flutter/Dart 行内组件：`audio_i023_closure_evidence_gate_strip.dart`（直导 `package:studio_sdk/src/audio/i023_pulse_closure_evidence_gate.dart` 等纯 Dart 子库，不导 `studio_sdk.dart` barrel）与 `cross_device_chunk_retry_orchestrator_strip.dart`（直导 `package:studio_peer_ui/compute_chunk_retry_orchestrator.dart` 等纯 Dart 子库） | 全端 Web-safe、零跨线改动、与 Batch 13（`458ca028`）及全部队友分支零冲突，严格锁定不可关闭诚实口径条与 fail-closed 行内拦截 | **采用** |
| 方案 B | 在 UI 侧允许手动勾选跳过外部签核门禁或强行开启直接 RTC | 违反反粉饰与关闭项红线 | 否决 |

---

## 2. 详细设计与实码字段对齐（对照 `af4886cb`）

### Slice 1：I-023 关闭证据门禁只读审计条（`audio_i023_closure_evidence_gate_strip.dart`）
- **直导纯 Dart 子库**（`// ignore_for_file: implementation_imports`）：`package:studio_sdk/src/audio/i023_pulse_closure_evidence_gate.dart`、`i023_pulse_multi_run_soak_evaluator.dart`、`i023_pulse_soak_trend_comparator.dart`、`i023_pulse_underrun_phase_classifier.dart`。
- **精确对齐类型与字段**：
  - `i023ExternalClosureBlockingGates`（4 项不可清除外部阻断门禁）、`I023PulseClosureEvidenceGate.evaluate(soakReport: ..., trendReport: ..., releaseCandidateLabel: ...)`、`I023PulseClosureEvidenceReport`（`schema = 'studio.audio.i023PulseClosureEvidenceGate.v1'`、`releaseCandidateLabel`、`linuxNullSinkSoakPassed`、`soakTotalRuns`、`soakPassedRuns`、`soakFailedRuns`、`soakIntermittencyRate`、`trendVerdict`、`remainingBlockingGates`、`evidenceSha256`）及 7 项恒锁诚实字段（`canCloseI023: false`、`i023Closed: false`、`physicalPresentationVerified: false`、`verifiedOnLinuxNullSinkOnly: true`、`singleRunPassIsSufficient: false`、`provesPhysicalHardwareFix: false`、`clockSource: 'pulse-service-noninterpolated'`）。
- **交互与信息层级（行内、零弹窗、纯只读、`>=48×48dp`）**：
  - 顶部固定不可关闭七项诚实口径条；
  - 证据密封卡（`releaseCandidateLabel`、`linuxNullSinkSoakPassed`、`soakPassedRuns / soakTotalRuns`、`trendVerdict`、确定性 `evidenceSha256`）+ 4 项及更多 `remainingBlockingGates` 显式阻断徽章列表 + 「重新校验关闭证据」按钮（`>=48×48dp`）；
  - Fail-closed 异常捕获卡：当输入空白 `releaseCandidateLabel` 或不完整 `phaseSummaries` 触发 `ArgumentError` 时行内阻断展示；纯只读（零 `Switch`/`Checkbox`/`Slider`）。

### Slice 2：XD10 失败分片重试与故障节点避让编排条（`cross_device_chunk_retry_orchestrator_strip.dart`）
- **直导纯 Dart 子库**：`package:studio_peer_ui/compute_chunk_retry_orchestrator.dart`、`compute_workload_chunk_assembler.dart`、`compute_workload_partition_planner.dart`、`compute_capability_router.dart`、`compute_schedule_view_model.dart`。
- **精确对齐类型与字段**：
  - `ComputeChunkRetryPolicy`（`maxAttemptsPerChunk`、`excludeFailedPeers`、`fallbackToLocalOnExhausted`）、`ComputeChunkRetryAssignment`（`chunkIndex`、`jobId`、`startUs`、`endUs`、`nextAttemptNumber`、`previousPeerId`、`excludedPeerIds`、`previousFailureReason`、`decision`、`isFinalLocalFallbackEscalation`）、`ComputeChunkRetryPlan`（`schemaId = 'studio.computeChunkRetryPlan.v1'`、`sessionId`、`workloadId`、`kind`、`localRole`、`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`skippedCompletedChunkCount`、`skippedPendingChunkCount`、`retryAssignments`、`permanentlyBlockedChunkIds`、`reassignedPeerCount`、`localFallbackRetryCount`）及 `ComputeChunkRetryOrchestrator.planRetries(...)`。
- **交互与信息层级（行内、零弹窗、`>=48×48dp`）**：
  - 顶部固定不可关闭 `directRtcAvailable=false` 与 `verifiedOnLinuxOnly=true` 诚实口径条（零直接 RTC 开关）；
  - 行内策略控件（均为 `>=48×48dp` 按钮，零 `Switch`）：「避让故障节点（`excludeFailedPeers`）」切换按钮、「耗尽后本地兜底（`fallbackToLocalOnExhausted`）」切换按钮、`maxAttemptsPerChunk` 减/加步进按钮；
  - 编排摘要卡（`skippedCompletedChunkCount`、`skippedPendingChunkCount`、`reassignedPeerCount`、`localFallbackRetryCount`、`permanentlyBlockedChunkIds`）+ 逐片重排列表（显示 `excludedPeerIds`、`nextAttemptNumber`、目标节点/本地兜底、`isFinalLocalFallbackEscalation`）；
  - Fail-closed 异常捕获卡：当会话/作业不匹配或非法策略触发 `ArgumentError`/`StateError` 时行内阻断展示。

---

## 3. 计划改动文件与 TDD 矩阵（编码阶段仅新增 4 个代码/测试文件 + 留存本文档）

1. `packages/studio_editor_ui/lib/audio_i023_closure_evidence_gate_strip.dart`
2. `packages/studio_editor_ui/lib/cross_device_chunk_retry_orchestrator_strip.dart`
3. `packages/studio_editor_ui/test/workbench/audio_i023_closure_evidence_gate_strip_20261218_test.dart`（T1 全绿 null-sink + improved 趋势仍展示 `evidenceSha256` 与 4 项外部阻断门禁；T2 空白标签与不完整阶段汇总 fail-closed 拦截；T3 七项不可关闭诚实口径条、纯只读零写控件、`>=48×48dp`、零弹窗）
4. `packages/studio_editor_ui/test/workbench/cross_device_chunk_retry_orchestrator_strip_20261218_test.dart`（T1 仅重排 failed 分片并跳过 completed/pending、行内切换故障节点避让与本地兜底策略实时刷新 `retryAssignments` 与 `permanentlyBlockedChunkIds`；T2 会话不匹配触发 `ArgumentError` fail-closed 行内拦截；T3 `directRtcAvailable=false`/`verifiedOnLinuxOnly=true` 不可关闭横幅、零直接 RTC 开关、`>=48×48dp`、零弹窗）

---

## 4. 自审清单与修改记录

- [x] 所有引用类型、常量与字段均已在 `af4886cb` 实码逐一核对；
- [x] 仅限 `packages/studio_editor_ui/` 4 个新文件，纯 Flutter/Dart Web-safe，零平台 I/O/FFI，不导 `studio_sdk.dart` barrel；
- [x] 守住零弹窗、`>=48×48dp`、反粉饰与诚实口径硬锁；
- [x] 本次提交仅 1 份纯规划文档，零产品代码、零测试代码、未推送。

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `ui-batch14-i023-closure-and-retry-orchestrator-plan-20261218.md` | 全文新增（R1） | `af4886cb` 已合入音频 I-023 Slice 7 关闭证据门禁与跨端 Batch 16 失败分片重试编排器，UI 壳层尚未接入 | 起草纯文档规划（2 个独立纯 Flutter/Dart 行内条 + 6 组 TDD 用例，全部字段实码对齐，纯文档、零代码、未推送） | 推进 Studio 全量功能可达与工作台行内接线；四步流程 Stage 1 送四家互审 |
| 2026-12-18 | `ui-batch14-i023-closure-and-retry-orchestrator-plan-20261218.md` | R2 编码基线记录 | 规划基线 `af4886cb`，待四家互审 | 4/4 ✅ 后基于最新主线 `af4886cb` 按先红后绿 TDD 完成 2 个纯 Flutter/Dart 行内条与 6 组 Widget 单测编码，零触碰底层与 schema v9 | 四家全票通过 `2ec153b5` 转入 Stage 2 编码 |
