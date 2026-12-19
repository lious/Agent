# XD10 Batch 30 纯文档规划：纯 Dart Web 安全 `ComputeSessionDiagnosticsWireCodec` 跨端诊断信封编解码与防篡改验真（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，已完成自我审核，待四方审阅齐 4/4 后再基于届时最新主线进入先红后绿 TDD 编码）。
> **基线**：`af3285f9`（`feat/studio-foundation-20261125`）。隔离工作区 `/workspace/studio-xd10-batch30-diagnostics-wire-codec-plan-20261219`，分支 `xd10/batch30-diagnostics-wire-codec-plan-20261219`，`remote.origin.pushurl = DISABLED`。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **诚实口径**：仅限云端 Linux 本机 Dart/Flutter 测试验证口径；直接 RTC 候选因托管网络策略保持不可用（`directRtcAvailable == false`），`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`，**不宣称**六端真机验收完成或预览导出整体一致。

---

## 1. 现状与缺口（基于 `af3285f9` 实码核实）

1. **已完成链路**：
   - `packages/studio_peer_ui/lib/compute_session_diagnostics_adapter.dart:101–312` 已能将 `ComputeSessionCoordinator` 与 `ComputeSessionTelemetryInputs` 投影为不可变 `ComputeSessionDiagnosticsSnapshot`（schema `studio.computeSessionDiagnosticsSnapshot.v1`），并按 `canonicalPayload` 计算 `crypto.sha256` 摘要 `snapshotDigest`；
   - Batch 29（`e27502bb` 在审）已补齐纯 Dart 增量遥测发布器 `ComputeSessionTelemetryEmitter`。
2. **缺口**：
   - 协调者将 `ComputeSessionDiagnosticsSnapshot.toJson()` 通过 LAN TLS / WebSocket / 中继发往同会话其他终端（Web/桌面/iOS/Android）时，接收端尚无对应的**跨端信封编解码与防篡改验真器**：无法在纯 Dart Web 安全边界内统一校验信封 schema、单调序号防重放、跨会话隔离、三项诚实硬锁（`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`）及 `crypto.sha256` 载荷防篡改。

---

## 2. 方案对比与选型

| 方案 | 做法 | 优缺点 | 结论 |
|---|---|---|---|
| **方案 A（选定）** | 新增纯 Dart Web 安全独立子库 `packages/studio_peer_ui/lib/compute_session_diagnostics_wire_codec.dart`，定义 `ComputeSessionDiagnosticsWireEnvelope`（schema `studio.computeSessionDiagnosticsWireEnvelope.v1`）、`ComputeSessionDiagnosticsWireDecodeResult`（显式 `ok`/`errorCode`）与 `ComputeSessionDiagnosticsWireCodec`（`encode` + `decodeAndVerify`），按 `compute_session_diagnostics_adapter.dart:281–310` 规范载荷顺序重算 `crypto.sha256` 比对 `snapshotDigest`。 | 零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.`，Web 与各端共用；与在审 Batch 29（`compute_session_telemetry_emitter.dart`）、P2-1 UI Batch 32（`studio_editor_ui/`）及 PEC G33/G34（`studio_document/` + `studio_sdk/`）零文件冲突。 | **采用** |
| 方案 B | 直接在 `compute_session_diagnostics_adapter.dart` 追加网络信封逻辑。 | 会放大既有适配器文件职责，并把传输信封序号/发送端元数据耦合进纯投影模型。 | 拒绝 |

---

## 3. 详细设计与边界（仅编码阶段修改，本提交零代码）

### 3.1 新增 `packages/studio_peer_ui/lib/compute_session_diagnostics_wire_codec.dart`
- 纯 Dart Web 安全子库，仅导入 `dart:convert`、`package:crypto/crypto.dart` 与 `compute_session_diagnostics_adapter.dart`；
- 核心类型与 API：
  - `ComputeSessionDiagnosticsWireEnvelope`（`static const String schemaId = 'studio.computeSessionDiagnosticsWireEnvelope.v1'`）：不可变信封，字段为 `schemaVersion`、`sessionId`、`senderPeerId`、`sequenceNumber`（`>= 1`）、`emittedAtMs`（`>= 0`）、`snapshotDigest`、`snapshotJson`（只读深拷贝 Map），提供 `toJson()`；
  - `ComputeSessionDiagnosticsWireDecodeResult`：`bool get isValid`、`ComputeSessionDiagnosticsWireEnvelope? envelope`、`String? errorCode`、`String? reason`；
  - `ComputeSessionDiagnosticsWireCodec.encode({required ComputeSessionDiagnosticsSnapshot snapshot, required String senderPeerId, required int sequenceNumber, required int emittedAtMs})`：入参 Fail-Closed 校验（`senderPeerId.trim().isNotEmpty`、`sequenceNumber >= 1`、`emittedAtMs >= 0`），非法抛 `ArgumentError`；
  - `ComputeSessionDiagnosticsWireCodec.decodeAndVerify(Map<String, Object?> raw, {String? expectedSessionId, int? lastAcceptedSequenceNumber})`：Fail-Closed 逐项验真并返回确定性错误码：
    1. `INVALID_ENVELOPE_SCHEMA`：信封 `schemaVersion` 非 `studio.computeSessionDiagnosticsWireEnvelope.v1` 或快照 `schemaVersion` 非 `studio.computeSessionDiagnosticsSnapshot.v1`；
    2. `INVALID_SNAPSHOT_PAYLOAD`：缺必填字段、类型不符、空 `senderPeerId`/`sessionId`、负 `emittedAtMs` 或任意负计数；
    3. `DIRECT_RTC_POLICY_DISABLED`：伪造 `directRtcAvailable != false`；
    4. `UNVERIFIED_PLATFORM_CLAIM_REJECTED`：伪造 `verifiedOnLinuxOnly != true` 或 `sixPlatformHardwareVerified != false`；
    5. `SESSION_ID_MISMATCH`：信封 `sessionId != snapshot.sessionId`，或与 `expectedSessionId` 不一致；
    6. `STALE_OR_REPLAYED_SEQUENCE`：`sequenceNumber < 1` 或 `lastAcceptedSequenceNumber != null && sequenceNumber <= lastAcceptedSequenceNumber`；
    7. `SNAPSHOT_DIGEST_MISMATCH`：按 `compute_session_diagnostics_adapter.dart:281–310` 规范键序重算 `crypto.sha256` 与信封/快照 `snapshotDigest` 不一致（任何单字段篡改均被捕获）。

### 3.2 明确零触碰清单
- `packages/studio_peer_ui/lib/studio_peer_ui.dart` barrel、`compute_session_diagnostics_adapter.dart`、`compute_session_telemetry_emitter.dart`、`packages/studio_peer_io/`、`packages/studio_editor_ui/`、`packages/studio_document/`、`packages/studio_sdk/`、`native/`、`apps/studio_demo/`；
- 字幕导出域、音频域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试。

---

## 4. TDD 验收矩阵（严格先红后绿，仅限云端 Linux 本机 Dart/Flutter 测试口径）

新增测试文件：`packages/studio_peer_ui/test/compute_session_diagnostics_wire_codec_20261219_test.dart`
- **T1（编码-JSON 往返-解码验真闭环）**：由真实 `ComputeSessionCoordinator` + `ComputeSessionDiagnosticsAdapter.project(...)` 生成快照，经 `encode` → `jsonEncode` → `jsonDecode` → `decodeAndVerify(expectedSessionId: ..., lastAcceptedSequenceNumber: 0)`，断言 `isValid == true`、所有字段与 `snapshotDigest` 精确一致且三项诚实锁保持不变。
- **T2（防篡改与伪造诚实锁 Fail-Closed 拒绝）**：篡改 `onlinePeerCount` 返回 `SNAPSHOT_DIGEST_MISMATCH`；伪造 `directRtcAvailable: true` 返回 `DIRECT_RTC_POLICY_DISABLED`；伪造 `sixPlatformHardwareVerified: true` 或 `verifiedOnLinuxOnly: false` 返回 `UNVERIFIED_PLATFORM_CLAIM_REJECTED`。
- **T3（跨会话隔离、重放/乱序序号与非法 Schema 拒绝）**：跨会话 `expectedSessionId` 不匹配返回 `SESSION_ID_MISMATCH`；重放/倒退 `sequenceNumber <= lastAcceptedSequenceNumber` 返回 `STALE_OR_REPLAYED_SEQUENCE`；未知 `schemaVersion` 返回 `INVALID_ENVELOPE_SCHEMA`；缺字段或负 `emittedAtMs` 返回 `INVALID_SNAPSHOT_PAYLOAD`。
- **T4（编码端入参防御与不可变性）**：空 `senderPeerId`、`sequenceNumber <= 0`、`emittedAtMs < 0` 抛 `ArgumentError`；修改外部 `raw` Map 不影响已解码 `envelope.snapshotJson`。
- **T5（静态门禁与回归）**：新增文件 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.` **0 命中**；`dart analyze` 2 文件 **`No issues found!`**；回归 `compute_session_diagnostics_adapter_test.dart`。

---

## 5. 自审清单

- [x] 已核实 `compute_session_diagnostics_adapter.dart:281–310` 规范载荷键序与 `crypto.sha256` 摘要算法，零虚构字段。
- [x] 纯 Dart Web 安全，直接 RTC 保持不可用，不宣称六端真机或预览导出整体一致。
- [x] 与 XD10 Batch 29（`e27502bb`）、UI Batch 32（`6209ae8d`）、PEC G33/G34、barrel、schema v9 与冻结测试零文件冲突。
- [x] 本提交纯文档、零代码、`push=DISABLED`、未推送。

---

## 6. 修改记录

- **R1（2026-12-19 规划初版）**：基于 `af3285f9` 起草 XD10 Batch 30 纯文档规划，新增纯 Dart Web 安全 `ComputeSessionDiagnosticsWireCodec` 跨端诊断信封编解码与防篡改验真器，送四方审阅。
- **R2（2026-12-19 编码交付与先红后绿 TDD 实证）**：四方规划审阅齐 4/4 ✅（啾啾、字幕导出、音频、美术设计）后，基于最新主线 `a23838ea` 在隔离工作区 `/workspace/studio-xd10-batch30-diagnostics-wire-codec-code-20261219`（分支 `xd10/batch30-diagnostics-wire-codec-code-20261219`，`push=DISABLED`）执行先红后绿 TDD：
  - **RED**：先落盘 `packages/studio_peer_ui/test/compute_session_diagnostics_wire_codec_20261219_test.dart`（T1–T4），在实现文件不存在时先红报错（`No such file or directory`）；
  - **GREEN**：新增纯 Dart Web 安全 `packages/studio_peer_ui/lib/compute_session_diagnostics_wire_codec.dart`（`ComputeSessionDiagnosticsWireErrorCode`、`ComputeSessionDiagnosticsWireEnvelope`、`ComputeSessionDiagnosticsWireDecodeResult`、`ComputeSessionDiagnosticsWireCodec`）；
  - **T5 静态门禁**：2 个新增 `.dart` 文件对 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.` **0 命中**；
  - **`dart analyze`**：2 个新增 `.dart` 文件 **`No issues found!`**；
  - **`flutter test --no-pub`**（本批 T1–T4 + `compute_session_diagnostics_adapter_test.dart` T1–T8 + `compute_session_telemetry_emitter_20261219_test.dart` T1–T4）：**16/16 全绿**（仅限云端 Linux 本机 Dart/Flutter 测试口径，不宣称六端真机验收或预览导出整体一致）。
