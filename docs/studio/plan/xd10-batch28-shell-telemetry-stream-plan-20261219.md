# XD10 Batch 28 纯文档规划：主壳 `computeTelemetryEvents` 实时流订阅与 Fail-Closed 错误隔离（2026-12-19 Asia/Shanghai）

> **状态**：编码实现完成（R2，基于 `0cdbedaf` 完成严格先红后绿 TDD 编码与云端 Linux Widget 测试实证，待四方代码复测审阅齐 4/4 后由 @啾啾 统一合入）。
> **基线**：`0cdbedaf`（`feat/studio-foundation-20261125`）。隔离工作区 `/workspace/studio-xd10-batch28-telemetry-stream-plan-20261219`，分支 `xd10/batch28-telemetry-stream-plan-20261219`，`remote.origin.pushurl = DISABLED`。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **诚实口径**：仅限云端 Linux 本机 Dart/Flutter Widget 测试验证口径；直接 RTC 候选因托管网络策略保持不可用（`directRtcAvailable == false`），`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`，**不宣称**六端真机验收完成或预览导出整体一致。

---

## 1. 现状与缺口（基于 `0cdbedaf` 实码核实）

1. **已完成链路（Batch 26 + Batch 27）**：
   - `ShellPanelControllers` 已内置 `computeDiagnosticsNotifier`（5 域就绪度卡）与 `crossDeviceDiagnosticsNotifier`（11 项跨端 Strip 自动投影），并在 `updateComputeTelemetry(ComputeSessionTelemetryInputs?)` 时同源同周期刷新；
   - `StudioDesktopShellApp`（`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:121–127, 376–392`）目前支持注入 `computeLiveEvents: Stream<Map<String, Object?>>?`（调度协议事件流）与静态初值 `computeTelemetry: ComputeSessionTelemetryInputs?`。
2. **缺口**：
   - 宿主（如桌面壳或 Web 壳）在运行期间持续产出 `ComputeSessionTelemetryInputs`（分片计划、组装报告、心跳/租约、多作业队列、收尾回执、审计基线）时，`StudioDesktopShellApp` 与 `ShellPanelControllers` 尚无 `Stream<ComputeSessionTelemetryInputs?>? computeTelemetryEvents` 订阅入口，外部只能拿到内部 `controllers` 手动调用 `updateComputeTelemetry(...)`；
   - 当遥测流发生异步 `Stream.error` 或推送非法遥测（如负 `snapshotAtMs`）时，也缺少与 `computeLiveEvents` 对齐的 Fail-Closed 隔离与 `dispose()` 订阅回收闭环。

---

## 2. 方案对比与选型

| 方案 | 做法 | 优缺点 | 结论 |
|---|---|---|---|
| **方案 A（选定）** | 在 `ShellPanelControllers` 与 `StudioDesktopShellApp` 新增可选参数 `Stream<ComputeSessionTelemetryInputs?>? computeTelemetryEvents`（默认 `null`，100% 向后兼容）；构造时订阅并在 `dispose()` 统一 `unawaited(sub.cancel())`；数据事件直接复用 `updateComputeTelemetry(event)` 同源刷新 5 域就绪度卡与 11 项 Strip；流错误走 Fail-Closed（记录 `COMPUTE_TELEMETRY_STREAM_ERROR`、递增 `_rejectedComputeEventCount`、更新 `computeLiveDiagnosticsNotifier`、保留上一有效快照、零崩溃）。 | 与既有 `computeLiveEvents` 模式完全对称；零破坏既有调用方；纯 Flutter/Dart Web-safe（零 `dart:io`/`dart:ffi`/`DateTime.now`/`Timer.`）；与在审的 UI Batch 30（`professional_workbench_panels.dart`）及 PEC G32（`studio_sdk`）零文件冲突。 | **采用** |
| 方案 B | 在 `StudioDesktopShellApp` 内用 `Timer.periodic` 轮询宿主回调拉取遥测。 | 违反零 `Timer.` 约束，且容易导致 Widget 测试挂起与非确定性刷新。 | 拒绝 |

---

## 3. 详细设计与边界（仅编码阶段修改，本提交零代码）

### 3.1 修改 `packages/studio_editor_ui/lib/shell_panel_host.dart`
- 构造函数新增可选命名参数 `Stream<ComputeSessionTelemetryInputs?>? computeTelemetryEvents`（默认 `null`）；
- 新增私有字段 `StreamSubscription<ComputeSessionTelemetryInputs?>? _computeTelemetrySubscription;`；
- 若 `computeTelemetryEvents != null`，在构造函数末尾注册：
  ```dart
  _computeTelemetrySubscription = computeTelemetryEvents.listen(
    _onComputeTelemetryEvent,
    onError: _onComputeTelemetryStreamError,
  );
  ```
- `_onComputeTelemetryEvent(ComputeSessionTelemetryInputs? telemetry)`：若 `_disposed` 直接返回，否则调用既有 `updateComputeTelemetry(telemetry)`（同步刷新 `computeDiagnosticsNotifier` 与 `crossDeviceDiagnosticsNotifier`；非法遥测由既有 `ArgumentError` Fail-Closed 拦截并保留上一有效快照）；
- `_onComputeTelemetryStreamError(Object error, StackTrace stackTrace)`：若 `_disposed` 直接返回；写入 `_lastComputeLiveError = StudioException('COMPUTE_TELEMETRY_STREAM_ERROR', error.toString())`，`_rejectedComputeEventCount += 1`，并调用 `_publishComputeLiveDiagnostics()`，**保留上一有效 `computeDiagnosticsNotifier` 与 `crossDeviceDiagnosticsNotifier` 且不抛出未捕获异常**；
- `dispose()`：取消并置空 `_computeTelemetrySubscription`（`unawaited(sub.cancel())`），确保销毁后流事件与错误均为安全 no-op。

### 3.2 修改 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`
- 构造函数与字段新增可选参数 `final Stream<ComputeSessionTelemetryInputs?>? computeTelemetryEvents;`（默认 `null`）；
- 在 `initState()` 构造 `ShellPanelControllers(...)` 时透传 `computeTelemetryEvents: widget.computeTelemetryEvents`；
- 不新增任何 `Timer.`、`DateTime.now`、弹窗或硬编码颜色。

### 3.3 明确零触碰清单
- `packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、28 个既有 `*_strip.dart`、`desktop_workbench_shell.dart`、`professional_workbench_panels.dart`、`cross_device_dispatch_diagnostics_dock.dart`、`device_pairing_panel.dart`；
- `packages/studio_peer_ui/`、`packages/studio_peer_io/`、`packages/studio_document/`、`packages/studio_sdk/`、`native/`；
- 字幕导出域、音频域（`SetAudioTrackState` / `syncLock` / 声线克隆门禁）、美术设计 UI Batch 30、PEC G32、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试。

---

## 4. TDD 验收矩阵（严格先红后绿，仅限云端 Linux 本机 Widget 测试口径）

新增测试文件：`packages/studio_editor_ui/test/xd10_shell_telemetry_stream_20261219_test.dart`
- **T1（`StudioDesktopShellApp` 透传 `computeTelemetryEvents` 实时驱动 5 域卡 + 11 项 Strip）**：未推送事件前保持诚实空态与三项不可关闭诚实锁；向 `StreamController<ComputeSessionTelemetryInputs?>` 推送真实分片/组装/心跳/租约遥测后，无需手动调 `updateComputeTelemetry`，`DevicePairingPanel` 自动渲染对应 Strip 且空态消失；推送 `null` 后诚实回到空态。
- **T2（流错误 `addError` Fail-Closed 隔离与上一快照保留）**：先推送有效遥测，再向流注入 `addError(StateError('telemetry-bus-drop'))`，断言不崩溃、`rejectedComputeEventCount` 递增、`lastComputeLiveError?.code == 'COMPUTE_TELEMETRY_STREAM_ERROR'`，且 `crossDeviceDiagnosticsNotifier.value` 与 `computeDiagnosticsNotifier.value` 完整保留上一有效快照。
- **T3（流内非法遥测 Fail-Closed + 显式 `crossDeviceDiagnostics` 仍优先）**：向流推送负 `snapshotAtMs: -1` 触发 `COMPUTE_DIAGNOSTICS_PROJECTION_REJECTED` 并保留上一有效快照；当构造时传入显式 `crossDeviceDiagnostics` 时，流推送新遥测不覆盖显式对象。
- **T4（`dispose()` 取消订阅与销毁后安全）**：销毁 `ShellPanelControllers` / 卸载 `StudioDesktopShellApp` 后验证 `controller.hasListener == false`，继续推送事件或错误零异常；回归 `xd10_shell_strip_telemetry_projection_20261219_test.dart`、`xd10_shell_diagnostics_bridge_20261219_test.dart`、`main_shell_p0a_diagnostics_entrypoints_20261219_test.dart` 与全部 `cross_device_*_test.dart`。
- **T5（静态门禁）**：新增/改动行 `DateTime.now`/`Timer.`/`Color(0x`/`dart:io`/`dart:ffi`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`/`showDialog`/`AlertDialog`/`\bDialog\b` **0 命中**；`dart analyze` 零新增问题。

---

## 5. 自审清单

- [x] 已对照 `0cdbedaf` 核实 `shell_panel_host.dart` 与 `studio_desktop_shell_app.dart` 真实接口，零虚构符号。
- [x] 所有新参数默认 `null`，显式 `crossDeviceDiagnostics` 仍优先，100% 向后兼容。
- [x] 零 `DateTime.now`/`Timer.`、零 `dart:io`/`dart:ffi`、零弹窗、零硬编码 `Color(0x`，三项不可关闭诚实锁常驻。
- [x] 与 UI Batch 30（`professional_workbench_panels.dart`）、PEC G32（`studio_sdk`）、字幕导出域、音频域、barrel、28 个既有 strip、schema v9 与冻结测试零文件冲突。
- [x] 本提交纯文档、零代码、`push=DISABLED`、未推送。

---

## 6. 修改记录

- **R1（2026-12-19 规划初版）**：基于 `0cdbedaf` 起草 XD10 Batch 28 纯文档规划，为 `ShellPanelControllers` 与 `StudioDesktopShellApp` 增加可选 `computeTelemetryEvents` 实时流订阅与 Fail-Closed 错误隔离，送四方审阅。
- **R2（2026-12-19 编码实现与实证）**：四方规划审阅齐 4/4 ✅ 后，基于最新主线 `0cdbedaf` 在隔离工作区 `/workspace/studio-xd10-batch28-telemetry-stream-code-20261219`（分支 `xd10/batch28-telemetry-stream-code-20261219`）完成严格先红后绿 TDD 编码：
  - **RED**：先落 `packages/studio_editor_ui/test/xd10_shell_telemetry_stream_20261219_test.dart`（T1–T4），实跑 `flutter test --no-pub` 确认仅因缺少 `computeTelemetryEvents` 命名参数编译失败；
  - **GREEN**：在 `shell_panel_host.dart` 与 `studio_desktop_shell_app.dart` 接入可选 `computeTelemetryEvents` 实时流订阅、Fail-Closed 错误隔离（`COMPUTE_TELEMETRY_STREAM_ERROR`）与 `dispose()` 取消订阅（保留既有 `_computeTelemetry` 拒绝后重算行为，T3 仅断言两诊断 notifier 保留上一有效快照，遵循 @啾啾 审阅提示）；
  - **实测门禁（仅限云端 Linux 本机 Flutter Widget 测试口径）**：`flutter test --no-pub`（T1–T4 + `xd10_shell_strip_telemetry_projection_20261219_test.dart` + `xd10_shell_diagnostics_bridge_20261219_test.dart` + `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart` + 全量 `cross_device_*_test.dart`）**41/41 全绿**；T5 静态扫描 **0 命中**；`dart analyze` 零新增问题（`studio_desktop_shell_app.dart` 与新增测试文件 0 issues，`shell_panel_host.dart` 仅余未改动行 90/91 的 2 条既有 `prefer_initializing_formals` info）。
