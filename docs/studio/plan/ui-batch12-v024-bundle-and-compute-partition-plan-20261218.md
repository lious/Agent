# Studio P0 UI Batch 12 纯文档规划：V-024 资质证据包只读审计条 & XD10 跨设备算力分片规划条（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`，**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入**）。待 `Studio开发` 群四位队友（啾啾、字幕导出、音频、跨端）互审 4/4 通过后再基于届时最新主线按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = **`8e5910fe`**（已合入跨端 Batch 14 `1866c55a`、音频 V-024 / I-060 Slice 5 `8e5910fe`）。
> **工作区 / 分支**：`/workspace/studio-art-ui-batch12-plan-20261218` · `art/ui-batch12-v024-bundle-and-compute-partition-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **唯一编码范围**：`packages/studio_editor_ui/`（纯 Flutter/Dart，零平台 I/O、零 FFI，与 Batch 11 及全体队友在研/待审分支零文件冲突）。
> **诚实口径**：本批仅在云端 Linux 本地通过 `dart analyze` + `flutter test --no-pub` 验证 UI 接线，**绝不宣称六端真机验收、绝不提供开启官方 Limiter 导出门禁的开关（`canFlipOfficialExportGate == false` / `defaultExportUsesLimiter == false` / `v024OfficialGateFlipped == false` 恒锁）、绝不提供重试或绕过直接 RTC 的开关（`directRtcAvailable == false` / `verifiedOnLinuxOnly == true` 恒锁），也不触碰任何音频/跨端底层或 schema v9**。

---

## 1. 目标与选型对比

将主线 `8e5910fe` 已合入的两项纯 Dart 核心能力做成高对比深色工作台行内条（零弹窗、全触控目标 `>=48×48dp`）：

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 在 `packages/studio_editor_ui/lib/` 新增两个独立纯 Flutter/Dart 行内组件：`audio_v024_qualification_bundle_strip.dart`（直连 `package:studio_audio_dsp/studio_audio_dsp.dart` 的 `V024QualificationEvidenceBundleEvaluator`）与 `cross_device_workload_partition_strip.dart`（直导 `package:studio_peer_ui/compute_workload_partition_planner.dart` 等纯 Dart 子库） | 全端 Web-safe、零跨线改动、与 Batch 11（`d9f15ed0`）及全部队友分支零冲突，严格锁定只读门禁与不可关闭诚实口径条 | **采用** |
| 方案 B | 在现有弹窗或旧面板里叠加开关按钮尝试触发 Limiter 门禁或直接 RTC | 违反零弹窗、纯只读与关闭项红线 | 否决 |

---

## 2. 详细设计与实码字段对齐（对照 `8e5910fe`）

### Slice 1：V-024 / I-060 资质证据包只读门禁审计条（`audio_v024_qualification_bundle_strip.dart`）
- **直连既有 API**（`package:studio_audio_dsp/studio_audio_dsp.dart`）：`V024QualificationEvidenceBundleEvaluator.evaluate(records)`、`V024SliceEvidenceRecord`、`V024QualificationEvidenceBundle`。
- **精确对齐字段**：
  - `V024QualificationEvidenceBundle`：`schema`（`studio.audio.v024QualificationBundle.v1`）、`slices`（`slice1`..`slice4`）、`allFourLinuxCpuSlicesPassed`、`remainingBlockingGates`（含 `OFFICIAL_GATE_FLIP_UNAUTHORIZED`、`PHYSICAL_DEVICE_LISTENING_PENDING`、`PLATFORM_REVIEW_PENDING`、`SIX_PLATFORM_PARITY_PENDING` 及 `SLICE_MISSING:*` / `SLICE_FAILED:*`）、`bundleSha256`，以及五项硬锁诚实字段：`canFlipOfficialExportGate`（`false`）、`defaultExportUsesLimiter`（`false`）、`v024OfficialGateFlipped`（`false`）、`verifiedOnLinuxCpuOnly`（`true`）、`platformReviewAccepted`（`false`）。
- **交互与信息层级（行内、零弹窗、纯只读、`>=48×48dp`）**：
  - 顶部固定不可关闭五项诚实口径条；
  - 四切片证据总览卡（`slice1`–`slice4` 状态、`passed`、`evidenceSha256`、`bundleSha256`、`allFourLinuxCpuSlicesPassed`）+ 外部阻断门禁列表（`remainingBlockingGates`）+ 「重新评估证据包」按钮（`>=48×48dp`）；
  - Fail-closed 异常捕获卡：当输入未知/重复 `sliceId`、空摘要或伪造 `defaultExportUsesLimiter: true` / `v024OfficialGateFlipped: true` 触发 `ArgumentError` 时，行内明确阻断展示错误，绝不静默兜底；零 `Switch` / `Checkbox` / `Slider`。

### Slice 2：XD10 同会话跨设备算力分片与槽位路由规划条（`cross_device_workload_partition_strip.dart`）
- **直导纯 Dart Web-safe 子库**（`package:studio_peer_ui/compute_workload_partition_planner.dart`、`compute_capability_router.dart`、`compute_schedule_view_model.dart`）：`ComputeWorkloadPartitionPlanner.plan(...)`、`ComputeWorkloadKind`（`proxyTranscode`/`renderSegment`/`audioWaveform`）、`ComputeSessionRole`（`coordinator`/`worker`/`standalone`）、`ComputeExecutionMode`（`peerOffload`/`localFallback`）、`ComputeWorkloadPartitionRequest`、`ComputeWorkloadChunkAssignment`、`ComputeWorkloadPartitionPlan`。
- **精确对齐字段**：
  - `ComputeWorkloadPartitionPlan`：`schemaId`（`studio.computeWorkloadPartition.v1`）、`sessionId`、`workloadId`、`kind`、`localRole`、`directRtcAvailable`（恒 `false`）、`verifiedOnLinuxOnly`（恒 `true`）、`totalDurationUs`、`coveredDurationUs`、`peerOffloadChunkCount`、`localFallbackChunkCount`、`chunks`（每片 `chunkIndex`/`jobId`/`startUs`/`endUs`/`durationUs`/`decision`）。
- **交互与信息层级（行内、零弹窗、`>=48×48dp`）**：
  - 顶部固定不可关闭诚实口径条（`directRtcAvailable: false`、`verifiedOnLinuxOnly: true`，明确说明托管网络策略下直接 RTC 不可用且绝不提供绕过开关）；
  - 行内 `ComputeWorkloadKind`（`proxyTranscode`/`renderSegment`/`audioWaveform`）与 `ComputeSessionRole`（`coordinator`/`worker`/`standalone`）切换芯片 + 「重新规划分片」按钮（全部 `>=48×48dp`）；
  - 汇总指标（总时长/覆盖时长、总片数、远端卸载片数 `peerOffloadChunkCount`、本地回退片数 `localFallbackChunkCount`）+ 有序微秒分片路由列表（区分 `peerOffload` 目标节点与 `localFallback` 回退）；
  - Fail-closed 异常捕获卡：当输入空 `sessionId`/`workloadId`、非正时长、`minChunkDurationUs > targetChunkDurationUs` 或 `maxChunks <= 0` 触发 `ArgumentError` 时，行内明确阻断展示错误，零弹窗。

---

## 3. 计划改动文件与 TDD 矩阵（编码阶段仅新增 4 个代码/测试文件 + 留存本文档）

1. `packages/studio_editor_ui/lib/audio_v024_qualification_bundle_strip.dart`
2. `packages/studio_editor_ui/lib/cross_device_workload_partition_strip.dart`
3. `packages/studio_editor_ui/test/workbench/audio_v024_qualification_bundle_strip_20261218_test.dart`（3 组：T1 四切片通过与缺失切片时的证据摘要与 4+ 外部阻断门禁展示；T2 未知/重复 `sliceId` 及伪造 `defaultExportUsesLimiter: true`/`v024OfficialGateFlipped: true` 的 fail-closed 行内拦截；T3 五项不可关闭诚实口径条、零 `Switch`/`Checkbox`/`Slider`、`>=48×48dp` 与零弹窗）
4. `packages/studio_editor_ui/test/workbench/cross_device_workload_partition_strip_20261218_test.dart`（3 组：T1 行内切换 `ComputeWorkloadKind` 与 `ComputeSessionRole`、LGPL 节点卸载 / GPL 跳过 / `standalone` 全量 `localFallback` 及无间隙微秒分片列表展示；T2 非法参数矩阵 fail-closed 行内拦截；T3 `directRtcAvailable: false` / `verifiedOnLinuxOnly: true` 不可关闭诚实口径条、零直接 RTC 开关、`>=48×48dp` 与零弹窗）

---

## 4. 红线、自审清单与修改记录

| 检查项 | 自审结论 |
| --- | --- |
| 所有引用类型、枚举与字段是否已在 `8e5910fe` 实码逐一核对？ | 是：`V024QualificationEvidenceBundle`、`ComputeWorkloadPartitionPlan`、`ComputeWorkloadKind`、`ComputeSessionRole`（`coordinator`/`worker`/`standalone`）、`ComputeExecutionMode` 全部已逐字核对。 |
| 是否全端 Web-safe、零跨线改动且与队友分支零冲突？ | 是：仅限 `packages/studio_editor_ui/` 4 个新文件，零平台 I/O/FFI。 |
| 是否守住零弹窗、`>=48×48dp` 与诚实口径红线？ | 是：绝不开启 Limiter 官方门禁、绝不提供直接 RTC 开关、绝不关闭诚实口径条。 |
| 本次提交是否零产品代码、零测试代码、未推送？ | 是，仅新增本文档。 |

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `ui-batch12-v024-bundle-and-compute-partition-plan-20261218.md` | 全文新增（R1） | `8e5910fe` 已合入 V-024 资质证据包聚合器（音频 Slice 5）与 XD10 跨设备算力分片规划器（跨端 Batch 14），UI 壳层尚未接入 | 起草纯文档规划（2 个独立纯 Flutter/Dart 行内条 + 6 组 TDD 用例，全部枚举字段实码对齐，纯文档、零产品代码、未推送） | 推进 Studio 全量功能可达与工作台行内接线；四步流程 Stage 1 送四家互审 |
| 2026-12-18 | `ui-batch12-v024-bundle-and-compute-partition-plan-20261218.md` | §4（R2 编码记录） | 规划基线 `8e5910fe`，纯文档待审 | 按 4/4 过审规划在独立工作区 `art/ui-batch12-v024-bundle-and-compute-partition-code-20261218` 基于最新主线 **`8a4ee61f`** 完成先红后绿 TDD 编码：新增 `audio_v024_qualification_bundle_strip.dart`、`cross_device_workload_partition_strip.dart` 与 2 个 Widget 测试文件（6/6 通过 + Batch 11 回归 6/6 = 12/12 通过），`rg` 禁词 0 命中，`dart analyze` 4 个文件 No issues found（仅云端 Linux 本地验证，未推送）。 | P0 UI Batch 12 编码交付 |
