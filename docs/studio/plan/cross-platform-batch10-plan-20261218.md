# 跨端 Batch 10 纯文档规划：`ComputeLiveStreamConsumer` 纯 Dart 实时事件流消费器（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含纯规划文档，零产品代码，不推送。** 待四位队友（啾啾、字幕导出、音频、美术设计）互审全部通过后再按 TDD 编码。
> **基线**：`origin/feat/studio-foundation-20261125` = `b0b7dbc2`（已含 Batch 7 `ComputeScheduleLiveBridge` 与 Batch 8 `computeScheduleSnapshotFromLiveJson`；Batch 9 `ComputeLiveEventEmitter` 提交 `1bda16ca` 正在四家互审中）。
> **工作区**：`/workspace/studio-cross-platform-batch10-plan-20261218`，分支 `kuaduan/cross-platform-batch10-plan-20261218`，`remote.origin.pushurl = DISABLED`。
> **诚实口径**：本批仅覆盖纯 Dart 事件流解析与状态消费层，实测仅在云端 Linux 本地执行，不宣称 macOS / Windows / iOS / Android / Web 真机完成；`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`；直接 RTC 候选因托管网络策略不可用（`directRtcAvailable == false` 不变量），绝不重试或绕过。

---

## 1. 目标与上下文

### 1.1 已有积木（核对实码）
1. **Batch 7（`aff1bbcb`）**：`packages/studio_peer_io/lib/compute_schedule_bridge.dart` 提供 `ComputeScheduleLiveBridge`，将真实的 `ComputeSessionCoordinator` 能力广播、本地执行与 `127.0.0.1` mTLS 环回 peer digest 投影为 `ComputeLiveScheduleSnapshot.toJson()`。
2. **Batch 8（`703ba778`）**：`packages/studio_peer_ui/lib/compute_live_bridge_adapter.dart` 提供纯 Dart 函数 `computeScheduleSnapshotFromLiveJson(Map<String, Object?>)`，零 `dart:io` / `dart:ffi` / `package:flutter/` / `studio_peer_io` 依赖，遇伪造 `directRtcAvailable: true` 严格抛 `StudioException('DIRECT_RTC_POLICY_DISABLED')`。
3. **Batch 9（`1bda16ca`，审查中）**：`packages/studio_peer_io/lib/compute_live_event_emitter.dart` 提供 `ComputeLiveEventEmitter`，将 `ComputeScheduleLiveBridge` 每次状态迁移广播为 `Stream<Map<String, Object?>> liveEvents`。

### 1.2 本批要补齐的缺口
目前 `studio_peer_ui` 只有单帧 JSON 转换函数 `computeScheduleSnapshotFromLiveJson`，缺少面向所有平台宿主（Web / 桌面 / 移动）与 UI 自动刷新钩子（如 `studio_editor_ui` 即将接入的 `computeLiveEvents`）的**纯 Dart 流式消费器**：
- 订阅任意 `Stream<Map<String, Object?>>`（不引入 `studio_peer_io` 或 `dart:io`）；
- 对每帧 JSON 复用 `computeScheduleSnapshotFromLiveJson` 做 fail-closed 校验；
- 当收到伪造 `directRtcAvailable: true` 或非法结构时，**不崩溃、不污染最近一次有效快照 `currentSnapshot`**，记录 `lastError` 与 `rejectedEventCount` 并通过独立 `errors` 广播流暴露；
- 提供幂等 `close()` 取消上游订阅并关闭下游广播流，避免宿主切换会话或面板销毁时内存/监听泄漏。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（推荐）** | 在 `packages/studio_peer_ui/lib/compute_live_stream_consumer.dart` 新增纯 Dart `ComputeLiveStreamConsumer`，仅依赖 `dart:async`、`package:studio_contracts/studio_contracts.dart`、`compute_schedule_view_model.dart`、`compute_live_bridge_adapter.dart` | 零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io` 依赖；六端与纯 Dart 单测可直接复用；与 Batch 9 `ComputeLiveEventEmitter.liveEvents` 通过 `Stream<Map<String, Object?>>` 零耦合对接 | **采用** |
| 方案 B | 直接在 `studio_peer_ui` 导入 `ComputeLiveEventEmitter` | 会把 `studio_peer_io`（含 `dart:io`）硬耦合进纯视图模型层，破坏 Web 与零平台依赖约束 | 否决 |
| 方案 C | 在 `studio_editor_ui` 内部手写流解析与异常处理 | 会与跨端协议/不变量职责混杂，且触碰美术设计负责的 `studio_editor_ui` 目录 | 否决 |

---

## 3. 详细设计与接口契约

### 3.1 文件清单（编码阶段仅改 2 文件）
1. **新增**：`packages/studio_peer_ui/lib/compute_live_stream_consumer.dart`
2. **新增**：`packages/studio_peer_ui/test/compute_live_stream_consumer_20261218_test.dart`

（注：保持 `packages/studio_peer_ui/lib/studio_peer_ui.dart` 不变，因为该入口文件含 `dart:io` 与 Flutter `PeerPanel`；纯 Dart 消费者直接按文件导入 `package:studio_peer_ui/compute_live_stream_consumer.dart`，与 `compute_live_bridge_adapter.dart` 一致，确保零 `dart:io` / 零 Flutter 污染。）

### 3.2 核心类 `ComputeLiveStreamConsumer`

```dart
final class ComputeLiveStreamConsumer {
  ComputeLiveStreamConsumer({
    Stream<Map<String, Object?>>? source,
    ComputeSessionScheduleSnapshot? initialSnapshot,
  });

  /// 最近一次通过 fail-closed 校验的不可变快照；尚未收到合法事件且无初始值时为 null。
  ComputeSessionScheduleSnapshot? get currentSnapshot;

  /// 最近一次校验拒绝的 StudioException（合法事件到来后清零为 null）。
  StudioException? get lastError;

  /// 成功解析并采纳的事件总数。
  int get acceptedEventCount;

  /// 被 fail-closed 拒绝的事件总数（如 DIRECT_RTC_POLICY_DISABLED、COMPUTE_LIVE_SNAPSHOT_INVALID）。
  int get rejectedEventCount;

  /// 是否已调用 close()。
  bool get isClosed;

  /// 合法快照广播流。
  Stream<ComputeSessionScheduleSnapshot> get snapshots;

  /// 被拒绝事件的错误广播流（不会以 unhandled error 中断 snapshots）。
  Stream<StudioException> get errors;

  /// 同步喂入单帧原始 JSON（既供内部 Stream 订阅调用，也便于宿主同步推入首帧）。
  /// 若已 close() 则直接返回 false；合法返回 true，非法则保留旧 currentSnapshot 并返回 false。
  bool ingestRawJson(Map<String, Object?> liveJson);

  /// 幂等关闭：取消上游 StreamSubscription 并关闭 snapshots / errors 广播流。
  Future<void> close();
}
```

### 3.3 不变量与边界规则
1. **严格 fail-closed**：`ingestRawJson` 内部复用 `computeScheduleSnapshotFromLiveJson(liveJson)`；捕获 `StudioException`（包括 `DIRECT_RTC_POLICY_DISABLED` 与 `COMPUTE_LIVE_SNAPSHOT_INVALID`）后：
   - 保持 `currentSnapshot` 为上次合法值不变；
   - `rejectedEventCount += 1`、`lastError = error`；
   - 若未关闭则向 `errors` 广播该 `StudioException`；
   - 返回 `false`。
2. **合法恢复**：下一帧合法 JSON 到来时更新 `currentSnapshot`、`acceptedEventCount += 1`、`lastError = null`，向 `snapshots` 广播新快照并返回 `true`。
3. **幂等销毁**：`close()` 可重复调用；关闭后再调用 `ingestRawJson` 或上游发来延迟事件均静默忽略，不抛 `Bad state: Cannot add new events after calling close`。
4. **上游错误隔离**：若上游 `source` 发出异步错误对象：若为 `StudioException` 则记入 `lastError`/`rejectedEventCount` 并广播到 `errors`；否则包装为 `StudioException('COMPUTE_LIVE_STREAM_ERROR', error.toString())`，绝不产生未捕获异常。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | 正常生命周期流消费 | 依次推送 standalone → coordinator(`peerOffload`) → 任务 `running`/`completed` → 断线 `localFallback` 四帧 JSON，`snapshots` 顺序发出 4 个合法 `ComputeSessionScheduleSnapshot`，`currentSnapshot` 与 `acceptedEventCount == 4`、`rejectedEventCount == 0`、`lastError == null` 完全匹配 |
| T2 | 伪造 `directRtcAvailable: true` 与畸形帧 fail-closed 隔离 | 先推 1 帧合法快照，再推 `directRtcAvailable: true` 帧与缺 `sessionId` 帧：确认 `currentSnapshot` 保持第 1 帧不被污染、`rejectedEventCount == 2`、`errors` 依次收到 `DIRECT_RTC_POLICY_DISABLED` 与 `COMPUTE_LIVE_SNAPSHOT_INVALID`；再推 1 帧合法快照后 `lastError` 自动清零且恢复更新 |
| T3 | 幂等 `close()` 与关闭后静默停发 | 调用 `await consumer.close()` 两次无异常；关闭后上游继续发送或手动 `ingestRawJson` 均返回 `false`、不新增计数、不向已关闭流写入 |

验证命令（编码阶段执行）：
- `rg "dart:io|dart:ffi|package:flutter/|studio_peer_io|studio_editor_ui" packages/studio_peer_ui/lib/compute_live_stream_consumer.dart`（必须零命中）
- `PATH="/workspace/toolchains/flutter/bin:$PATH" dart analyze packages/studio_peer_ui/lib/compute_live_stream_consumer.dart packages/studio_peer_ui/test/compute_live_stream_consumer_20261218_test.dart`（必须 0 issues）
- `PATH="/workspace/toolchains/flutter/bin:$PATH" dart test packages/studio_peer_ui/test/compute_live_stream_consumer_20261218_test.dart packages/studio_peer_ui/test/compute_live_bridge_adapter_20261218_test.dart`（全部通过）

---

## 5. 红线与队友协调边界
- **不改**：`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、任何 C++ / native 代码、任何已有冻结测试。
- **不越界**：不触碰 `packages/studio_editor_ui/`（美术设计负责，Batch 6 Slice 3 可直接按本契约消费 `ComputeLiveStreamConsumer`）、不触碰字幕导出/音频/编辑器命令逆操作路径。
- **网络策略**：严守 `directRtcAvailable == false`，不重试或绕过直接 RTC。
- **流程纪律**：四家互审通过前不编码；不推送、不合入 `main`、不 force-push。

---

## 6. 自审清单

| 检查项 | 结果 |
| --- | --- |
| 是否存在 TBD / TODO / 占位描述？ | 否，所有类名、方法签名、错误码、测试用例与验证命令已写实 |
| 是否复用既有 Batch 8 `computeScheduleSnapshotFromLiveJson` 避免重复校验逻辑？ | 是 |
| 是否零 `dart:io` / `dart:ffi` / `package:flutter/` / `studio_peer_io` 依赖？ | 是 |
| 是否触碰其他助手目录或 schema v9 / `LICENSE.core`？ | 否 |
| 是否保持 Linux 本地实测与 `directRtcAvailable == false` 诚实口径？ | 是 |
| 本次提交是否零产品代码？ | 是，仅新增本文档 |
