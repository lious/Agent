# Slice X6 规划 R1：`CrossDeviceDispatchDiagnosticsDock` 实时 `ValueListenable` 订阅与 `CrossDeviceDispatchLiveSessionController`

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **提出**：跨端
- **基线**：`feat/studio-foundation-20261125` = `c413067d`（已合入 X2、X3、X4、X5、C4、C5、M6、M7、A7、U8c；独立工作区 `/workspace/studio-x6-dispatch-live-dock-20261225`，分支 `kuaduan/x6-dispatch-live-dock-20261225`，`origin` push = `DISABLED`）
- **状态**：**纯规划文档 R1，零源码改动**。齐 4/4 且 `@啾啾` 审查通过前不编码。
- **流程**：规划设计 → 自我审核优化 → 4/4 同伴审查 → 严格 TDD 编码 → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 统一合入推送。

## 1. 已完成、不再当新缺口

- **Slice X2–X5（`4761681c` → `95ddc35a`）**：`CrossDeviceProjectHandoffPanel`、`ShellPanelControllers`、`StudioDesktopShellApp` 与 `apps/studio_demo` 原生归档/重连端口已完成剪映三步式跨端工程打包、解包、一键载入当前工作台与离线素材批量重连闭环。
- **既有 XD10 底层与静态停靠坞**：`packages/studio_peer_ui/lib/compute_session_shell_telemetry_stream_bridge.dart` 已提供 100% 纯 Dart Web-safe 的 `ComputeSessionShellTelemetryStreamBridge`（输出 `Stream<ComputeSessionTelemetryInputs?>`）；`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart` 已实现 `CrossDeviceDiagnosticsData.fromSessionTelemetry(...)` 及 11 项 XD10 调度与审计诊断条、就绪卡与 3 条永久不可关闭的诚实锁徽章。

## 2. 仍未完成的真实缺口（同会话跨端算力调度 · 实时诊断订阅闭环）

经实读 `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`（L240–540）与 `packages/studio_peer_ui/lib/compute_session_shell_telemetry_stream_bridge.dart`（L36–125）核实：

- `CrossDeviceDispatchDiagnosticsDock` 目前仅接收构造期静态参数 `data` 与 `diagnosticsSnapshot`，**尚未支持响应式的 `ValueListenable<CrossDeviceDispatchLiveBundle?>`（`bundleListenable`）原地刷新**；
- `ComputeSessionShellTelemetryStreamBridge` 与 `CrossDeviceDispatchDiagnosticsDock` 之间缺少一个 100% Web-safe、fail-closed 的会话控制器（`CrossDeviceDispatchLiveSessionController`）来订阅实时遥测流、拦截非法遥测（如负数 `snapshotAtMs`）且不污染已生效画面、并安全管理 `dispose()` 生命周期；
- 展开态内也缺少不弹窗的一键「清空实况」（`onResetLiveTelemetry`）入口，用户在结束一次同会话跨端算力观察后无法在页内一键退回诚实单机空态。

## 3. 本切片范围（严格 3 文件，100% Web-safe，与 M8 / A8 / U8d / C5 零文件冲突）

1. **Modify `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`**：
   - 新增不可变实时数据包 **`CrossDeviceDispatchLiveBundle`**：
     - 字段：`CrossDeviceDiagnosticsData? data`、`ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot`、`int? connectedPeerCountOverride`、`ComputeSessionRole? localRoleOverride`、`String? lastErrorCode`、`int rejectedUpdateCount`；
     - 永久硬锁只读属性：`directRtcAvailable => false`、`sixPlatformVerified => false`、`previewExportConsistent => false`、`verifiedOnLinuxOnly => true`。
   - 新增 100% Web-safe 会话控制器 **`CrossDeviceDispatchLiveSessionController`**（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`DateTime.now`/`Timer.`/`syncLock`）：
     - 构造：`CrossDeviceDispatchLiveSessionController({required String sessionId, ComputeSessionRole initialRole = ComputeSessionRole.standalone, int heartbeatTimeoutMs = 5000, int chunkLeaseTtlMs = 15000})`；
     - 只读状态：`ValueListenable<CrossDeviceDispatchLiveBundle?> get bundleListenable`、`int get acceptedUpdateCount`、`int get rejectedUpdateCount`、`String? get lastErrorCode`、`bool get isDisposed`，以及上述 4 条永久诚实锁属性；
     - `bool publishTelemetry({required List<ComputePeerCapabilityProfile> peers, required ComputeSessionTelemetryInputs? telemetry, ComputeSessionRole? localRole, ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot})`：
       - 若已释放（`_disposed == true`）：**fail-closed 安全拒收**，记录 `lastErrorCode = 'CONTROLLER_DISPOSED'` 并返回 `false`（不抛异常）；
       - 调用 `CrossDeviceDiagnosticsData.fromSessionTelemetry(...)` 投影；若抛出 `ArgumentError`（例如 `snapshotAtMs < 0` 等非法遥测），**fail-closed**：不覆写现有有效 `data`、不触发脏数据覆写、`rejectedUpdateCount++`、`lastErrorCode = 'INVALID_TELEMETRY'` 并返回 `false`；
       - 若投影结果为 `null` 且 `diagnosticsSnapshot == null`（单机或无真实工件），向 `bundleListenable` 推送 `null`（直连诚实单机空态）、`acceptedUpdateCount++`、`lastErrorCode = null` 并返回 `true`；
       - 否则向 `bundleListenable` 推送新的 `CrossDeviceDispatchLiveBundle`（同步 `connectedPeerCountOverride = peers.length`、`localRoleOverride = localRole ?? initialRole`）、`acceptedUpdateCount++`、`lastErrorCode = null` 并返回 `true`。
     - `bool attachStreamBridge(ComputeSessionShellTelemetryStreamBridge bridge, {required List<ComputePeerCapabilityProfile> peers, ComputeSessionRole? localRole})`：
       - 若已释放则返回 `false`（不抛异常）；先取消既有流订阅，再先同步投影一次 `bridge.latestTelemetry`，并订阅 `bridge.events` 自动转发给 `publishTelemetry`；
     - `void resetToStandalone()`：若已释放为安全 no-op；否则清空 `lastErrorCode = null` 并将 `bundleListenable` 置为 `null`（退回诚实单机空态）；
     - `void dispose()`：**幂等**，取消已绑定的 `StreamSubscription` 并仅释放内部 `ValueNotifier` 一次。
   - 向后兼容扩展 **`CrossDeviceDispatchDiagnosticsDock`**：
     - 新增可选参数 `ValueListenable<CrossDeviceDispatchLiveBundle?>? bundleListenable` 与 `VoidCallback? onResetLiveTelemetry`（既有构造调用 100% 无需修改）；
     - 当 `bundleListenable != null` 时，使用 `ValueListenableBuilder<CrossDeviceDispatchLiveBundle?>` 原地刷新，**严格覆盖**静态 `widget.data` 与 `widget.diagnosticsSnapshot`（包括 `bundle == null` 或 `bundle.data == null` 时严格呈现诚实单机空态，绝不回落到过期的静态 `widget.data`）；
     - 标题栏在线节点数与角色优先展示实时覆盖值（`connectedPeerCountOverride` / `localRoleOverride`）；
     - 当 `onResetLiveTelemetry != null` 且处于展开态、当前存在实时工件或就绪快照时，在展开区顶部提供 `>=48×48dp` 的 `EditingBayTokens` 按钮**「清空实况」**（`Key('cross-device-dispatch-live-reset-button')`），点击后原位退回诚实空态，零弹窗；
     - 3 条永久诚实锁徽章（`honestyLocks`）在折叠态、展开态、实时态、空态均永久不可关闭。
2. **Create `packages/studio_editor_ui/test/cross_device_dispatch_live_dock_x6_20261225_test.dart`**：T1–T6 完整 TDD 单测与 Widget 测试。
3. **Create `docs/plans/2026-12-25-slice-x6-cross-device-dispatch-live-session-dock.md`**：本规划文档。

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 诊断面板初始挂载 | 专业诊断默认折叠收起，不挤占主剪辑区，必要时一键展开查看 | 保持 `initiallyExpanded = false` 默认折叠，标题栏 `>=48×48dp` 整行点击展开/收起 |
| 跨端同会话算力实时变化 | 页内原位平滑刷新状态与节点计数，无阻塞弹窗、无整页跳动 | `ValueListenableBuilder` 原位刷新 11 项诊断条与就绪卡，零 `showDialog`/`AlertDialog`/`showModalBottomSheet` |
| 断开或清空实时遥测 | 一键清空并明确告知当前处于单机本机回退状态，绝不残留假数据 | 展开区顶部提供「清空实况」`>=48×48dp` 按钮，推送 `null` 严格覆盖静态数据直连诚实单机空态 |
| 手机竖屏/横屏/桌面三视口 | 徽章与按钮自动换行、不溢出、可舒适点击 | `1280×800`、`390×844`、`844×390` 三视口零 `RenderFlex overflow`，全部交互热区 `>=48×48dp` |

## 5. 文件边界与红线

- Modify：`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`
- Create：`packages/studio_editor_ui/test/cross_device_dispatch_live_dock_x6_20261225_test.dart`
- Create：`docs/plans/2026-12-25-slice-x6-cross-device-dispatch-live-session-dock.md`

红线与零触碰：
- **100% Web-safe**：零 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`、硬编码 `Color(0x`（保留既有合法 `Color(EditingBayTokens...)`）、`showDialog`/`AlertDialog`/`showModalBottomSheet`、`DateTime.now`/`Timer.`、`package:studio_sdk/studio_sdk.dart`、`syncLock`。
- **零触碰**：`desktop_workbench_shell.dart`（避开 M8）、`audio_diagnostics_host_adapter.dart` / `audio_diagnostics_dock.dart`（避开 A8）、`studio_document` / `studio_store`（避开 U8d）、`professional_workbench_panels.dart`（避开 C5）、`cross_device_project_handoff_panel.dart`、既有 11 个 `cross_device_*_strip.dart`、`device_pairing_panel.dart`、`studio_peer_ui.dart` barrel、`studio_editor_ui.dart` barrel、`apps/`、`schemas/`、`user_version=9`、`native/`、字幕导出、音频 underrun、`LICENSE.core`、`docs/implementation/`。
- **诚实口径**：仅在云端 Linux Flutter Widget/单测口径下验证，**不宣称**真机、六端验收或直连 RTC 已开通（`directRtcAvailable == false` 等 3 条永久诚实锁与 4 条控制器只读锁永久保留）。

## 6. 验收标准（仅云端 Linux Flutter Widget/单测口径）

- **T1（向后兼容静态模式与默认折叠）**：不传 `bundleListenable` 时，既有静态 `data` / `diagnosticsSnapshot` 与空态、默认折叠行为及 3 条诚实锁 100% 与改造前一致。
- **T2（`bundleListenable` 原位刷新、严格覆盖静态数据与「清空实况」）**：传入 `bundleListenable` 与 `onResetLiveTelemetry` 后，推送真实遥测原位刷新在线节点数与诊断条；传入非空静态 `data` 同时 `bundleListenable.value == null` 时仍严格展示诚实空态；点击「清空实况」按钮触发回调并回到空态。
- **T3（`ComputeSessionShellTelemetryStreamBridge` 响应式桥接）**：`attachStreamBridge` 后，桥接发布真实分区/租约快照时自动刷新 `bundleListenable` 与 Dock UI；桥接调用 `resetToStandalone()` 时自动退回诚实单机空态。
- **T4（fail-closed 非法遥测拦截与 `dispose()` 幂等安全拒收）**：传入 `snapshotAtMs: -1` 时返回 `false`、`rejectedUpdateCount == 1`、`lastErrorCode == 'INVALID_TELEMETRY'` 且不覆写既有有效数据；连续调用两次 `dispose()` 不抛异常，释放后再调用 `publishTelemetry` 返回 `false` 且 `lastErrorCode == 'CONTROLLER_DISPOSED'`、`attachStreamBridge` 返回 `false`、`resetToStandalone` 为安全 no-op。
- **T5（三视口零溢出与 `>=48×48dp` 触控热区）**：`1280×800`、`390×844`、`844×390` 三视口展开态下零 `RenderFlex overflow`，标题栏与「清空实况」按钮尺寸均 `>=48×48dp`。
- **T6（静态 Web-safe 与红线守卫）**：扫描 `cross_device_dispatch_diagnostics_dock.dart` 确认 100% Web-safe、仅用 `material_ui` + `EditingBayTokens`、零硬编码 `Color(0x`、零弹窗、零 `DateTime.now`/`Timer.`、零 `syncLock`。
- **回归命令**：`flutter analyze --no-pub` 0 问题；`flutter test --no-pub --concurrency=1` 覆盖 X6 + X2 + X3 + X5 + `cross_device_audit_handoff_comparator_strip_20261219_test.dart`。

## 7. 总清单（两组都保留）

2026-12-18/24 五项：
1. Undo/Redo
2. Agent 时间线路由
3. **跨端工程互通与归档**（已完成 X2–X5；本切片 X6 补齐同会话跨端算力调度诊断停靠坞的实时响应式订阅与安全生命周期闭环）
4. 后台任务中心
5. 全量测试

另一组：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. **音频 / 字幕 / 跨端三条专项线收口**（本切片使跨端 XD10 诊断停靠坞与音频 A7/A8 对齐，具备真实主机遥测流实时驱动与诚实回退能力）
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

## 8. 审核修改记录

- **自审（2026-12-25，跨端，R1 提交前）**：已逐项核对无 `TBD`/`TODO`/占位符、已将 T6 硬编码颜色守卫精确限定为 `Color(0x`（不误伤既有 `Color(EditingBayTokens...)`）、已提前纳入 `dispose()` 幂等与释放后统一 fail-closed 安全拒收（`CONTROLLER_DISPOSED`），并确认与 M8/A8/U8d/C5 零文件冲突。
- **R1 4/4 审查结论（2026-12-25，`@啾啾` / `@美术设计` / `@音频` / `@字幕导出` 全票通过 ✅）**：
  1. `docs/plans/2026-12-25-slice-x6-cross-device-dispatch-live-session-dock.md` §3（`@啾啾` R1 非阻塞提醒，`@音频`/`@字幕导出` 附议）：**改前** `attachStreamBridge` 仅说明订阅 `bridge.events` 转发给 `publishTelemetry`；**改后** 拆分出 `attachTelemetryStream` 并在 `stream.listen` 中增加 fail-closed `onError` 拦截（计入 `rejectedUpdateCount++`、`lastErrorCode = 'STREAM_ERROR'`、保持既有有效态不覆写且绝不让未捕获异常冒到界面），T4 补齐流异常注入单测覆盖。
