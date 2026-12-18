# 跨端 Batch 12 纯文档规划：XD10 同会话跨端调度健康与故障转移追踪器（`ComputeLiveSessionHealthTracker`，2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`，**本提交仅含纯规划文档，零产品代码、零测试代码，未推送**）。待 `Studio开发` 群四位队友（啾啾、字幕导出、音频、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按 TDD 先红后绿编码与 Linux 本地核验。
> **基线**：`origin/feat/studio-foundation-20261125` = `7828f614`。
> **工作区 / 分支**：`/workspace/studio-cross-platform-batch12-plan-20261218` · `kuaduan/cross-platform-batch12-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本批仅在纯 Dart 层（`packages/studio_peer_ui/`，零 `dart:io` / `dart:ffi` / `package:flutter/` / `studio_peer_io`）提供 XD10 同会话跨端调度健康指标与故障转移历史追踪，仅在云端 Linux 本地执行纯 Dart 测试；**不宣称六端真机验证，`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`，直接 RTC 候选仍因托管网络策略不可用（`directRtcAvailable == false` 恒成立），预览与导出整体仍不一致**。

---

## 1. 背景与当前缺口（对照 `7828f614` 实码）

### 1.1 既有跨端调度链路
1. **Batch 7–10（已合入主线）**：
   - `studio_peer_io` 已提供 `ComputeScheduleLiveBridge`（Batch 7）与 `ComputeLiveEventEmitter`（Batch 9），把同会话跨端调度快照以 `Stream<Map<String, Object?>>` 广播出去；
   - `studio_peer_ui` 已提供纯 Dart `computeScheduleSnapshotFromLiveJson`（Batch 8）与 `ComputeLiveStreamConsumer`（Batch 10），逐帧 fail-closed 校验并输出 `snapshots` 与隔离的 `errors` 流。
2. **Batch 11（`bc8e06af`，审阅中）**：
   - `studio_peer_io` 新增 `ComputeLiveFailoverRunner`，在远端 peer 不可达（`DIRECT_UNREACHABLE`）时自动将 peer 标离线、切入同会话本地回退并广播快照，支持 `recoverSession` 恢复。

### 1.2 当前缺口
`ComputeLiveStreamConsumer` 只保留最新单帧 `currentSnapshot`、`lastError`（下一帧有效快照即清空）与简单接收/拒绝计数，缺少**跨多帧、跨端可复用的会话健康与故障转移审计视图**：
1. 无法统计会话内发生了多少次 `peerOffload` ↔ `localFallback` 切换（尤其是故障转移回退次数）与在线 peer/worker 数量变化；
2. 无法将 `DIRECT_RTC_POLICY_DISABLED` 策略违规拒绝与普通畸形帧拒绝区分计数，也无法在后续有效帧清空 `lastError` 后保留最近一次策略/帧拒绝审计记录；
3. 缺少有界、确定性、纯 Dart（Web/桌面/iOS/Android/CLI 通用）的转换时间线与 `toJson()` 健康报告，供后续六端壳层或诊断面板只读消费（同时不与 `studio_editor_ui` 既有 `ComputeLiveDiagnosticsState` 重名或耦合）。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 在 `packages/studio_peer_ui/lib/` 新增独立纯 Dart 子库 `compute_live_session_health_tracker.dart`（不修改含 Flutter 依赖的 `studio_peer_ui.dart` 桶文件），组合订阅 `ComputeLiveStreamConsumer`（亦支持直接喂入 `ComputeSessionScheduleSnapshot` / `StudioException`），维护不可变 `ComputeLiveSessionHealthReport`（`studio.computeLiveHealth.v1`）与有界环缓冲 `recentTransitions` | 零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`；与 Batch 11（`studio_peer_io`）零文件冲突；与 Batch 10 单一职责分离；Web/桌面/移动端全平台可纯 Dart 复用 | **采用** |
| 方案 B | 直接把转换时间线与健康状态机塞进 `ComputeLiveStreamConsumer` | 破坏 Batch 10 单一职责（帧校验与错误隔离），增大回归面且迫使不需要历史缓冲的调用方承担内存开销 | 否决 |
| 方案 C | 在 `packages/studio_editor_ui/` 的 Flutter Widget / `ValueNotifier` 中维护故障转移历史 | 越过跨端与美术设计职责边界，且绑定 Flutter UI，无法被 Web headless/CLI/纯 Dart 协调器复用 | 否决 |

---

## 3. 详细设计与接口契约

### 3.1 文件清单（编码阶段仅新增 2 文件）
1. **新增**：`packages/studio_peer_ui/lib/compute_live_session_health_tracker.dart`（纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`）
2. **新增**：`packages/studio_peer_ui/test/compute_live_session_health_tracker_20261218_test.dart`（TDD 先红后绿）

### 3.2 核心类型与 API

```dart
/// 会话健康状态枚举（诚实反映当前执行模式与策略拒绝情况，永不伪造远端加速）。
enum ComputeSessionHealthStatus {
  awaitingSnapshot,
  peerOffloadActive,
  localFallbackActive,
  degradedPolicyViolations,
}

/// 单条会话调度转换或帧拒绝审计事件类型。
enum ComputeScheduleTransitionKind {
  initialSnapshot,
  modeChanged,
  peerCountChanged,
  sessionSwitched,
  frameRejected,
}

/// 不可变单条转换/拒绝事件记录。
final class ComputeScheduleTransitionEvent {
  const ComputeScheduleTransitionEvent({
    required this.sequence,
    required this.kind,
    this.sessionId,
    this.fromMode,
    this.toMode,
    this.connectedPeerCount,
    this.availableRemoteWorkerCount,
    this.reason,
    this.errorCode,
  });

  final int sequence; // 从 1 开始单调递增
  final ComputeScheduleTransitionKind kind;
  final String? sessionId;
  final ComputeExecutionMode? fromMode;
  final ComputeExecutionMode? toMode;
  final int? connectedPeerCount;
  final int? availableRemoteWorkerCount;
  final String? reason;
  final String? errorCode;

  Map<String, Object?> toJson();
}

/// 不可变 XD10 同会话跨端调度健康与故障转移审计报告（studio.computeLiveHealth.v1）。
final class ComputeLiveSessionHealthReport {
  const ComputeLiveSessionHealthReport({
    required this.sessionId,
    required this.healthStatus,
    required this.currentMode,
    required this.connectedPeerCount,
    required this.availableRemoteWorkerCount,
    required this.peerOffloadTransitionCount,
    required this.localFallbackTransitionCount,
    required this.totalAcceptedSnapshots,
    required this.totalRejectedFrames,
    required this.directRtcPolicyViolationCount,
    required this.lastRejectedErrorCode,
    required this.lastRejectedErrorMessage,
    required this.recentTransitions,
  }) : directRtcAvailable = false,
       directRtcPolicyReason =
           ComputeSessionScheduleSnapshot.directRtcUnavailableReason;

  final String? sessionId;
  final ComputeSessionHealthStatus healthStatus;
  final ComputeExecutionMode? currentMode;
  final int connectedPeerCount;
  final int availableRemoteWorkerCount;
  final bool directRtcAvailable; // 恒为 false
  final String directRtcPolicyReason;
  final int peerOffloadTransitionCount;
  final int localFallbackTransitionCount;
  final int totalAcceptedSnapshots;
  final int totalRejectedFrames;
  final int directRtcPolicyViolationCount;
  final String? lastRejectedErrorCode;
  final String? lastRejectedErrorMessage;
  final List<ComputeScheduleTransitionEvent> recentTransitions; // 不可变视图

  Map<String, Object?> toJson(); // schema: 'studio.computeLiveHealth.v1'
}

/// 纯 Dart XD10 同会话跨端调度健康与故障转移追踪器。
final class ComputeLiveSessionHealthTracker {
  ComputeLiveSessionHealthTracker({
    ComputeLiveStreamConsumer? consumer,
    int maxTransitions = 32,
  });

  ComputeLiveSessionHealthReport get currentReport;
  Stream<ComputeLiveSessionHealthReport> get reports;
  bool get isClosed;

  void recordSnapshot(ComputeSessionScheduleSnapshot snapshot);
  void recordError(StudioException error);
  Future<void> close();
}
```

### 3.3 核心不变量与 fail-closed 规则
1. **构造准入**：`maxTransitions <= 0` 立即抛出 `ArgumentError.value(maxTransitions, 'maxTransitions', 'must be > 0')`；若传入 `consumer` 且其已存在 `currentSnapshot`，构造时即刻纳入初始快照（保证不会漏掉构造前已到达的最新状态）。
2. **`directRtcAvailable == false` 恒成立**：报告固定 `directRtcAvailable == false`；凡收到 `error.code == 'DIRECT_RTC_POLICY_DISABLED'`，除递增 `totalRejectedFrames` 外单独递增 `directRtcPolicyViolationCount`，并写入 `frameRejected` 事件；且拒绝帧绝不覆盖既有 `currentMode`、`sessionId` 或 `connectedPeerCount`。
3. **健康状态判定（`healthStatus`）**：
   - 若 `directRtcPolicyViolationCount > 0`：`ComputeSessionHealthStatus.degradedPolicyViolations`（诚实暴露会话曾遭遇伪造直连 RTC 策略违规帧，即使后续有正常帧也不静默抹除历史违规计数）；
   - 否则若 `totalAcceptedSnapshots == 0`：`ComputeSessionHealthStatus.awaitingSnapshot`；
   - 否则若 `currentMode == ComputeExecutionMode.peerOffload`：`ComputeSessionHealthStatus.peerOffloadActive`；
   - 否则：`ComputeSessionHealthStatus.localFallbackActive`。
4. **转换判定顺序**：
   - 首帧快照：记录 `initialSnapshot`（若首帧即 `peerOffload` 或 `localFallback`，不计入「切换次数」，仅后续模式变更才递增 `peerOffloadTransitionCount` / `localFallbackTransitionCount`）；
   - `sessionId` 变化：记录 `sessionSwitched`（同时若模式也变化，一并更新 `fromMode`/`toMode` 与对应切换计数）；
   - 模式变化（`peerOffload` ↔ `localFallback`）：记录 `modeChanged` 并递增对应切换计数；
   - 仅 `connectedPeerCount` 或 `availableRemoteWorkerCount` 变化：记录 `peerCountChanged`；
   - 仅作业数变化且模式/peer 数均未变：更新 `totalAcceptedSnapshots` 与 `currentReport` 广播，不往 `recentTransitions` 刷屏噪声事件。
5. **有界环缓冲与生命周期**：`recentTransitions` 长度上限为 `maxTransitions`，超出时按 FIFO 淘汰最早条目，始终保留最新 `maxTransitions` 条；`close()` 幂等取消对 `consumer.snapshots` / `consumer.errors` 的订阅并关闭自身 `reports` 广播流，**绝不关闭外部传入的 `consumer`**；`close()` 后调用 `recordSnapshot` / `recordError` 为静默 no-op。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | 首帧快照与 `peerOffload` ↔ `localFallback` 故障转移/恢复追踪 | 首帧 `peerOffload` 记为 `initialSnapshot`（切换计数 0、`healthStatus == peerOffloadActive`）；peer 离线转 `localFallback` 记为 `modeChanged`（`localFallbackTransitionCount == 1`、`healthStatus == localFallbackActive`）；peer 重连恢复 `peerOffload` 记为 `modeChanged`（`peerOffloadTransitionCount == 1`）；peer 数变化记为 `peerCountChanged`；`sessionId` 切换记为 `sessionSwitched` |
| T2 | 绑定 `ComputeLiveStreamConsumer` 与伪造 `directRtcAvailable: true` 隔离 | 经 `consumer.ingestRawJson(...)` 喂入有效帧 + 伪造 `directRtcAvailable: true` 帧 + 畸形帧：验证 `directRtcAvailable == false` 恒成立、`directRtcPolicyViolationCount == 1`、`totalRejectedFrames == 2`、`healthStatus == degradedPolicyViolations`、`lastRejectedErrorCode` 保留且既有 `currentMode` 不被污染 |
| T3 | 环缓冲上限、`maxTransitions <= 0` fail-closed 与确定性 `toJson()` | `maxTransitions: 0` 与 `-1` 抛 `ArgumentError`；`maxTransitions: 3` 连续写入 5 条事件后仅保留 `sequence` 3/4/5；双次 `toJson()` 字节完全一致且 `schema == 'studio.computeLiveHealth.v1'` |
| T4 | `close()` 幂等且不关闭外部 `consumer` | 重复 `await tracker.close()` 不抛异常；关闭后外部 `consumer.isClosed == false` 且仍可正常 `ingestRawJson`；`tracker` 不再接收或广播新报告 |

编码阶段验证命令：
- `rg "dart:io|dart:ffi|package:flutter/|studio_peer_io|studio_editor_ui" packages/studio_peer_ui/lib/compute_live_session_health_tracker.dart`（必须零命中）
- `PATH="/workspace/toolchains/flutter/bin:$PATH" dart analyze packages/studio_peer_ui/lib/compute_live_session_health_tracker.dart packages/studio_peer_ui/test/compute_live_session_health_tracker_20261218_test.dart`（0 issues）
- `PATH="/workspace/toolchains/flutter/bin:$PATH" dart test packages/studio_peer_ui/test/compute_live_session_health_tracker_20261218_test.dart packages/studio_peer_ui/test/compute_live_stream_consumer_20261218_test.dart packages/studio_peer_ui/test/compute_live_bridge_adapter_20261218_test.dart`（全绿）

---

## 5. 红线与队友协调边界
- **不改**：`packages/studio_peer_io/`（零冲突于 Batch 11）、`packages/studio_editor_ui/`（留给美术设计按需接线）、`packages/studio_document/`、音频/Pulse/DSP、字幕导出、C++、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`remainingAcceptance`、`docs/implementation/` 及任何冻结测试。
- **纯 Dart 约束**：零 `dart:io` / `dart:ffi` / `package:flutter/` / `studio_peer_io` / `studio_editor_ui`，全平台（Web/macOS/Windows/Linux/iOS/Android）可复用。
- **流程纪律**：四家互审 4/4 通过后再启动编码；不推送、不合入 `main`、不 force-push。

---

## 6. 自审清单

| 检查项 | 结果 |
| --- | --- |
| 是否零 TBD / TODO / 模糊占位？ | 是，全部枚举、字段、判定顺序、TDD 用例与命令已写实 |
| 是否与 `studio_editor_ui` 既有 `ComputeLiveDiagnosticsState` 零命名冲突？ | 是，采用 `ComputeLiveSessionHealthTracker` / `ComputeLiveSessionHealthReport` |
| 是否与 Batch 11（`studio_peer_io`）零文件冲突？ | 是，严格限定 `packages/studio_peer_ui/` 独立纯 Dart 子库 |
| 是否严格保持 `directRtcAvailable == false` 且不虚报六端真机或预览导出一致？ | 是 |
| 本次提交是否零产品代码、零测试代码？ | 是，仅新增 1 份纯规划文档 |

---

## 7. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `cross-platform-batch12-plan-20261218.md` | 全文新增 | `ComputeLiveStreamConsumer` 仅保留单帧快照与易清空的 `lastError`，缺少跨多帧的 XD10 故障转移计数、策略违规审计与有界转换时间线 | 基于 `7828f614` 起草纯 Dart `ComputeLiveSessionHealthTracker` 规划（`studio.computeLiveHealth.v1`，零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`，4 组 TDD 用例与 fail-closed 规则）；纯文档、零产品代码、未推送 | 推进 XD10 同会话跨端调度健康与故障转移可观测性闭环；四步流程 Stage 1（`brainstorming` + `writing-plans`），送四家互审 |
