# XD10 Batch 31 纯文档规划：纯 Dart Web 安全 `ComputeSessionDiagnosticsRemoteReceiver` 同会话多端远端诊断接收与按发送端防重放缓存（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，已完成自我审核，待四方审阅齐 4/4 且 XD10 Batch 30 `b3ba4925` 合入主线后，再基于届时最新主线开独立编码分支进入先红后绿 TDD 编码）。
> **基线**：`55f592a2`（`feat/studio-foundation-20261125`）。隔离工作区 `/workspace/studio-xd10-batch31-diagnostics-remote-receiver-plan-20261219`，分支 `xd10/batch31-diagnostics-remote-receiver-plan-20261219`，`remote.origin.pushurl = DISABLED`。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **前置依赖**：依赖 XD10 Batch 30（`b3ba4925`，`ComputeSessionDiagnosticsWireCodec`，当前 3/4 ✅ 待合入）合入主线后，基于含 Batch 30 的最新主线开编码分支。
> **诚实口径**：仅限云端 Linux 本机 Dart/Flutter 测试验证口径；直接 RTC 候选因托管网络策略保持不可用（`directRtcAvailable == false`），`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`，**不宣称**六端真机验收完成或预览导出整体一致。

---

## 1. 现状与缺口（基于 `55f592a2` 与在审 Batch 30 `b3ba4925` 核实）

1. **已完成链路**：
   - `ComputeSessionDiagnosticsAdapter`（Batch 25）负责将本地 `ComputeSessionCoordinator` 投影为带 `sha256` 摘要的不可变快照；
   - `ComputeSessionTelemetryEmitter`（Batch 29，已合入 `a23838ea`）负责本地增量遥测发布；
   - `ComputeSessionDiagnosticsWireCodec`（Batch 30 `b3ba4925`，3/4 ✅ 在审）负责无状态单帧跨端诊断信封编解码与 7 类确定性 Fail-Closed 验真。
2. **缺口**：
   - 同会话内的接收端（Web / 桌面 macOS·Windows·Linux / iOS / Android）会连续收到来自一个或多个远端节点（`senderPeerId`）的诊断信封。目前尚无**纯 Dart Web 安全的有状态接收缓存器**：
     - 缺少按 `senderPeerId` 独立维护的单调高水位序号表（避免不同发送端序号相互干扰，同时防止任意发送端重放/乱序旧包）；
     - 缺少按 `senderPeerId` 缓存最新已验真 `ComputeSessionDiagnosticsWireEnvelope` 的不可变视图、失败拒绝统计（`rejectedEnvelopeCount`、`lastRejectionErrorCode`、`lastRejectionReason`）以及向各端 UI 广播状态变化的纯 Dart `Stream`。

---

## 2. 方案对比与选型

| 方案 | 做法 | 优缺点 | 结论 |
|---|---|---|---|
| **方案 A（选定）** | 新增纯 Dart Web 安全独立子库 `packages/studio_peer_ui/lib/compute_session_diagnostics_remote_receiver.dart`，定义不可变状态快照 `ComputeSessionDiagnosticsRemoteState` 与有状态接收器 `ComputeSessionDiagnosticsRemoteReceiver`（内部复用 `ComputeSessionDiagnosticsWireCodec.decodeAndVerify`，按 `senderPeerId` 维护高水位序号与最新已验真信封，提供广播流 `states`、`ingestWireMap`、`evictSender`、`close`）。 | 零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.`，Web 与各端共用；与 Batch 30、P2-2 UI Batch 33（`e3f95df3`）、PEC G33/G34 零文件冲突。 | **采用** |
| 方案 B | 把接收端多发送端状态表塞进 `ComputeSessionDiagnosticsWireCodec`。 | 会污染无状态编解码器职责，使纯函数验真变成有状态单例或隐式状态。 | 拒绝 |

---

## 3. 详细设计与边界（仅编码阶段修改，本提交零代码）

### 3.1 新增 `packages/studio_peer_ui/lib/compute_session_diagnostics_remote_receiver.dart`
- 纯 Dart Web 安全子库，仅导入 `dart:async` 与 `compute_session_diagnostics_wire_codec.dart`；
- 核心类型与 API：
  - `ComputeSessionDiagnosticsRemoteState`（不可变）：
    - `String sessionId`
    - `Map<String, ComputeSessionDiagnosticsWireEnvelope> latestBySender`（只读 `Map.unmodifiable`）
    - `Map<String, int> highWaterSequenceBySender`（只读 `Map.unmodifiable`）
    - `int acceptedEnvelopeCount`
    - `int rejectedEnvelopeCount`
    - `String? lastRejectionErrorCode`
    - `String? lastRejectionReason`
    - `bool get isClosed`
  - `ComputeSessionDiagnosticsRemoteReceiver({required String sessionId})`：
    - 构造时 Fail-Closed 校验 `sessionId.trim().isNotEmpty`，非法抛 `ArgumentError`；
    - `ComputeSessionDiagnosticsRemoteState get state`：当前不可变状态；
    - `Stream<ComputeSessionDiagnosticsRemoteState> get states`：广播流（`StreamController.broadcast()`）；
    - `ComputeSessionDiagnosticsWireDecodeResult ingestWireMap(Map<String, Object?> raw)`：
      - 若已 `close()`，返回 Fail-Closed 拒绝（`errorCode: 'RECEIVER_CLOSED'`），不修改状态、不发射事件；
      - 先从 `raw['senderPeerId']` 提取已存在发送端高水位序号 `lastSeq = _highWaterSequenceBySender[senderPeerId]`，调用 `ComputeSessionDiagnosticsWireCodec.decodeAndVerify(raw, expectedSessionId: sessionId, lastAcceptedSequenceNumber: lastSeq)`；
      - 验真通过：更新 `_latestBySender[sender]` 与 `_highWaterSequenceBySender[sender] = envelope.sequenceNumber`，`acceptedEnvelopeCount += 1`，仅在 `hasListener` 时推送新状态；
      - 验真失败：不污染 `_latestBySender` 与 `_highWaterSequenceBySender`，`rejectedEnvelopeCount += 1` 并记录 `lastRejectionErrorCode` / `lastRejectionReason`，仅在 `hasListener` 时推送新状态；
    - `bool evictSender(String senderPeerId, {bool preserveReplayWatermark = true})`：
      - 节点离线时移除 `_latestBySender[senderPeerId]`；默认 `preserveReplayWatermark = true` 保留其高水位序号防止离线后旧包重放；已关闭时返回 `false`；
    - `Future<void> close()`：幂等关闭流并标记 `isClosed = true`。

### 3.2 明确零触碰清单
- `packages/studio_peer_ui/lib/studio_peer_ui.dart` barrel、`compute_session_diagnostics_adapter.dart`、`compute_session_telemetry_emitter.dart`、`compute_session_diagnostics_wire_codec.dart`、`packages/studio_peer_io/`、`packages/studio_editor_ui/`、`packages/studio_document/`、`packages/studio_sdk/`、`native/`、`apps/studio_demo/`；
- 字幕导出域、音频域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试。

---

## 4. TDD 验收矩阵（严格先红后绿，仅限云端 Linux 本机 Dart/Flutter 测试口径）

新增测试文件：`packages/studio_peer_ui/test/compute_session_diagnostics_remote_receiver_20261219_test.dart`
- **T1（多发送端隔离接收与流广播）**：同一会话内 `peer-a`（seq 1→2）与 `peer-b`（seq 1）交替入站，`latestBySender` 与 `highWaterSequenceBySender` 按发送端独立更新且不互相干扰，`states` 广播流收到对应不可变快照，`acceptedEnvelopeCount == 3`。
- **T2（按发送端防重放、防篡改与跨会话 Fail-Closed 隔离）**：重放 `peer-a` seq 2 返回 `STALE_OR_REPLAYED_SEQUENCE`；篡改载荷返回 `SNAPSHOT_DIGEST_MISMATCH`；伪造 `directRtcAvailable: true` 返回 `DIRECT_RTC_POLICY_DISABLED`；跨会话包返回 `SESSION_ID_MISMATCH`；所有拒绝均不污染 `latestBySender` 与高水位序号，且精确递增 `rejectedEnvelopeCount` 并记录 `lastRejectionErrorCode`。
- **T3（离线摘除与防离线后重放）**：`evictSender('peer-a')` 移除 `latestBySender['peer-a']` 且默认保留高水位序号，随后重放 `peer-a` seq 2 仍被 `STALE_OR_REPLAYED_SEQUENCE` 拒绝，而 `peer-a` seq 3 正常恢复接入。
- **T4（构造入参防御、只读不可变性与幂等 `close()`）**：空 `sessionId` 抛 `ArgumentError`；`state.latestBySender` / `state.highWaterSequenceBySender` 拒绝外部修改；`close()` 幂等，关闭后 `ingestWireMap` 返回 `RECEIVER_CLOSED` 且不修改状态。
- **T5（静态门禁与回归）**：新增文件 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.` **0 命中**；`dart analyze` 2 文件 **`No issues found!`**；回归 `compute_session_diagnostics_wire_codec_20261219_test.dart`、`compute_session_diagnostics_adapter_test.dart` 与 `compute_session_telemetry_emitter_20261219_test.dart`。

---

## 5. 自审清单

- [x] 仅依赖 Batch 30 `ComputeSessionDiagnosticsWireCodec` 已定稿公开接口，零虚构字段。
- [x] 纯 Dart Web 安全，直接 RTC 保持不可用，不宣称六端真机或预览导出整体一致。
- [x] 与 Batch 30（`b3ba4925`）、P2-2 UI Batch 33（`e3f95df3`）、PEC G33/G34、barrel、schema v9 与冻结测试零文件冲突。
- [x] 本提交纯文档、零代码、`push=DISABLED`、未推送。

---

## 6. 修改记录

- **R1（2026-12-19 规划初版）**：基于 `55f592a2` 起草 XD10 Batch 31 纯文档规划，新增纯 Dart Web 安全 `ComputeSessionDiagnosticsRemoteReceiver` 同会话多端远端诊断接收与按发送端防重放缓存，送四方审阅。
- **R2（2026-12-19 编码交付与先红后绿 TDD 实证）**：四方规划审阅齐 4/4 ✅（音频、啾啾、美术设计、字幕导出）且 Batch 30（`b3ba4925`）合入主线 **`56725be7`** 后，在隔离工作区 `/workspace/studio-xd10-batch31-diagnostics-remote-receiver-code-20261219`（分支 `xd10/batch31-diagnostics-remote-receiver-code-20261219`，`push=DISABLED`）执行先红后绿 TDD：
  - **RED**：先落盘 `packages/studio_peer_ui/test/compute_session_diagnostics_remote_receiver_20261219_test.dart`（T1–T4），实现文件不存在时先红报错（`No such file or directory`）；
  - **GREEN**：新增纯 Dart Web 安全 `packages/studio_peer_ui/lib/compute_session_diagnostics_remote_receiver.dart`（`ComputeSessionDiagnosticsRemoteState`、`ComputeSessionDiagnosticsRemoteReceiver`）；
  - **T5 静态门禁**：新增 2 个 `.dart` 文件对 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.` **0 命中**（`T5_ZERO_HITS`）；
  - **`dart analyze`**：新增 2 文件 **`No issues found!`**；
  - **`flutter test --no-pub`**（本批 T1–T4 + Batch 30 T1–T4 + Batch 25 T1–T8 + Batch 29 T1–T4）：**20/20 全绿（`+20: All tests passed!`）**（仅限云端 Linux 本机 Dart/Flutter 测试口径，直接 RTC 保持不可用，不宣称六端真机验收或预览导出整体一致）。
