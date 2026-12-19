# UI Batch 35 纯文档规划：多端诊断车队摘要页内状态条（`CrossDeviceFleetDiagnosticsStrip`）

- **日期 / 基线**：2026-12-19 / `27ca134c`（已含 UI Batch 34 `5e8375d0`、XD10 Batch 32 `830957f6`、PEC G35 `27ca134c`）
- **责任域**：美术设计（`packages/studio_editor_ui/` 纯 Flutter UI 接入，不改动 `packages/studio_peer_ui/` 聚合器实现与协议）
- **验证口径**：仅限云端 Linux 本机 Flutter Widget / 单测口径；不宣称 Web/macOS/Windows/iOS/Android 六端真机验收；`directRtcAvailable == false`（直接 RTC 不可用，托管网络策略）永久锁定。

---

## 1. 目标与背景
`global-art-ui-gap-audit-20261219.md` P0–P2 全 10 项已全部合入主线（`5e8375d0`）。XD10 Batch 32（`830957f6`）刚刚在 `packages/studio_peer_ui/lib/compute_session_diagnostics_fleet_aggregator.dart` 落地纯 Dart Web 安全 `ComputeSessionDiagnosticsFleetAggregator` 与 `ComputeSessionDiagnosticsFleetSummary`，但产品主壳 `CrossDeviceDispatchDiagnosticsDock` 尚未将其接入为页内可视化状态条。

本批（UI Batch 35）按「已实现能力直接接入产品壳、页内零弹窗、统一 `WorkbenchStateView` 状态规范与 `EditingBayTokens` 暗色剪辑台视觉语言」原则，补齐第 12 条跨端诊断状态条 `CrossDeviceFleetDiagnosticsStrip`。

---

## 2. 方案对比

| 方案 | 做法 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（推荐）** | 新增纯 Flutter `packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`（消费 `ComputeSessionDiagnosticsFleetSummary`），在 `CrossDeviceDiagnosticsData` 增加可选字段 `fleetSummary` 并于 `CrossDeviceDispatchDiagnosticsDock` 内挂载；无数据或 `fleetHealth == empty` 时复用 `WorkbenchStateView.empty` | 零破坏既有 11 条诊断条与全部调用方；复用 Batch 34 `WorkbenchStateView`；不碰 `studio_peer_ui/` 与 barrel | 需在单测中覆盖 `null` / `empty` / `healthy` / `degraded`（含 `policyViolationCount > 0`、`clockSkewed`、`stale`、`receiverClosed`）与窄宽双视口 | **采纳** |
| **方案 B** | 在 `CrossDeviceDispatchDiagnosticsDock` 内直接把车队摘要写死成大段内联代码 | 少 1 个文件 | `cross_device_dispatch_diagnostics_dock.dart` 膨胀、难以独立复测与复用 | 拒绝 |
| **方案 C** | 修改 `studio_peer_ui` 为 `ComputeSessionDiagnosticsFleetSummary` 增加 Flutter 渲染方法 | 看似集中 | 破坏 `studio_peer_ui` 纯 Dart Web 安全边界且越界触碰跨端助手域 | 拒绝 |

---

## 3. 详细设计与交互规范（方案 A）

### 3.1 新增组件：`CrossDeviceFleetDiagnosticsStrip`
路径：`packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`

- **输入参数**：
  - `final ComputeSessionDiagnosticsFleetSummary? summary;`
  - `final bool initiallyExpanded;`（默认 `false`，页内折叠/展开按钮 `>= 48×48dp`）
- **状态与视觉呈现（全量 `EditingBayTokens`，零硬编码 `Color(0x...)`）**：
  1. **诚实锁定标识**：永久展示 `直接 RTC 不可用（托管网络策略）`（对应 `summary.directRtcAvailable == false`）与 `仅限云端 Linux 本机验证`，不可关闭。
  2. **空态（`summary == null` 或 `summary.fleetHealth == ComputeSessionFleetHealth.empty`）**：直接渲染 `WorkbenchStateView.empty(title: '暂无多端车队诊断摘要', detail: ..., compact: true)`，绝不伪造节点或心跳数据。
  3. **车队健康双通道徽章（图标 + 语义文案）**：
     - `healthy`：`statusOk` + `正常`
     - `degraded`：`statusError` + `降级`（若 `policyViolationCount > 0`，额外显式渲染 `WorkbenchStateView.error` 风格违例告警胶囊 `POLICY_VIOLATION` 与 `违例节点: N`，绝不静默吞掉 `directRtcAvailable == true` 伪造申报；若 `receiverClosed == true`，显式展示 `接收器已关闭`）
  4. **汇总指标行（`Wrap` 自适应折行，零溢出）**：
     - `会话 ID`（`sessionId`）、`在线/过期/时钟偏移`（`freshPeerCount` / `stalePeerCount` / `clockSkewedPeerCount` / `totalPeerCount`）、`信封接收/拒绝`（`acceptedEnvelopeCount` / `rejectedEnvelopeCount`）、`SHA-256 摘要前 12 位`（`summaryDigest` 截取展示并标注完整摘要可读）。
  5. **页内可展开节点明细列表（`>= 48×48dp` 触控按钮，零弹窗）**：
     - 按 `summary.peers` 既有 `senderPeerId` 字典序逐行渲染 `senderPeerId`、`seq #N`、`ageMs`、`liveness`（`fresh` / `stale` / `clockSkewed` 双通道徽章）、`hasPolicyViolation` 警示标与 `snapshotDigest` 短码。
     - 同步提供可选页内状态筛选胶囊（`全部` / `异常`，均 `>= 48×48dp`），方便多节点时快速聚焦 `stale` / `clockSkewed` / `hasPolicyViolation` 节点。

### 3.2 最小无破坏挂载：`CrossDeviceDispatchDiagnosticsDock`
路径：`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`

- 在 `CrossDeviceDiagnosticsData` 增加可选字段 `final ComputeSessionDiagnosticsFleetSummary? fleetSummary;`（默认 `null`，兼容全部既有构造方）。
- 在 `CrossDeviceDispatchDiagnosticsDock` 的可展开诊断条列表中新增挂载 `CrossDeviceFleetDiagnosticsStrip(summary: data.fleetSummary)`（同时更新 `hasAny` 判定纳入 `fleetSummary != null`）。

---

## 4. 严格先红后绿 TDD 与验证计划
新增测试：`packages/studio_editor_ui/test/cross_device_fleet_diagnostics_strip_20261219_test.dart`

- **T1（空态与诚实锁）**：`summary == null` 与 `fleetHealth == empty` 均渲染 `WorkbenchStateView.empty`、零伪造节点，并保留不可关闭的 `直接 RTC 不可用（托管网络策略）` 标识；覆盖 `390×844` 与 `1280×800` 零溢出。
- **T2（健康车队与页内展开/筛选）**：基于真实 `ComputeSessionDiagnosticsFleetAggregator.aggregate(...)` 构造多节点 `healthy` 摘要，验证计数、`summaryDigest` 前缀、展开按钮 `>= 48×48dp`、按 `senderPeerId` 字典序渲染全部节点、以及页内 `异常` 筛选空态收敛。
- **T3（降级与策略违例 fail-closed 透出）**：构造含 `stale`、`clockSkewed`、`receiverClosed == true` 及 `directRtcAvailable: true` 伪造节点（`policyViolationCount == 1`、`fleetHealth == degraded`）的摘要，验证 UI 显式呈现 `降级`、`POLICY_VIOLATION`、`接收器已关闭` 与 `直接 RTC 不可用（托管网络策略）`，零弹窗。
- **T4（主壳 Dock 挂载回归 + 静态门禁）**：验证 `CrossDeviceDispatchDiagnosticsDock(data: CrossDeviceDiagnosticsData(fleetSummary: ...))` 页内挂载无回归；静态门禁扫描零命中 `dart:io`、`dart:ffi`、`package:studio_sdk/studio_sdk.dart`、`Color(0x`、`showDialog`、`AlertDialog`、`\bDialog\b`、`showModalBottomSheet`、`package:flutter/material.dart`、`DateTime.now`、`Timer.`；`dart analyze` 0 issues；回归 `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`、`workbench_state_view_20261219_test.dart`、`strip_editing_bay_tokens_conformance_20261219_test.dart` 全绿。

---

## 5. 边界与不变量（自审清单）
- [x] 纯文档规划阶段零代码、未推送、`remote.origin.pushurl = DISABLED`；
- [x] 零触碰 `packages/studio_peer_ui/`（只读消费 Batch 32 公开类型）、`packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel、`EditingBayTokens` 数值、`studio_document/`、`studio_sdk/`、`native/`、音频/字幕域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；
- [x] 全量 `package:material_ui/material_ui.dart` + `Color(EditingBayTokens.*)`，全部交互按钮 `>= 48×48dp`，页内完成零弹窗；
- [x] 诚实声明仅限云端 Linux 本机 Flutter Widget/单测口径，`directRtcAvailable == false` 永久锁定。

---

## 6. 修改记录
- **R1（2026-12-19 初稿自审）**：对照最新主线 `27ca134c` 核实 `ComputeSessionDiagnosticsFleetSummary` 与 `ComputePeerDiagnosticsSummary` 全部公开字段及 `CrossDeviceDispatchDiagnosticsDock` 构造签名，确认可直接复用 Batch 34 `WorkbenchStateView.empty` 与 `EditingBayTokens`，零触碰 barrel 与跨端实现，提交四方审阅。
- **R2（2026-12-19 编码验收）**：按齐 4/4 通过的规划（`e26703fb`）基于最新主线 `27ca134c` 完成严格先红后绿 TDD（`RED_EXIT=1` → GREEN 4 份测试套件 **14/14 全绿**）；`STATIC_GATE_0_HITS`、`dart analyze`（3 个新增/改动 `.dart` 文件）`No issues found!`，零触碰 `packages/studio_peer_ui/`、`studio_editor_ui.dart` barrel 与任何跨领域/冻结范围。
