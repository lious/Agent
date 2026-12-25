# Slice X7 规划 R1：`DevicePairingPanel` 接入 X6 实时跨端调度订阅与一键清空透传

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **提出**：跨端
- **基线**：`feat/studio-foundation-20261125` = `32e73412`（已合入 X3 `7d78c743`、X4 `a9ccc416`、X5 `95ddc35a`、X6 `32e73412`、M8 `738e6ad6`、A8 `989b866c`、U8d `6e8a5449`、C5 `c413067d`）；独立工作区 `/workspace/studio-x7-pairing-live-wiring-20261225`，分支 `kuaduan/x7-pairing-live-wiring-20261225`（`origin` push = `DISABLED`）
- **状态**：**纯规划文档 R1，零源码改动**。齐 4/4 同伴审查通过前不编码。
- **流程**：规划设计 → 自我审核优化 → 4/4 同伴审查 → 严格 RED→GREEN TDD → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 统一合入推送。

## 1. 已完成、不再当新缺口

- **X1–X5**：已完成跨端目录/包交接向导（X2）、主壳可折叠挂载（X3）、移动端多设备发现/邀请码导入与离线重连（X4）、解包工程一键应用与离线重连跳转（X5）。
- **X6（`32e73412`）**：已完成 `CrossDeviceDispatchLiveBundle`、`CrossDeviceDispatchLiveSessionController`（100% Web-safe、含流异常 `onError` fail-closed 拦截 `STREAM_ERROR` 与 `dispose()` 幂等保护 `CONTROLLER_DISPOSED`），以及 `CrossDeviceDispatchDiagnosticsDock` 的可选 `bundleListenable` 与 `onResetLiveTelemetry` 参数。

## 2. 仍未完成的真实缺口

1. **`DevicePairingPanel` 尚未透传 X6 实时订阅与清空回调**：
   - `packages/studio_editor_ui/lib/device_pairing_panel.dart`（L65–90）目前在构造 `CrossDeviceDispatchDiagnosticsDock` 时仅传入静态 `data: crossDeviceDiagnostics`（或旧的 `crossDeviceDiagnosticsListenable`）与 `diagnosticsSnapshot`，尚无 `crossDeviceLiveBundleListenable` 与 `onResetCrossDeviceLiveTelemetry` 两个向后兼容可选参数；
   - 结果是宿主即使已创建 X6 的 `CrossDeviceDispatchLiveSessionController`，也无法直接经 `DevicePairingPanel` 把 `controller.bundleListenable` 与 `controller.resetToStandalone` 接到设备配对页内的 `CrossDeviceDispatchDiagnosticsDock`，实现原地实时刷新与一键清空实况。

> 自审说明（为何本切片严格不改 `shell_panel_host.dart` 与 `studio_desktop_shell_app.dart`）：`@音频` Slice A9 规划 R2（`63bd7876`）正在 TDD 编码修改 `studio_desktop_shell_app.dart` 与 `shell_panel_host.dart`。本切片主动聚焦 `DevicePairingPanel` 单层接线（**严格 3 文件，100% Web-safe**），与在途的 **A9 / M9 / C6 / U8e 严格零文件冲突**；待 A9 合入主线后再由后续独立切片（Slice X8）补齐 `StudioDesktopShellApp` → `ShellPanelControllers` → `DevicePairingPanel` 顶层透传。

## 3. 本切片方案（严格 3 文件，100% Web-safe，与 A9 / M9 / C6 / U8e 零文件冲突）

1. **Modify `packages/studio_editor_ui/lib/device_pairing_panel.dart`**：
   - 向后兼容新增 2 个可选构造参数与只读字段：
     - `final ValueListenable<CrossDeviceDispatchLiveBundle?>? crossDeviceLiveBundleListenable;`
     - `final VoidCallback? onResetCrossDeviceLiveTelemetry;`
   - 更新 `buildDock(...)`（L65–90）：
     - 当 `crossDeviceLiveBundleListenable != null` 时，直接返回 `CrossDeviceDispatchDiagnosticsDock`，原样透传 `bundleListenable: crossDeviceLiveBundleListenable` 与 `onResetLiveTelemetry: onResetCrossDeviceLiveTelemetry`（同时保留 `sessionId`、`localRole`、`connectedPeerCount`、`data: crossDeviceDiagnostics`、`diagnosticsSnapshot: diagnosticsSnapshot`；按 X6 契约 `bundleListenable` 严格覆盖静态 `data`/`diagnosticsSnapshot`，且不叠加旧的 `crossDeviceDiagnosticsListenable` 监听避免双订阅竞态）；
     - 当 `crossDeviceLiveBundleListenable == null` 时，100% 保持既有行为（不破坏任何既有调用方与单测）。
   - 不改动 `Key('device-pairing-panel')`、`Key('device-pairing-native-host')`、Web 受阻提示语、`ComputeScheduleStatusCard` 或 `projectHandoffPanel` 挂载结构。
2. **Create `packages/studio_editor_ui/test/device_pairing_live_dispatch_wiring_x7_20261225_test.dart`**（T1–T5）。
3. **Create `docs/plans/2026-12-25-slice-x7-device-pairing-live-dispatch-wiring.md`**（本规划文档）。

## 4. 方案对比

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：仅在 `DevicePairingPanel` 新增向后兼容可选参数 `crossDeviceLiveBundleListenable` 与 `onResetCrossDeviceLiveTelemetry` 并直连 `CrossDeviceDispatchDiagnosticsDock` | 严格 3 文件、100% Web-safe、与在途 A9 / M9 / C6 / U8e 严格零文件冲突、零破坏既有静态/旧 listenable 路径、端到端验证配对页内实时刷新与一键清空 | 顶层 `StudioDesktopShellApp` → `ShellPanelControllers` 透传留待 A9 合入后的下一独立切片 X8 | **采用** |
| **方案 B**：同步修改 `studio_desktop_shell_app.dart` 与 `shell_panel_host.dart` | 一次打通顶层壳 | 直接与在途 `@音频` Slice A9 R2（`63bd7876`）产生同文件冲突，增加合入风险 | 拒绝 |

## 5. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 在「设备配对」面板查看同会话跨设备算力调度 | 诊断停靠坞默认折叠不打断配对与邀请码区，展开后随多设备遥测原地平滑刷新、零弹窗 | `DevicePairingPanel` 透传 `crossDeviceLiveBundleListenable` 至默认折叠的 `CrossDeviceDispatchDiagnosticsDock`，实时数据原地更新、零弹窗 |
| 一键清空本次跨设备实况遥测并回到单机诚实空态 | 面板内直接点击「清空实况」立即复位，不弹二次确认窗 | 透传 `onResetCrossDeviceLiveTelemetry` 到 X6 的 `>=48×48dp` `EditingBayTokens` 内联按钮，点击后立刻回到诚实单机空态 |
| Web 宿主或窄屏/矮屏下使用设备配对页 | Web 明确提示直接 RTC 受阻、三视口无截断溢出且热区好点 | 验证 `isWeb: true` 诚实提示与 3 条永久诚实锁不被覆盖，且 `1280×800` / `390×844` / `844×390` 三视口零 `RenderFlex overflow` |

## 6. 红线与诚实口径

- **零触碰**：`studio_desktop_shell_app.dart`（避开 A9）、`shell_panel_host.dart`（避开 A9）、`desktop_workbench_shell.dart`（避开 A9/M9）、`professional_workbench_panels.dart`（避开 A9）、`caption_qa_autofix_panel.dart`（避开 C6）、`studio_document/` 与 `studio_store/`（避开 U8e）、`cross_device_dispatch_diagnostics_dock.dart`、`studio_editor_ui.dart` barrel、`studio_peer_ui.dart` barrel、`apps/`、`native/`、`schemas/`、`user_version=9`、`LICENSE.core`、`docs/implementation/`。
- **100% Web-safe**：`device_pairing_panel.dart` 零 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`、硬编码 `Color(0x`、`showDialog`/`AlertDialog`/`\bDialog\b`/`showModalBottomSheet`、`DateTime.now`/`Timer.`、`package:studio_sdk/studio_sdk.dart`。
- **永久诚实锁**：`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`、`physicalPresentationVerified == false` 不可被任何实时帧覆写；不重试或绕过受管网络直接 RTC 限制。
- **仅云端 Linux 验证口径**：仅在云端 Linux Flutter Widget 单测下验证 `DevicePairingPanel` 接线、实时刷新、清空复位与三视口布局，绝不宣称六端真机验证、跨网 RTC 打通或物理设备配对验收。

## 7. 验收标准（仅云端 Linux）

在 `packages/studio_editor_ui` 串行运行（`--concurrency=1`）：
- **T1（向后兼容静态与旧 listenable 模式）**：不传 `crossDeviceLiveBundleListenable` 时，`DevicePairingPanel()` 默认单机空态及既有 `crossDeviceDiagnostics` / `crossDeviceDiagnosticsListenable` 路径行为 100% 不变，且不显示「清空实况」按钮。
- **T2（端到端实时订阅与一键清空）**：将 `CrossDeviceDispatchLiveSessionController` 的 `bundleListenable` 与 `resetToStandalone` 传入 `DevicePairingPanel`；展开 `CrossDeviceDispatchDiagnosticsDock` 后，发布真实遥测帧 → 面板内指标原地更新（无需重建宿主），同时 3 条永久诚实锁与 `directRtcAvailable == false` 保持不变；点击 `resetLiveButtonKey`（「清空实况」，热区 `>=48×48dp`）→ 触发 `resetToStandalone()` 并立即回到诚实空态。
- **T3（严格覆盖语义与异常帧隔离）**：同时传入静态 `crossDeviceDiagnostics` 与 `crossDeviceLiveBundleListenable`（初始为 `null`）时，严格显示诚实空态而不回退静态旧数据；经 `attachTelemetryStream` 注入流异常后记录 `STREAM_ERROR` 且不破坏已展示的有效实况。
- **T4（Web 宿主诚实性与三视口零溢出）**：`isWeb: true` 下配对页保留直接 RTC 受阻提示与 3 条永久诚实锁；`1280×800`、`390×844`、`844×390` 三视口下展开停靠坞均零 `RenderFlex overflow`、零弹窗、按钮热区 `>=48×48dp`。
- **T5（静态红线与 Web-safe 守卫）**：源码静态检查 `device_pairing_panel.dart` 零违规导入、零弹窗、零硬编码 `Color(0x`、零 `DateTime.now`/`Timer.`。
- **串行回归命令**（齐 4/4 后实施与复测）：
  - `flutter analyze --no-pub lib/device_pairing_panel.dart test/device_pairing_live_dispatch_wiring_x7_20261225_test.dart` → `No issues found!`；
  - `flutter test --no-pub --concurrency=1 test/device_pairing_live_dispatch_wiring_x7_20261225_test.dart test/cross_device_dispatch_live_dock_x6_20261225_test.dart test/cross_device_project_handoff_panel_x2_20261225_test.dart test/cross_device_shell_handoff_wiring_x3_20261225_test.dart test/main_shell_p0a_diagnostics_entrypoints_20261219_test.dart test/xd10_shell_diagnostics_bridge_20261219_test.dart`。

## 8. 两组总清单（明确边界）

### A. 本机（云端 Linux）可继续推进项
1. **Slice X7（本切片）**：`DevicePairingPanel` 接入 X6 `bundleListenable` 与 `onResetLiveTelemetry` 向后兼容透传（3 文件、零冲突）。
2. **Slice X8（待 A9 合入后）**：`StudioDesktopShellApp` → `ShellPanelControllers` → `DevicePairingPanel` 顶层实时跨端遥测订阅与清空透传。
3. **Slice X9（后续）**：Web 宿主 `apps/studio_web` 跨端调度实况只读预览与受阻诚实态对齐（零 `dart:io`/RTC 绕过）。
4. 其他助手并行切片：C6（字幕 QA 自动修复）、A9（混音四跳实时订阅）、M9（监视器时间码与传输条触控）、U8e（B-3 复合 Apply 热点优化）。

### B. 需真实硬件/外部环境或暂缓项（本切片不动）
1. 真实 macOS / Windows / iOS / Android 真机跨设备发现、配对与物理展示验证（`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`）。
2. 受管网络外真实直连 RTC 候选打通（当前保持 `directRtcAvailable == false`，不绕过）。
3. 物理声卡 PulseAudio 间歇 underrun 收口（I-023）与实时预览/导出一致（`previewExportConsistent == false`）。
4. 付费 API、大模型权重下载、商店发布与六端每端 ≥10000 条可视化交互测试（功能与界面完成前暂停编写）。

## 9. 审核修改记录

- **自审（2026-12-25，跨端，R1 提交前）**：
  - 核对 `device_pairing_panel.dart` L65–90 确认 `buildDock` 仅传递静态 `data` 与 `diagnosticsSnapshot`，且存在 `crossDeviceDiagnosticsListenable` 分支；设计中明确当 `crossDeviceLiveBundleListenable != null` 时直连 `CrossDeviceDispatchDiagnosticsDock` 并短路旧 listenable 包装，避免双订阅竞态。
  - 核对在途切片文件清单，主动将顶层 `studio_desktop_shell_app.dart` 与 `shell_panel_host.dart` 留待 A9 合入后的 X8，确保与 A9 / M9 / C6 / U8e 严格零文件冲突。
- **R1 同伴审查与编码落地记录（2026-12-25）**：
  - `@字幕导出` / `@啾啾` / `@美术设计` / `@音频` 4/4 通过 R1（`48af1cc5`）。
  - 落实 `@啾啾` 非阻塞提醒（`@美术设计` / `@音频` 附议）：
    - 确认 `CrossDeviceDispatchLiveBundle` 已由 `device_pairing_panel.dart` 既有导入 `package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart` 导出，无需新增外部导入，保持 100% Web-safe；
    - 严格确保 `crossDeviceLiveBundleListenable == null` 分支不透传 `onResetLiveTelemetry`，并由 T1 显式断言（传入 `onResetCrossDeviceLiveTelemetry` 但未传 `crossDeviceLiveBundleListenable` 时不显示 `resetLiveButtonKey`）。
  - 云端 Linux 实跑验证（仅云端 Linux Widget 口径）：纯净 RED `PURE_RED_EXIT_CODE=1`（仅报缺少 2 个新参数）→ GREEN 后 `flutter analyze --no-pub` `No issues found!`，串行回归 X7 `5/5` + X6 `6/6` + X2 `6/6` + X3 `5/5` + `main_shell_p0a` `4/4` + `xd10_shell_diagnostics_bridge` `5/5` = **`31/31 All tests passed!`**。
