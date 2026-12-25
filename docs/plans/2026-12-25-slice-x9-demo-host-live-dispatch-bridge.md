# Slice X9 规划 R1：`apps/studio_demo` 桌面宿主实时跨端调度桥接 `CrossDeviceDispatchLiveBridge`（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：跨端
- **基线**：`feat/studio-foundation-20261125` = **`a0a75513`**（已合入 X8 `a0a75513`、A10 `dab3c92c`、U9 `03fcd3b1`、M10 `8e13fba7`、C7 `72f3b91c`）
- **独立工作区 / 分支**：`/workspace/studio-x9-host-live-bridge-20261225` · `kuaduan/x9-host-live-bridge-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `apps/studio_demo/lib/cross_device_dispatch_live_bridge.dart`（新建）、`apps/studio_demo/lib/main.dart`（约 `+8` 行最小接线）、`apps/studio_demo/test/cross_device_dispatch_live_bridge_x9_20261225_test.dart`（新建）及本规划文档（共 **4 文件**），绝不触碰 `agent_approval_diff_card.dart`（`@啾啾` AG1）、`professional_workbench_panels.dart`（`@字幕导出` C8）、`proxy_prerender_workbench_bar.dart`（`@美术设计` M11）、`audio_diagnostics_dock.dart`（`@音频` A11）及任何 `packages/` 文件，与所有在途切片严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `a0a75513`）

截至基线 `a0a75513`，跨端调度诊断链在 `packages/studio_editor_ui/` 内已完成三跳闭环：
- **X6（`32e73412`）**：`CrossDeviceDispatchLiveBundle` + `CrossDeviceDispatchLiveSessionController` + `CrossDeviceDispatchDiagnosticsDock` 实时订阅与一键清空；
- **X7（`322df4ad`）**：`DevicePairingPanel` 实时订阅与一键清空透传；
- **X8（`a0a75513`）**：`StudioDesktopShellApp` → `ShellPanelControllers` → `DevicePairingPanel` 顶层壳两跳透传。

但核对桌面产品演示宿主 `apps/studio_demo/lib/main.dart`（L221–240）发现最后一跳尚未接通：
1. `apps/studio_demo/lib/main.dart` 已创建 `computeTelemetryBridge = ComputeSessionShellTelemetryStreamBridge(hostKind: ComputeShellHostKind.desktopDemo)`，也已通过 A10 接入 `LinuxAudioDiagnosticsLiveBridge`（音频实时诊断），但尚未向 `StudioDesktopShellApp` 传入 X8 新增的 `crossDeviceLiveBundleListenable` 与 `onResetCrossDeviceLiveTelemetry`；
2. 需要一个 100% Web-safe、不改 `pubspec.yaml`、遵循 A10 同款宿主桥接模式的 `CrossDeviceDispatchLiveBridge`，将 `computeTelemetryBridge.events` 实时流接到 `CrossDeviceDispatchLiveSessionController`，并完整守住 Web 宿主 fail-closed、幂等 `dispose()` 与全部 4 条跨端永久诚实锁。

---

## 2. 本切片方案（严格 4 文件，100% Web-safe，向后兼容）

1. **Create `apps/studio_demo/lib/cross_device_dispatch_live_bridge.dart`**（100% Web-safe，不改 `pubspec.yaml`，仅导入 `package:flutter/foundation.dart`、`package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart`、`package:studio_peer_ui/compute_session_coordinator.dart`、`package:studio_peer_ui/compute_session_diagnostics_snapshot.dart`、`package:studio_peer_ui/compute_session_protocol.dart`、`package:studio_peer_ui/compute_session_telemetry_bridge.dart`）：
   - `final class CrossDeviceDispatchLiveBridge`：
     - 构造参数：`required String sessionId`、`bool isWebHost = kIsWeb`、`ComputeSessionRole initialRole = ComputeSessionRole.standalone`、`int heartbeatTimeoutMs = 5000`、`int chunkLeaseTtlMs = 15000`；
     - 内部持有 `CrossDeviceDispatchLiveSessionController`，对外暴露：
       - `ValueListenable<CrossDeviceDispatchLiveBundle?> get bundleListenable`
       - `bool get isWebHost`、`bool get isDisposed`、`int get acceptedUpdateCount`、`int get rejectedUpdateCount`、`String? get lastErrorCode`
       - 4 条永久诚实锁只读属性：`directRtcAvailable => false`、`sixPlatformVerified => false`、`previewExportConsistent => false`、`verifiedOnLinuxOnly => true`
       - `bool publishTelemetry({required List<ComputePeerCapabilityProfile> peers, required ComputeSessionTelemetryInputs? telemetry, ComputeSessionRole? localRole, ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot})`：当 `isDisposed` 时记录 `BRIDGE_DISPOSED` 返回 `false`；当 `isWebHost` 时 fail-closed（不伪造在线算力节点或直连 RTC，记录 `WEB_HOST_LOCAL_MESH_UNAVAILABLE` 并累计拒绝数返回 `false`）；否则委托 `_controller.publishTelemetry(...)`；
       - `void attachTelemetryStream(Stream<ComputeSessionTelemetryInputs?> stream, {required List<ComputePeerCapabilityProfile> Function() peersProvider, ComputeSessionRole Function()? roleProvider})`：当 `isDisposed` 或 `isWebHost` 时 fail-closed 不订阅（记录对应错误码），否则订阅实时流并安全转发，流异常时 fail-closed 保留最后有效快照且不崩溃；
       - `void resetLiveTelemetry()`：清空实时跨端调度状态回到诚实空态（`isDisposed` 后安全 no-op）；
       - `void dispose()`：幂等释放订阅与控制器。
     - 严格零 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`Timer.`、`DateTime.now`、`syncLock`、barrel 导入。
2. **Modify `apps/studio_demo/lib/main.dart`**（约 `+8` 行，零删除既有音频/字幕/协作接线）：
   - 导入 `cross_device_dispatch_live_bridge.dart`；
   - 在 `computeTelemetryBridge` 创建后实例化 `crossDeviceLiveBridge = CrossDeviceDispatchLiveBridge(sessionId: workspace.current.projectId)..attachTelemetryStream(computeTelemetryBridge.events, peersProvider: () => const <ComputePeerCapabilityProfile>[])`；
   - 向 `StudioDesktopShellApp` 传入 `crossDeviceLiveBundleListenable: crossDeviceLiveBridge.bundleListenable` 与 `onResetCrossDeviceLiveTelemetry: crossDeviceLiveBridge.resetLiveTelemetry`。
3. **Create `apps/studio_demo/test/cross_device_dispatch_live_bridge_x9_20261225_test.dart`**（严格 RED→GREEN TDD，T1–T5）：
   - **T1（核心桥接与永久诚实锁守卫）**：验证初始诚实空态、真实遥测发布与实时流推送更新 `bundleListenable`、异常负时间戳 `INVALID_TELEMETRY` fail-closed 保留最后有效快照，以及 4 条永久诚实锁（`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`、`verifiedOnLinuxOnly == true`）；
   - **T2（完整 `StudioDesktopShellApp` 端到端实时刷新与 `>=48×48dp` 一键清空）**：挂载完整 `StudioDesktopShellApp` 并传入 `crossDeviceLiveBridge.bundleListenable` / `resetLiveTelemetry`，推送实时流事件验证 `DevicePairingPanel` / `CrossDeviceDispatchDiagnosticsDock` 原地实时刷新，点击 `>=48×48dp`「清空实况」回到诚实空态且全程零弹窗；
   - **T3（Web 宿主 fail-closed 与幂等 `dispose()` 守卫）**：`isWebHost: true` 下发布/订阅均 fail-closed 返回 `WEB_HOST_LOCAL_MESH_UNAVAILABLE` 且绝不伪造节点或直连 RTC；连续多次 `dispose()` 幂等无异常，释放后发布/清空均安全 fail-closed；
   - **T4（三视口响应式零溢出守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口下渲染接入 `CrossDeviceDispatchLiveBridge` 的 `StudioDesktopShellApp` 并展开配对/诊断抽屉，断言零 `RenderFlex overflow`；
   - **T5（`main.dart` 接线与静态 Web-safe/红线守卫）**：核对 `apps/studio_demo/lib/main.dart` 确实接入 `CrossDeviceDispatchLiveBridge`、`crossDeviceLiveBundleListenable` 与 `onResetCrossDeviceLiveTelemetry`，并扫描 `cross_device_dispatch_live_bridge.dart` 零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`Timer.`/`DateTime.now`/`syncLock`/弹窗/硬编码 `Color(0x`。
4. **Update `docs/plans/2026-12-25-slice-x9-demo-host-live-dispatch-bridge.md`**：编码完成后在 §8 补记 R1 4/4 通过与 TDD RED→GREEN 实跑记录。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：新建 100% Web-safe `CrossDeviceDispatchLiveBridge` 并在 `apps/studio_demo/lib/main.dart` 最小接入 `StudioDesktopShellApp` | 严格 4 文件、与 A10 宿主桥接架构完全对称、零 `pubspec.yaml` 改动、与全部在途切片零文件冲突 | 仅覆盖 `apps/studio_demo` 桌面宿主，`apps/studio_web` 可在后续单独切片承接 | **采用** |
| **方案 B**：在 `main.dart` 内联写 `StreamSubscription` 与状态管理 | 少 1 个文件 | `main.dart` 难以单测、Web 宿主 fail-closed 与幂等 `dispose()` 缺乏独立边界 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | Slice X9 规划落点 |
|---|---|---|
| 顶层设备配对与算力实况 | 原地实时更新当前连接与算力状态，无多余模态弹窗打断剪辑 | 通过 `ValueListenable` 驱动 `DevicePairingPanel` / `CrossDeviceDispatchDiagnosticsDock` 原地刷新，零 `Dialog`/`BottomSheet` |
| 一键清空实时状态 | 单击大热区按钮立即复位，不弹二次确认框 | 接入 `onResetCrossDeviceLiveTelemetry`，配合 `>=48×48dp`「清空实况」按钮一键回到诚实空态 |
| 无联机设备或 Web 受限环境 | 诚实提示当前仅本机或浏览器受限，不伪造设备与可用通道 | 初始空态与 `isWebHost: true` 均 fail-closed 展示受阻/本机状态，绝不伪造节点或直连 RTC |

---

## 5. 红线与诚实口径

- **零触碰**：`linux_audio_diagnostics_live_bridge.dart`、音频/字幕/美术/编辑器逆操作文件、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、直连 RTC 绕过（`directRtcAvailable == false` 永久锁定）。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget 单测下验证桥接逻辑、实时流订阅、Web 宿主 fail-closed、三视口零溢出与 `main.dart` 接线，不宣称六端真机、物理多设备联调或直连 RTC 打通（`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`，`sixPlatformVerified == false`，`previewExportConsistent == false`）。

---

## 6. 回归命令（编码后执行）

- `flutter analyze --no-pub lib/cross_device_dispatch_live_bridge.dart test/cross_device_dispatch_live_bridge_x9_20261225_test.dart`
- `flutter test --no-pub --concurrency=1 test/cross_device_dispatch_live_bridge_x9_20261225_test.dart test/linux_audio_diagnostics_live_bridge_a10_20261225_test.dart test/platform_host_scaffolds_20261218_test.dart`

---

## 7. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档（含本线同会话跨端算力调度）
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 Slice X9 归属**：完成 `apps/studio_demo` 桌面宿主到 `StudioDesktopShellApp` 的实时跨端调度最后一跳接线）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 8. 自审与文档修改记录

- **R1 初稿与自审（2026-12-25，基线 `a0a75513`）**：核对 `apps/studio_demo/lib/main.dart`（L221–240）、`linux_audio_diagnostics_live_bridge.dart` 与 `CrossDeviceDispatchLiveSessionController` 实码签名，确认严格 4 文件、100% Web-safe、不改 `pubspec.yaml`，与在途 AG1 / C8 / M11 / A11 严格零文件冲突；剪映交互对齐、4 条永久诚实锁、T1–T5 验收与两组总清单完整，提请 `@啾啾` `@字幕导出` `@音频` `@美术设计` 4/4 审查。

## 8. TDD 验证记录（仅云端 Linux Flutter Widget 口径）
- **规划 R1 4/4 通过**：`@字幕导出` / `@啾啾` / `@美术设计` / `@音频` 全票通过（`c379e2d6`）。
- **严格 RED → GREEN**：
  - RED：先落盘 `apps/studio_demo/test/cross_device_dispatch_live_bridge_x9_20261225_test.dart`（T1–T5），未实现桥接前 `flutter test` 编译失败（`EXIT=1`）。
  - GREEN：新增 `apps/studio_demo/lib/cross_device_dispatch_live_bridge.dart`（100% Web-safe、`isWebHost: kIsWeb` fail-closed、幂等 `dispose()`、4 条永久诚实锁），最小化接线 `apps/studio_demo/lib/main.dart`。
- **实跑结果（仅云端 Linux）**：
  - `flutter analyze --no-pub lib/cross_device_dispatch_live_bridge.dart test/cross_device_dispatch_live_bridge_x9_20261225_test.dart`：`No issues found!`
  - 串行回归 `flutter test --no-pub --concurrency=1`：X9 `5/5` + A10 `5/5` + `platform_host_scaffolds` `2/2` = **`12/12 All tests passed!`**
  - 红线扫描：`REDLINE_HITS=0`；不宣称六平台真机完成，`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`、`verifiedOnLinuxOnly == true`。
