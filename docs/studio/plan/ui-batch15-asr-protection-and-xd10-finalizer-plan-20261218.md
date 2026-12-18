# 美术设计 P0 UI Batch 15 纯文档规划：字幕 ASR 手改保护与跨端交付门禁工作台条（R1）

- **状态**：Stage 2 TDD 编码完成（R2，基于 `d0e9b945` 先红后绿完成，未推送）
- **基线**：`feat/studio-foundation-20261125` @ `d0e9b945`（零未合入前置依赖：字幕导出 Batch 13 `6fdaeed5` 与跨端 Batch 17 `68d65dc4` 均已合入主线）
- **工作区 / 分支**：`/workspace/studio-art-ui-batch15-plan-20261218` · `art/ui-batch15-asr-protection-and-xd10-finalizer-plan-20261218`（`remote.origin.pushurl = DISABLED`）
- **归属**：`美术设计`（`packages/studio_editor_ui/` 界面视觉语言、内联交互控件与功能接线）
- **诚实口径**：仅限云端 Linux 本地纯 Dart / Flutter Widget 验证，不宣称六端真机验收、不宣称任意 ASS 无损往返、不宣称实网联调或预览与导出整体一致；绝不新增字幕烧录开关或直接 RTC 开关；零触碰 `studio_document`、`studio_peer_ui`、`studio_peer_io`、音频底层、C++、`schemas/project.schema.json`、`user_version = 9` 与 `LICENSE.core`。

---

## 1. 背景与实码对齐（逐项对照 `d0e9b945`）

主线 `d0e9b945` 已落地两条纯 Dart Web-safe 关键能力，但工作台尚无对应内联界面接入：

1. **字幕导出 Batch 13（`packages/studio_document/lib/caption_asr_field_merge_planner.dart`）**：
   - 入口：`planCaptionAsrFieldMerge({required List<CaptionAsrFieldCueSnapshot> existingCues, required List<CaptionAsrCandidateCue> asrCandidates, bool allowRemoveMissingUnprotected = false})`；
   - 输出：`CaptionAsrFieldMergePlan`（`schema == 'studio.captionAsrFieldMergePlan.v1'`、`ready`、`decisions`、`protectedManualFieldCount`、`appliedAsrFieldCount`、`blockedOverrideCount`、`blockedManualDeleteCueIds`、`overlapConflictPairs`、`blockingIssues`，以及 4 项不可变诚实口径 `asrNeverOverwritesManual == true`、`neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`verifiedOnLinuxOnly == true`）；
   - 单条决策：`CaptionAsrCueMergeDecision`（`cueId`、`action`、`preservedManualFields`、`appliedAsrFields`、`blockedAsrOverrideFields`、`blockingIssues`）。
2. **跨端 XD10 Batch 17（`packages/studio_peer_ui/lib/compute_workload_execution_finalizer.dart`）**：
   - 入口：`ComputeWorkloadExecutionFinalizer.finalize({required ComputeWorkloadPartitionPlan partitionPlan, required ComputeWorkloadAssemblyReport assemblyReport, ComputeChunkRetryPlan? retryPlan})`；
   - 输出：`ComputeWorkloadFinalizationReceipt`（`schemaId == 'studio.computeWorkloadFinalizationReceipt.v1'`、`status` 四态 `readyToCommit` / `awaitingPending` / `retryablePartial` / `blockedRequiresIntervention`、`canCommitOutput`、`manifestSha256` 仅就绪时为 64 位小写十六进制否则 `null`、`remoteCompletedChunkCount`、`localFallbackCompletedChunkCount`、`peerContributionCounts`、`orderedEntries`、`blockingReasons`、`scheduledRetryChunkCount`、`permanentlyBlockedChunkIds`，以及 3 项不可变诚实口径 `directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`）。

---

## 2. 方案对比

| 方案 | 做法 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| 方案 A | 在 UI 中自建两套近似 DTO 展示状态 | 看起来解耦 | 违背“直接接入已有实现、不发明平行接口”原则，字段容易漂移 | 否决 |
| 方案 B | 用模态弹窗承载 ASR 合并核对与跨端交付回执 | 不占主面板空间 | 违背“能在当前页面完成就绝不开弹窗”的工作台原则，且触碰禁词红线 | 否决 |
| **方案 C（采用）** | 在 `packages/studio_editor_ui/lib/` 新增两张纯 Flutter/Dart 深色高对比内联工作台条，直接消费 `studio_document` 与 `studio_peer_ui` 实码类型 | 100% 复用主线实码、零底层改动、零弹窗、Web-safe、`>=48×48dp` 触控达标、诚实口径不可关闭 | 新增 2 个 Widget 文件与 2 份 TDD Widget 测试 | **采用** |

---

## 3. 核心视觉与交互设计

遵循高对比深色剪辑台视觉规范（主画布 `#12151C`、卡片 `#1B202B`、描边 `#2B3344`、成功 `#22C55E`、警告 `#F59E0B`、阻断 `#EF4444`），所有交互均在当前面板内联完成，所有可点击控件满足 `>=48×48dp` 最小触控热区，统一使用 `package:material_ui/material_ui.dart`。

### 3.1 `CaptionAsrFieldMergeStrip`（`packages/studio_editor_ui/lib/caption_asr_field_merge_strip.dart`）
- **输入**：`existingCues`、`asrCandidates`、可选初始 `initialAllowRemoveMissingUnprotected`（默认 `false`）与可选 `onPlanComputed` 回调；组件内部直接调用 `planCaptionAsrFieldMerge(...)`，遇到非法输入 fail-closed 展示内联阻断告警卡（不崩溃、不静默吞错）。
- **视觉层级**：
  1. 顶栏状态徽章（`就绪 / 存在阻断`）+ 关键计数条（`受保护手改字段`、`应用 ASR 字段`、`拦截覆盖次数`）；
  2. **4 项不可关闭诚实口径铭牌**：恒显 `ASR 绝不覆盖手改`、`绝不烧录字幕`、`不宣称任意 ASS 无损`、`仅云端 Linux 验证`；
  3. 内联策略切换按钮（`>=48×48dp`）：仅切换 `allowRemoveMissingUnprotected`（保留缺失未保护句 / 允许移除缺失未保护句），绝不提供“强制覆盖手改”或“烧录字幕”控件；
  4. 阻断与重叠区：显式列出 `blockedManualDeleteCueIds`、`overlapConflictPairs` 与 `blockingIssues`；
  5. 逐句决策列表：展示每条 `CaptionAsrCueMergeDecision` 的 `cueId`、`action` 及 `preservedManualFields` / `appliedAsrFields` / `blockedAsrOverrideFields` 标签，且零 `CaptionStore` 写操作。

### 3.2 `CrossDeviceExecutionFinalizerStrip`（`packages/studio_editor_ui/lib/cross_device_execution_finalizer_strip.dart`）
- **输入**：`plan`（`ComputeWorkloadPartitionPlan`）、`assemblyReport`（`ComputeWorkloadAssemblyReport`）、可选 `retryPlan`（`ComputeChunkRetryPlan?`）；内部直接调用 `ComputeWorkloadExecutionFinalizer.finalize(...)`，非法/矛盾产物 fail-closed 展示内联阻断卡。
- **视觉层级**：
  1. 顶栏四态判决徽章（`readyToCommit` / `awaitingPending` / `retryablePartial` / `blockedRequiresIntervention`）+ `canCommitOutput` 提交门禁状态；
  2. **3 项不可关闭诚实口径锁**：恒显 `directRtcAvailable = false`（托管网络策略不可用，无直接 RTC 开关）、`verifiedOnLinuxOnly = true`、`sixPlatformHardwareVerified = false`；
  3. 确定性交付封印栏：`canCommitOutput == true` 时完整展示 64 位 `manifestSha256`，否则明确显示 `未就绪（manifestSha256 = null）`；
  4. 分片贡献概览：`completedChunkCount / totalChunkCount`、远端完成数 vs 本地回退数（`remoteCompletedChunkCount` / `localFallbackCompletedChunkCount`）、各节点贡献计数（`peerContributionCounts`）与已排期重试数（`scheduledRetryChunkCount`）；
  5. 内联分段筛选芯片（`>=48×48dp`：全部 / 远端 / 本地回退）查看 `orderedEntries`（`chunkIndex`、`jobId`、时长、`artifactDigest`、`attemptCount`），以及 `blockingReasons` / `permanentlyBlockedChunkIds` 阻断明细；**纯只读交付门禁，零写开关、零直接 RTC 开关**。

---

## 4. 改动白名单与严禁触碰红线

- **编码阶段白名单**：
  1. `packages/studio_editor_ui/lib/caption_asr_field_merge_strip.dart`
  2. `packages/studio_editor_ui/lib/cross_device_execution_finalizer_strip.dart`
  3. `packages/studio_editor_ui/test/caption_asr_field_merge_strip_20261218_test.dart`
  4. `packages/studio_editor_ui/test/cross_device_execution_finalizer_strip_20261218_test.dart`
  5. 本文档修改记录（补记 R2 编码留痕）
- **严禁触碰**：`dart:io`、`dart:ffi`、`package:studio_sdk/studio_sdk.dart` barrel、任何弹窗 API、`packages/studio_document/`、`packages/studio_peer_ui/`、`packages/studio_peer_io/`、音频底层、C++、`schemas/project.schema.json`、`user_version = 9`、`LICENSE.core`。

---

## 5. TDD 验收矩阵（先红后绿）

### 5.1 `caption_asr_field_merge_strip_20261218_test.dart`（T1–T3）
- **T1**：渲染含手改保护字段与新增 ASR 候选句的场景，验证就绪状态、受保护手改计数、4 项诚实口径铭牌与逐句决策芯片可见；
- **T2**：点击 `>=48×48dp` 内联策略按钮切换 `allowRemoveMissingUnprotected`，验证结果重算与手改保护句仍被拦截（`blockedManualDeleteCueIds` / `blockedOverrideCount` 可见，绝不覆盖手改）；
- **T3**：传入重复 `cueId` 或非法时间区间，验证 fail-closed 内联阻断卡显示且不抛出未捕获 Widget 异常。

### 5.2 `cross_device_execution_finalizer_strip_20261218_test.dart`（T1–T3）
- **T1**：全片连续完成场景（`readyToCommit`），验证 `canCommitOutput` 绿态、64 位 `manifestSha256`、3 项不可关闭诚实口径锁、远端/本地回退贡献计数与内联筛选按钮（`>=48×48dp`）切换 `orderedEntries`；
- **T2**：未就绪/部分失败/永久阻断场景（`awaitingPending` / `retryablePartial` / `blockedRequiresIntervention`），验证 `manifestSha256 = null` 明确提示、`blockingReasons` 与 `permanentlyBlockedChunkIds` 展示且零直接 RTC 开关与零写控件；
- **T3**：传入跨产物矛盾输入（如 `sessionId` 不一致），验证 fail-closed 内联阻断卡兜底显示。

---

## 6. 自审清单

- [x] 已对照 `d0e9b945` 实码逐字段核验 `CaptionAsrFieldMergePlan` 与 `ComputeWorkloadFinalizationReceipt`，零未合入前置依赖。
- [x] 纯 Flutter/Dart Web-safe（使用 `package:material_ui/material_ui.dart`），零 `dart:io`/`dart:ffi`/`studio_sdk.dart` barrel/弹窗，触控热区 `>=48×48dp`。
- [x] 零直接 RTC 开关、零字幕烧录开关、零 `CaptionStore` 或底层写操作，全部诚实口径不可关闭。
- [x] 本提交为纯文档，零产品代码、零测试代码、未推送。

---

## 7. 修改记录

| 轮次 | 日期 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| R1 | 2026-12-18 | `ui-batch15-asr-protection-and-xd10-finalizer-plan-20261218.md` 全文 | 无（Batch 14 代码 `0ac3f055` 已 4/4 合入 `79a157e1`，主线 `d0e9b945` 尚缺 Batch 13 字幕 ASR 手改保护与 Batch 17 跨端交付门禁的工作台内联条） | 基于 `d0e9b945` 新增 P0 UI Batch 15 纯文档规划（方案 C：`CaptionAsrFieldMergeStrip` + `CrossDeviceExecutionFinalizerStrip`，零未合入依赖、零弹窗、`>=48×48dp`、诚实口径硬锁与 TDD 矩阵），送四家互审 | 首轮规划送审 |
| R2 | 2026-12-18 | 全文 §1 & 编码落地 | §1 误将 `finalize` 首参写作 `plan`；规划态无代码 | 修正 §1 为实码命名参数 `partitionPlan`，并在 `d0e9b945` 上按先红后绿 TDD 完成两张内联工作台条与 6 项 Widget 验收测试 | 响应音频/跨端/啾啾/字幕导出 4/4 过审非阻断参数对齐提示并完成编码 |
