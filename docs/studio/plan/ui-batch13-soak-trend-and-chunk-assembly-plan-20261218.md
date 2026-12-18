# Studio P0 UI Batch 13 纯文档规划：I-023 Soak 趋势对比只读审计条 & XD10 跨设备分片产物汇合条（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`，**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入**）。待 `Studio开发` 群四位队友（啾啾、字幕导出、音频、跨端）互审 4/4 通过后再基于届时最新主线按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = **`8a4ee61f`**（已合入音频 I-023 Slice 6 `8a4ee61f` 与跨端 Batch 15 `21047248`）。
> **工作区 / 分支**：`/workspace/studio-art-ui-batch13-plan-20261218` · `art/ui-batch13-soak-trend-and-chunk-assembly-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **唯一编码范围**：`packages/studio_editor_ui/`（纯 Flutter/Dart，零平台 I/O、零 FFI，与 Batch 12 及全体队友在研/待审分支零文件冲突）。
> **诚实口径**：本批仅在云端 Linux 本地通过 `dart analyze` + `flutter test --no-pub` 验证 UI 接线，**绝不宣称六端真机验收或 I-023 已关闭（恒锁六项 I-023 诚实口径字段），绝不提供重试或绕过直接 RTC 的开关（恒锁 `directRtcAvailable == false` 与 `verifiedOnLinuxOnly == true`），不触碰任何音频/跨端底层或 schema v9**。

---

## 1. 目标与选型对比

将主线 `8a4ee61f` 已合入的两项纯 Dart 核心能力做成高对比深色工作台行内条（零弹窗、全触控目标 `>=48×48dp`）：

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 在 `packages/studio_editor_ui/lib/` 新增两个独立纯 Flutter/Dart 行内组件：`audio_i023_soak_trend_strip.dart`（直导 `package:studio_sdk/src/audio/i023_pulse_soak_trend_comparator.dart` 等纯 Dart 子库，不导 `studio_sdk.dart` barrel）与 `cross_device_chunk_assembly_strip.dart`（直导 `package:studio_peer_ui/compute_workload_chunk_assembler.dart` 等纯 Dart 子库） | 全端 Web-safe、零跨线改动、与 Batch 12（`8febb088`）及全部队友分支零冲突，严格锁定不可关闭诚实口径条与 fail-closed 行内拦截 | **采用** |
| 方案 B | 在现有面板加写开关或弹窗以覆盖退化判定或绕过分片完整门禁 | 违反零弹窗、反粉饰与关闭项红线 | 否决 |

---

## 2. 详细设计与实码字段对齐（对照 `8a4ee61f`）

### Slice 1：I-023 多轮 Pulse Soak 趋势对比只读审计条（`audio_i023_soak_trend_strip.dart`）
- **直导纯 Dart 子库**（`// ignore_for_file: implementation_imports`）：`package:studio_sdk/src/audio/i023_pulse_soak_trend_comparator.dart`、`i023_pulse_multi_run_soak_evaluator.dart`、`i023_pulse_underrun_phase_classifier.dart`。
- **精确对齐类型与字段**：
  - `I023PulseSoakTrendComparator.compare(baseline: ..., candidate: ..., baselineLabel: ..., candidateLabel: ...)`、`I023SoakTrendVerdict`（`improved`/`unchanged`/`regressed`/`insufficientEvidence`）、`I023PhaseTrendDelta`、`I023PulseLifecyclePhase`（`startup`/`resume`/`seek`/`deviceRebind`/`steadyState`）。
  - `I023PulseSoakTrendComparisonReport`：`schema`（`studio.audio.i023PulseSoakTrendComparison.v1`）、`baselineLabel`/`candidateLabel`、`baselineTotalRuns`/`candidateTotalRuns`、`baselineIntermittencyRate`/`candidateIntermittencyRate`/`deltaIntermittencyRate`、`verdict`、`regressedPhases`、`improvedPhases`、`blockingReasons`、`phaseDeltas`，以及六项恒锁诚实字段：`clockSource`（`pulse-service-noninterpolated`）、`physicalPresentationVerified`（`false`）、`i023Closed`（`false`）、`verifiedOnLinuxNullSinkOnly`（`true`）、`singleRunPassIsSufficient`（`false`）、`provesPhysicalHardwareFix`（`false`）。
- **交互与信息层级（行内、零弹窗、纯只读、`>=48×48dp`）**：
  - 顶部固定不可关闭六项诚实口径条；
  - 趋势总览卡（`verdict`、基线/候选轮数与间歇率变化、`regressedPhases`/`improvedPhases`、`blockingReasons`）+ 五阶段增量对照表（每阶段受影响轮次/总 underrun/单轮峰值变化，单阶段退化显式标红且不被总和下降掩盖）+ 「重新对比趋势」按钮（`>=48×48dp`）；
  - Fail-closed 异常捕获卡：当输入空白标签、缺失阶段汇总或伪造诚实标志触发 `ArgumentError` 时行内阻断展示；零 `Switch`/`Checkbox`/`Slider`。

### Slice 2：XD10 跨设备分片产物汇合与重试收集条（`cross_device_chunk_assembly_strip.dart`）
- **直导纯 Dart 子库**：`package:studio_peer_ui/compute_workload_chunk_assembler.dart`、`compute_workload_partition_planner.dart`、`compute_capability_router.dart`。
- **精确对齐类型与字段**：
  - `ComputeChunkAssemblyState`（`pending`/`completed`/`failed`）、`ComputeChunkArtifactRecord`、`ComputeWorkloadAssemblyReport`（`schemaId = 'studio.computeWorkloadAssembly.v1'`、`sessionId`、`workloadId`、`kind`、`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`totalDurationUs`、`completedDurationUs`、`totalChunkCount`、`completedChunkCount`、`failedChunkCount`、`pendingChunkCount`、`assemblyReady`、`blockingReasons`、`chunks`）、`ComputeWorkloadChunkAssembler.fromPlan(...)` 与 `collectRetryRequirements()`。
- **交互与信息层级（行内、零弹窗、`>=48×48dp`）**：
  - 顶部固定不可关闭 `directRtcAvailable: false` 与 `verifiedOnLinuxOnly: true` 诚实口径条（零直接 RTC 开关）；
  - 行内状态筛选芯片（全部 / `completed` / `failed` / `pending`）+ 「收集待重试分片」按钮（全部 `>=48×48dp`，触发回调返回 `List<ComputeJobRequirement>`，不静默重跑）；
  - 汇合就绪门禁总览（`assemblyReady`、`completedDurationUs / totalDurationUs`、三态计数、`blockingReasons`）+ 有序分片产物列表（节点/本地回退来源、尝试次数、摘要与失败原因）；
  - Fail-closed 异常捕获卡：当 `report.totalChunkCount != report.chunks.length` 或传入事件回放触发 `StateError`/`ArgumentError`（如摘要冲突、已完成分片回退）时行内阻断展示。

---

## 3. 计划改动文件与 TDD 矩阵（编码阶段仅新增 4 个代码/测试文件 + 留存本文档）

1. `packages/studio_editor_ui/lib/audio_i023_soak_trend_strip.dart`
2. `packages/studio_editor_ui/lib/cross_device_chunk_assembly_strip.dart`
3. `packages/studio_editor_ui/test/workbench/audio_i023_soak_trend_strip_20261218_test.dart`（T1 `improved`/`unchanged` 与单阶段退化 `regressed` / `<5` 轮 `insufficientEvidence` 展示；T2 空白标签与不完整阶段汇总 fail-closed 行内拦截；T3 六项不可关闭诚实口径条、零写控件、`>=48×48dp`、零弹窗）
4. `packages/studio_editor_ui/test/workbench/cross_device_chunk_assembly_strip_20261218_test.dart`（T1 乱序完成/失败/进行中分片展示、行内状态筛选、`assemblyReady` 门禁与「收集待重试分片」回调；T2 摘要冲突/已完成回退触发 `StateError` 的 fail-closed 行内拦截；T3 `directRtcAvailable: false`/`verifiedOnLinuxOnly: true` 不可关闭横幅、零直接 RTC 开关、`>=48×48dp`、零弹窗）

---

## 4. 自审清单与修改记录

- [x] 所有引用类型、枚举与字段均已在 `8a4ee61f` 实码逐一核对；
- [x] 仅限 `packages/studio_editor_ui/` 4 个新文件，纯 Flutter/Dart Web-safe，零平台 I/O/FFI，不导 `studio_sdk.dart` barrel；
- [x] 守住零弹窗、`>=48×48dp`、反粉饰与诚实口径硬锁；
- [x] 本次提交仅 1 份纯规划文档，零产品代码、零测试代码、未推送。

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `ui-batch13-soak-trend-and-chunk-assembly-plan-20261218.md` | 全文新增（R1） | `8a4ee61f` 已合入音频 I-023 Slice 6 趋势对比器与跨端 Batch 15 分片汇合器，UI 壳层尚未接入 | 起草纯文档规划（2 个独立纯 Flutter/Dart 行内条 + 6 组 TDD 用例，全部字段实码对齐，纯文档、零代码、未推送） | 推进 Studio 全量功能可达与工作台行内接线；四步流程 Stage 1 送四家互审 |
| 2026-12-18 | `ui-batch13-soak-trend-and-chunk-assembly-plan-20261218.md` | R2 编码基线记录 | 规划基线 `8a4ee61f`，待四家互审 | 4/4 ✅ 后基于最新主线 `249f53a1` 按先红后绿 TDD 完成 2 个纯 Flutter/Dart 行内条与 6 组 Widget 单测编码，零触碰底层与 schema v9 | 四家全票通过 `cf14bc99` 转入 Stage 2 编码 |
