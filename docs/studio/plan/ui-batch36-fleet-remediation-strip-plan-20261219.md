# UI Batch 36 纯文档规划：多端车队处置计划页内接入（`CrossDeviceFleetDiagnosticsStrip` 消费 `ComputeSessionFleetRemediationPlan`）

- **日期 / 基线**：2026-12-19 / `0f315f27`（已含 UI Batch 35 `78215121`、XD10 Batch 33 `85ed65d0`、PEC G36 `0f315f27`）
- **责任域**：美术设计（`packages/studio_editor_ui/` 纯 Flutter UI 接入，只读消费 `packages/studio_peer_ui/lib/compute_session_diagnostics_fleet_remediation_planner.dart`，不改动 `studio_peer_ui/` 实现与跨端协议）
- **验证口径**：仅限云端 Linux 本机 Flutter Widget / 单测与静态门禁口径；不宣称 Web/macOS/Windows/iOS/Android 六端真机验收；`directRtcAvailable == false`（直接 RTC 不可用，托管网络策略）永久锁定。

---

## 1. 目标与背景
XD10 Batch 33（`85ed65d0`）已在 `packages/studio_peer_ui/lib/compute_session_diagnostics_fleet_remediation_planner.dart` 落地纯 Dart Web 安全 `ComputeSessionDiagnosticsFleetRemediationPlanner` 与 `ComputeSessionFleetRemediationPlan`（`studio.computeSessionFleetRemediationPlan.v1`）。产品主壳中的 `CrossDeviceFleetDiagnosticsStrip`（UI Batch 35，`78215121`）目前仅展示 Batch 32 的 `ComputeSessionDiagnosticsFleetSummary`，尚未将 Batch 33 的确定性处置计划接入页内。

本批（UI Batch 36）按「已实现能力直接接入产品壳、页内零弹窗、统一 `WorkbenchStateView` 状态规范与 `EditingBayTokens` 暗色剪辑台视觉语言」原则，将 `ComputeSessionFleetRemediationPlan` 页内接入 `CrossDeviceFleetDiagnosticsStrip` 与 `CrossDeviceDispatchDiagnosticsDock`。

---

## 2. 方案对比

| 方案 | 做法 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（推荐）** | 在现有 `CrossDeviceFleetDiagnosticsStrip` 内增补可选 `remediationPlan` 与 `onSelectAction`（均默认 `null`）：当 `summary != null && remediationPlan == null` 时以无状态 `const ComputeSessionDiagnosticsFleetRemediationPlanner().plan(summary)` 纯计算派生处置计划；当两者同时传入且 `remediationPlan.sourceSummaryDigest != summary.summaryDigest` 时页内显式透出 `摘要不匹配` 告警；同时在 `CrossDeviceDiagnosticsData` 增加可选 `fleetRemediationPlan`（默认 `null`）并传入 Dock | 与 Batch 35 零破坏兼容；在同卡片内把「车队诊断摘要 → 处置就绪态 → 确定性动作队列」形成闭环，无需再堆叠冗余独立条；零触碰 `studio_peer_ui/` 与 barrel | 需重点处理 Batch 33 边界：`fleetHealth == empty && receiverClosed == true` 时不得被纯空态遮盖 `rebuildReceiver` 严重动作 | **采纳** |
| **方案 B** | 在 `CrossDeviceDispatchDiagnosticsDock` 再新增一条独立 `CrossDeviceFleetRemediationStrip`（第 13 条） | 与 Batch 35 文件分离 | 用户需在两条诊断条间来回对照同一份 `sessionId` / `summaryDigest` 与节点违例，信息割裂且增加主壳纵向滚动负担 | 拒绝 |
| **方案 C** | 在 `studio_peer_ui` 为 `ComputeSessionFleetRemediationPlan` 增加 Flutter Widget 渲染方法 | 看似集中 | 破坏 `studio_peer_ui` 纯 Dart Web 安全边界且越界触碰跨端助手域 | 拒绝 |

---

## 3. 详细设计与交互规范（方案 A）

### 3.1 `CrossDeviceFleetDiagnosticsStrip` 增量契约
路径：`packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`

- **新增可选入参（全部向后兼容既有调用方）**：
  - `final ComputeSessionFleetRemediationPlan? remediationPlan;`（默认 `null`）
  - `final bool initiallyRemediationExpanded;`（默认 `false`）
  - `final ValueChanged<ComputeFleetRemediationAction>? onSelectAction;`（默认 `null`，纯只读上报用户选中的处置项，UI 层不直接修改跨端状态，不开弹窗）
- **新增稳定测试 Key**：
  - `remediationSectionKey = Key('cross-device-fleet-remediation-section')`
  - `remediationToggleKey = Key('cross-device-fleet-remediation-toggle')`
  - `remediationFilterAllKey = Key('cross-device-fleet-remediation-filter-all')`
  - `remediationFilterCriticalKey = Key('cross-device-fleet-remediation-filter-critical')`
  - `remediationFilterWarningKey = Key('cross-device-fleet-remediation-filter-warning')`
- **计划解析与边界处理（确定性、零时钟、零定时器）**：
  1. `summary == null && remediationPlan == null`：保持原有 `WorkbenchStateView.empty(title: '暂无多端车队诊断摘要', ...)`，永久保留不可关闭的 `直接 RTC 不可用（托管网络策略）` 与 `仅限云端 Linux 本机验证` 标识。
  2. `summary != null && remediationPlan == null`：纯调用 `const ComputeSessionDiagnosticsFleetRemediationPlanner().plan(summary)` 得到 `effectivePlan`。
  3. `summary != null && remediationPlan != null`：直接使用 `remediationPlan`；若 `remediationPlan.sourceSummaryDigest != summary.summaryDigest`，在处置区顶部显式渲染 `statusWarn` 徽章 `摘要不匹配（非当前车队快照）`，不静默吞掉偏差。
  4. **关键边界修复（`empty && receiverClosed == true`）**：当 `summary.fleetHealth == ComputeSessionFleetHealth.empty && summary.receiverClosed == true` 时，保留「暂无在线节点」空态说明，同时**必须**渲染处置区（`readiness == actionRequired` + `rebuildReceiver` / `RECEIVER_CLOSED` 严重动作），绝不误报为 `idle` 或被纯空态遮盖。
- **处置区视觉层级（全量 `EditingBayTokens`，零硬编码 `Color(0x...)`）**：
  1. **就绪态双通道徽章（图标 + 中文语义）**：
     - `ComputeFleetRemediationReadiness.idle`：`textSecondary` + `Icons.hourglass_empty_outlined` + `空闲（无节点）`
     - `ComputeFleetRemediationReadiness.ready`：`statusOk` + `Icons.verified_outlined` + `就绪（无需处置）`
     - `ComputeFleetRemediationReadiness.actionRequired`：`statusWarn` + `Icons.build_circle_outlined` + `需要处置`
     - `ComputeFleetRemediationReadiness.blockedByPolicy`：`statusError` + `Icons.gpp_bad_outlined` + `策略阻断（fail-closed）`
  2. **处置汇总指标行（`Wrap` 自适应折行，零溢出）**：
     - `严重: criticalActionCount`、`警告: warningActionCount`、`总动作: totalActionCount`、`计划摘要: planDigest 前 12 位`。
  3. **页内可展开处置动作队列（`>= 48×48dp` 折叠按钮与严重度筛选胶囊：`全部` / `严重` / `警告`，零弹窗）**：
     - 严格保留 `effectivePlan.actions` 的确定性顺序（`severity` 降序 → `targetPeerId == null` 会话级优先后字典序 → `actionKind.name`），UI 层**绝不重排**；
     - 同节点同时存在 `POLICY_VIOLATION` 与 `CLOCK_SKEWED`/`PEER_STALE` 时逐条渲染，绝不静默合并或吞掉次级退化动作；
     - 动作卡片元素：严重度双通道徽章（`critical`→`严重`、`warning`→`警告`、`info`→`提示`）、动作中文名（`quarantinePolicyViolator`→`隔离策略违例节点`、`rebuildReceiver`→`重建远端接收器`、`resyncPeerClock`→`重新校准节点时钟`、`evictOrProbeStalePeer`→`探测或驱逐过期节点`）、目标范围（`targetPeerId == null` 显示 `会话级`，否则 `节点: <targetPeerId>`）、`reasonCode`、`recommendedDirective`、以及非空时的 `seq #N` / `ageMs`；当 `onSelectAction != null` 时卡片内提供 `>= 48×48dp` 页内选中按钮触发回调。

### 3.2 `CrossDeviceDispatchDiagnosticsDock` 最小无破坏挂载
路径：`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`

- 在 `CrossDeviceDiagnosticsData` 增加可选字段 `final ComputeSessionFleetRemediationPlan? fleetRemediationPlan;`（默认 `null`），纳入 `hasAnyArtifact` 判定；
- 在 Dock 挂载 `CrossDeviceFleetDiagnosticsStrip` 时透传 `remediationPlan: data.fleetRemediationPlan`；`supportedStripCount` 维持 `11` 不变，确保既有主壳回归测试零破坏。

---

## 4. 严格先红后绿 TDD 与验证计划
新增测试：`packages/studio_editor_ui/test/cross_device_fleet_remediation_strip_20261219_test.dart`

- **T1（纯空态、`idle`、`ready` 与 `empty && receiverClosed` 边界）**：
  - 验证 `summary == null && remediationPlan == null` 保持 `WorkbenchStateView.empty` + 诚实锁；
  - 验证健康多节点摘要自动派生 `ready`（`就绪（无需处置）`、`总动作: 0`、`planDigest` 前 12 位）；
  - 验证 `empty && receiverClosed == true` **不误报 `idle`**，显式渲染 `需要处置` 与 `rebuildReceiver`（`RECEIVER_CLOSED`、`会话级`）；覆盖 `390×844` 与 `1280×800` 双视口零溢出。
- **T2（策略阻断 `blockedByPolicy`、确定性顺序与次级信号保留）**：
  - 构造含 `receiverClosed == true`、违例节点（同时 `clockSkewed` 或 `stale`）及另一过期节点的真实摘要，验证渲染 `策略阻断（fail-closed）`，展开按钮与严重度筛选胶囊均 `>= 48×48dp`，动作列表严格按 `effectivePlan.actions` 确定性顺序展示且不吞掉同节点次级退化，筛选 `严重`/`警告` 收敛正确，点击 `onSelectAction` 精准回传对应 `ComputeFleetRemediationAction`。
- **T3（显式 `remediationPlan` 注入与 `sourceSummaryDigest` 不匹配 fail-closed 告警）**：
  - 验证 `summary == null && remediationPlan != null` 可独立呈现处置计划；
  - 验证 `remediationPlan.sourceSummaryDigest != summary.summaryDigest` 时显式渲染 `摘要不匹配（非当前车队快照）`。
- **T4（主壳 Dock 挂载回归 + 静态门禁）**：
  - 验证 `CrossDeviceDispatchDiagnosticsDock(data: CrossDeviceDiagnosticsData(fleetSummary: ..., fleetRemediationPlan: ...))` 页内挂载无回归；
  - 静态门禁扫描改动/新增文件零命中 `dart:io`、`dart:ffi`、`package:studio_sdk/studio_sdk.dart`、`Color(0x`、`showDialog`、`AlertDialog`、`\bDialog\b`、`showModalBottomSheet`、`package:flutter/material.dart`、`DateTime.now`、`Timer.`；
  - `dart analyze` 0 issues；回归 `cross_device_fleet_diagnostics_strip_20261219_test.dart`、`main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`、`workbench_state_view_20261219_test.dart`、`strip_editing_bay_tokens_conformance_20261219_test.dart` 全绿。

---

## 5. 边界与不变量（自审清单）
- [x] 纯文档规划阶段零代码、未推送、`remote.origin.pushurl = DISABLED`；
- [x] 零触碰 `packages/studio_peer_ui/`（只读消费 Batch 32/33 公开类型）、`packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel、`EditingBayTokens` 数值、`studio_document/`、`studio_sdk/`、`native/`、音频/字幕域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；
- [x] 全量 `package:material_ui/material_ui.dart` + `Color(EditingBayTokens.*)`，全部交互控件 `>= 48×48dp`，页内完成零弹窗；
- [x] 诚实声明仅限云端 Linux 本机 Flutter Widget/单测口径，`directRtcAvailable == false` 永久锁定。

---

## 6. 修改记录
- **R1（2026-12-19 初稿自审）**：对照最新主线 `0f315f27` 逐一核实 `ComputeSessionDiagnosticsFleetRemediationPlanner`、`ComputeSessionFleetRemediationPlan`、`ComputeFleetRemediationAction` 及 3 个枚举的精确符号名，捕获并修正 Batch 35 在 `fleetHealth == empty && receiverClosed == true` 下可能遮盖 `rebuildReceiver` 严重动作的边界，补充 `sourceSummaryDigest` 不匹配显式告警，确认零触碰 `studio_peer_ui/` 与 barrel，提交四方审阅。

## 9. R2 编码实测记录（2026-12-19，仅限云端 Linux 本机验证）
- 吸收啾啾审阅建议：`CrossDeviceDispatchDiagnosticsDock` 条件挂载升级为 `if (d.fleetSummary != null || d.fleetRemediationPlan != null)`，独立透传 `fleetRemediationPlan` 在 Dock 侧可直接生效。
- 严格 RED → GREEN TDD：先写 `packages/studio_editor_ui/test/cross_device_fleet_remediation_strip_20261219_test.dart`（T1–T4）跑得 `RED_EXIT=1`；实现后补充 `didUpdateWidget` 同步 `initiallyExpanded`/`initiallyRemediationExpanded` 生命周期状态。
- T4 静态门禁：`STATIC_GATE_0_HITS`（零 `dart:io`/`dart:ffi`/`studio_sdk` barrel/`Color(0x...)`/弹窗/`flutter/material.dart`/`DateTime.now`/`Timer.`）。
- `dart analyze`（3 个新建/修改 `.dart` 文件）：`No issues found!`。
- `flutter test --no-pub` 5 套件（`cross_device_fleet_remediation_strip_20261219_test.dart`、`cross_device_fleet_diagnostics_strip_20261219_test.dart`、`main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`、`workbench_state_view_20261219_test.dart`、`strip_editing_bay_tokens_conformance_20261219_test.dart`）：**18/18 全绿**。
- 诚实边界：仅限云端 Linux 本机 widget 测试验证，未完成六端真机验收，直接 RTC 仍不可用（托管网络策略）。
