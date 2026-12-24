# XD10 Batch 43：`ComputeSessionShellTelemetryStreamBridge` 响应式宿主遥测事件桥与 `studio_demo`/`studio_web` `computeTelemetryEvents` 实时接线（纯文档规划 R1）

> **状态**：R1 纯文档规划，提交 `Studio开发` 四方 4/4 审阅。
> **阶段**：Stage 1 规划设计（已启用 `brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`88e20244`（`feat/studio-foundation-20261125`，已含 XD10 Batch 42 `91c7ad8f`、Caption Batch 20 `4851807b`、UI Batch 47/48 `5570fa73`/`88e20244`）。
> **工作区 / 分支**：`/workspace/studio-xd10-batch43-shell-telemetry-stream-bridge-plan-20261224` / `xd10/batch43-shell-telemetry-stream-bridge-plan-20261224`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：仅限云端 Linux 本机 Dart/Flutter 单测与静态分析口径；**未完成六端真机联调验收**（`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`）；`directRtcAvailable == false`（托管网络策略下直接 RTC 候选不可用，不重试/绕过）；`previewExportConsistent == false`。

---

## 1. 缺口与 `88e20244` 实码锚点

1. **主壳层已具备响应式事件入口，但宿主 App 尚未接入**：
   - `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:131–132, 215–216, 400–401`：`StudioDesktopShellApp` 已接收并透传 `Stream<ComputeSessionTelemetryInputs?>? computeTelemetryEvents`。
   - `packages/studio_editor_ui/lib/shell_panel_host.dart:61–62, 140–141, 263, 440–441`：`ShellPanelControllers` 已监听 `computeTelemetryEvents`，在收到新遥测事件时即时刷新 `crossDeviceDiagnosticsNotifier`，无需重建主壳层。
2. **宿主 App 当前仅传静态一次性 `computeTelemetry`**：
   - `apps/studio_demo/lib/main.dart:226` 与 `apps/studio_web/lib/main.dart:129` 仅在启动时调用一次 `ComputeSessionShellTelemetryFactory.buildForHost(...).telemetry`（初始 `pairedPeerIds: const <String>[]`，返回 `null`），尚未接入 `computeTelemetryEvents`。
   - `packages/studio_peer_ui/lib/` 目前缺少一个纯 Dart、Web 安全、无定时器/无时钟的响应式事件桥，用于把运行期真实产生的集群控制循环快照、混沌回归报告或对端断开回退安全投影为 `Stream<ComputeSessionTelemetryInputs?>` 并喂给主壳层。

---

## 2. 方案对比与选型

| 方案 | 做法 | 取舍 |
| --- | --- | --- |
| **方案 A（推荐）** | 在 `packages/studio_peer_ui/lib/compute_session_shell_telemetry_stream_bridge.dart` 新增纯 Dart、Web 安全、零定时器的 `ComputeSessionShellTelemetryStreamBridge`（内部复用 Batch 42 `ComputeSessionShellTelemetryFactory.buildForHost`），并在 `apps/studio_demo/lib/main.dart` 与 `apps/studio_web/lib/main.dart` 被动接入 `computeTelemetry` + `computeTelemetryEvents`；**零改动 `studio_editor_ui/lib/` 与任何 barrel**。 | 最小增量、零破坏性、Web/桌面同构、不伪造对端、零定时器、与 UI/字幕/音频/PEC 并行线零冲突。 |
| 方案 B（放弃） | 在 `StudioDesktopShellApp` 内部引入周期 `Timer` 轮询或直接依赖 `studio_peer_io`。 | 违反纯 Dart Web 安全与零 `Timer.`/`DateTime.now` 红线，且会污染 Web 构建与单测确定性。 |

---

## 3. 方案 A 详细设计

### 3.1 新增 `packages/studio_peer_ui/lib/compute_session_shell_telemetry_stream_bridge.dart`

- **纯 Dart / Web 安全约束**：仅导入 `dart:async` 与 `packages/studio_peer_ui/lib/` 内纯 Dart 子库；零 `dart:io`、`dart:ffi`、`dart:html`、`package:flutter/`、`studio_peer_io`、`studio_editor_ui`、`DateTime.now`、`Timer.`。
- **核心类 `ComputeSessionShellTelemetryStreamBridge`**：
  - 构造：`ComputeSessionShellTelemetryStreamBridge({required ComputeShellHostKind hostKind, List<String> initialPairedPeerIds = const <String>[]})`，启动时通过 `ComputeSessionShellTelemetryFactory.buildForHost` 构建初始 `currentBundle`（纯被动，不主动推送假数据，不构造虚拟对端）。
  - 只读属性：
    - `ComputeShellHostKind get hostKind`
    - `Stream<ComputeSessionTelemetryInputs?> get events`（`StreamController<ComputeSessionTelemetryInputs?>.broadcast()`）
    - `ComputeShellHostTelemetryBundle get currentBundle`
    - `ComputeSessionTelemetryInputs? get latestTelemetry => currentBundle.telemetry`
    - `int get emittedCount`
    - `bool get isDisposed`
    - 永久诚实锁（不可覆写）：`directRtcAvailable => false`、`sixPlatformVerified => false`、`previewExportConsistent => false`、`verifiedOnLinuxOnly => true`。
  - 方法：
    - `ComputeShellHostTelemetryBundle publishSnapshot({required List<String> pairedPeerIds, ...全部与 ComputeSessionShellTelemetryFactory.buildForHost 对齐的可选遥测与 fleet/chaos 字段...})`：
      - 若 `isDisposed` 为真，fail-closed 抛出 `StateError`；
      - 透传调用 `ComputeSessionShellTelemetryFactory.buildForHost(...)`（保留 `snapshotAtMs < 0` 抛 `ArgumentError` 的 fail-closed 约束）；
      - 更新 `_currentBundle`，递增 `_emittedCount`，向 `events` 发出 `bundle.telemetry`（无产物时发 `null`），返回该 `ComputeShellHostTelemetryBundle`。
    - `ComputeShellHostTelemetryBundle resetToStandalone()`：
      - 若 `isDisposed` 为真，fail-closed 抛出 `StateError`；
      - 以 `pairedPeerIds: const <String>[]` 与空产物重构 `currentBundle`（`telemetry == null`），递增 `_emittedCount`，向 `events` 发出 `null`（让主壳层 `CrossDeviceDispatchDiagnosticsDock` 诚实退回独立未配对空态）。
    - `Future<void> dispose()`：幂等关闭广播流控制器并将 `isDisposed` 置为 `true`。

### 3.2 被动接入 `apps/studio_demo/lib/main.dart` 与 `apps/studio_web/lib/main.dart`

- 仅替换两处已有 `computeTelemetry:` 构造：
  - 在 `runApp(...)` 前实例化只读被动桥：
    - `studio_demo`：`final computeTelemetryBridge = ComputeSessionShellTelemetryStreamBridge(hostKind: ComputeShellHostKind.desktopDemo);`
    - `studio_web`：`final computeTelemetryBridge = ComputeSessionShellTelemetryStreamBridge(hostKind: ComputeShellHostKind.webShell);`
  - 传入 `StudioDesktopShellApp`：
    - `computeTelemetry: computeTelemetryBridge.latestTelemetry,`
    - `computeTelemetryEvents: computeTelemetryBridge.events,`
- 零修改音频 `audioDiagnostics` 与字幕 `captionDeliveryDiagnosticsResolver` 接线，启动时不发射任何假事件或虚拟对端。

---

## 4. 严格先红后绿 TDD 验收计划（仅限云端 Linux 本机口径）

1. **`packages/studio_peer_ui/test/compute_session_shell_telemetry_stream_bridge_test.dart`**（T1–T3）：
   - **T1（被动启动与诚实锁）**：桌面与 Web 两种 `ComputeShellHostKind` 初始化后 `latestTelemetry == null`、`emittedCount == 0`、`hasPairedRemotePeers == false`，且 4 项诚实锁恒定。
   - **T2（响应式发布与回退空态）**：调用 `publishSnapshot` 传入真实 `fleetSummary` / `chaosReport` 与规范化对端 ID，验证 `events` 依次收到非空 `ComputeSessionTelemetryInputs`；随后调用 `resetToStandalone()`，验证 `events` 收到 `null`、`emittedCount == 2`、`latestTelemetry == null`。
   - **T3（fail-closed 与幂等释放）**：`snapshotAtMs: -1` 抛 `ArgumentError` 且不污染 `emittedCount` / `currentBundle`；`dispose()` 幂等可重复调用；`dispose()` 后再调用 `publishSnapshot` / `resetToStandalone` 均抛 `StateError`。
2. **`packages/studio_editor_ui/test/workbench/cross_device/cross_device_shell_telemetry_stream_wiring_20261224_test.dart`**（T4–T5）：
   - **T4（端到端主壳层流式联动）**：将 `ComputeSessionShellTelemetryStreamBridge` 经 `computeTelemetry` + `computeTelemetryEvents` 接入 `StudioDesktopShellApp`（或 `ShellPanelControllers` + `CrossDeviceDispatchDiagnosticsDock`），验证初始为诚实未配对空态 → `publishSnapshot` 推送真实集群/混沌产物后 Dock 实时渲染且保持 3 条不可关闭诚实锁 → `resetToStandalone()` 后实时退回诚实空态。
   - **T5（窄屏与桌面布局零溢出与零弹窗）**：在 `390×844` 与 `1280×800` 视口下验证流式更新前后零 `RenderFlex` 溢出、零 `Dialog`。
3. **联合回归与静态门禁**：
   - `dart analyze` 全量改动/新增文件（含 `apps/studio_web/lib/main.dart`）零新增告警；
   - `packages/studio_peer_ui/test/compute_session*test.dart` 全量通过；
   - `packages/studio_editor_ui/test/workbench/cross_device/*test.dart` 全量通过；
   - 静态门禁：`PEER_STATIC_HITS=0`、`WEB_IO_IMPORT_HITS=0`、`DOCS_IMPL_HITS=0`、`FORBIDDEN_TOUCHES=0`。

---

## 5. 边界与自审结论

- **零触碰**：`studio_peer_ui.dart` barrel、`studio_editor_ui.dart` barrel、`packages/studio_editor_ui/lib/`（零生产 UI 改动）、`workbench_editing_bay_theme.dart`、既有 28 个 `*_strip.dart`、`studio_document/`、`studio_sdk/`、`native/`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`remainingAcceptance`、`docs/implementation/`、字幕/音频域与冻结测试。
- **自审检查**：无占位符（无 TBD/TODO）、行号锚点基于 `88e20244` 实码核对、与 `@美术设计` UI Batch 49 / `@啾啾` PEC G47 文件零重叠。齐 4/4 后按严格先红后绿 TDD 开工。

---

## 6. R2 实施与云端 Linux 本机实测留证（2026-12-24）

- **代码工作区 / 分支 / 基线**：`/workspace/studio-xd10-batch43-shell-telemetry-stream-bridge-code-20261224` / `xd10/batch43-shell-telemetry-stream-bridge-code-20261224`（基于已合入 PEC G47 的最新主线 `a334744e`，`remote.origin.pushurl = DISABLED`，未推送）。
- **严格先红后绿 TDD 留证**：
  - **RED**：先编写 `packages/studio_peer_ui/test/compute_session_shell_telemetry_stream_bridge_test.dart`（T1–T3）与 `packages/studio_editor_ui/test/workbench/cross_device/cross_device_shell_telemetry_stream_wiring_20261224_test.dart`（T4–T5），两套单测均因 `compute_session_shell_telemetry_stream_bridge.dart` 尚未实现而稳定失败（`RED1_RC=1`、`RED2_CLEAN_RC=1`）。
  - **GREEN**：实现 `packages/studio_peer_ui/lib/compute_session_shell_telemetry_stream_bridge.dart`，并在 `apps/studio_demo/lib/main.dart` 与 `apps/studio_web/lib/main.dart` 被动接入 `computeTelemetry` + `computeTelemetryEvents`（零修改 `audioDiagnostics` 与 `captionDeliveryDiagnosticsResolver`）。
- **云端 Linux 本机实测结果**：
  - `packages/studio_peer_ui/test/compute_session_shell_telemetry_stream_bridge_test.dart`：**3/3 All tests passed!**
  - `packages/studio_editor_ui/test/workbench/cross_device/cross_device_shell_telemetry_stream_wiring_20261224_test.dart`：**2/2 All tests passed!**
  - 全量 `packages/studio_peer_ui/test/compute_session*test.dart`：**105/105 All tests passed!**
  - 全量 `packages/studio_editor_ui/test/workbench/cross_device/*test.dart`：**20/20 All tests passed!**
  - `dart analyze`：3 个新增文件 + `apps/studio_web/lib/main.dart` 零告警；`apps/studio_demo/lib/main.dart` 零新增告警（仅保留既有 3 条无关 `info`）。
  - 静态门禁：`PEER_STATIC_HITS=0`、`WEB_IO_IMPORT_HITS=0`（`^import` 检查）、`DOCS_IMPL_HITS=0`、`FORBIDDEN_TOUCHES=0`。
