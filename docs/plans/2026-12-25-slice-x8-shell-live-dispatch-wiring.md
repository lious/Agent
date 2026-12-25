# Slice X8 规划 R1：`StudioDesktopShellApp` → `ShellPanelControllers` → `DevicePairingPanel` 顶层壳实时跨端调度订阅与一键清空透传（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：跨端
- **基线**：`feat/studio-foundation-20261125` = **`322df4ad`**（已合入 X6 `32e73412`、A9 `68078337`、X7 `322df4ad`）
- **独立工作区 / 分支**：`/workspace/studio-x8-shell-live-wiring-20261225` · `kuaduan/x8-shell-live-wiring-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`、`packages/studio_editor_ui/lib/shell_panel_host.dart`、1 个全新测试文件及本规划文档（共 **4 文件**），不触碰 `workbench_session.dart`（`@啾啾` U9）、`apps/studio_demo/`（`@音频` A10）、`professional_workbench_panels.dart`（`@美术设计` M10）、`desktop_workbench_shell.dart` 及字幕新面板（`@字幕导出` C7），与当前所有在途切片严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `322df4ad`）

Slice X6 → X7 已完成 `CrossDeviceDispatchLiveSessionController` 与 `DevicePairingPanel` 的实时跨端调度订阅及一键清空能力，但顶层主壳尚未完成两跳透传：
1. `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:154,263,496` 目前仅接收并转发静态 `crossDeviceDiagnostics`，尚未暴露可选的 `crossDeviceLiveBundleListenable` 与 `onResetCrossDeviceLiveTelemetry`；
2. `packages/studio_editor_ui/lib/shell_panel_host.dart:69,381,418-429` 的 `ShellPanelControllers` 同样仅向 `DevicePairingPanel` 转发静态 `crossDeviceDiagnostics` 与旧 `crossDeviceDiagnosticsNotifier`，尚未将 X6/X7 实时捆绑包订阅与一键清空回调直通到 `StudioFeatureEntry.devicePairing` 抽屉面板。
3. 两份文件均已直接导入 `package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart`（分别位于 L40 与 L21，该子库已导出 `CrossDeviceDispatchLiveBundle`），因此本切片**零新增导入**、100% Web-safe。

---

## 2. 本切片方案（严格 4 文件，100% Web-safe，向后兼容）

1. **Modify `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`**（约 `+12` 行，零新增导入、零布局改动）：
   - `StudioDesktopShellApp` 新增 2 个可选字段（默认值 `null`，100% 向后兼容）：
     - `final ValueListenable<CrossDeviceDispatchLiveBundle?>? crossDeviceLiveBundleListenable;`
     - `final VoidCallback? onResetCrossDeviceLiveTelemetry;`
   - 在 `_StudioDesktopShellAppState` 创建 `ShellPanelControllers(...)`（L496 处）时原样透传上述 2 个字段。
2. **Modify `packages/studio_editor_ui/lib/shell_panel_host.dart`**（约 `+14` 行，零新增导入、零破坏既有 `crossDeviceDiagnosticsNotifier` 语义）：
   - `ShellPanelControllers` 新增对应 2 个可选字段：`crossDeviceLiveBundleListenable` 与 `onResetCrossDeviceLiveTelemetry`；
   - 在 `StudioFeatureEntry.devicePairing` 分支（L418–445）构造 `DevicePairingPanel` 时透传：
     - `crossDeviceLiveBundleListenable: crossDeviceLiveBundleListenable`
     - `onResetCrossDeviceLiveTelemetry: crossDeviceLiveBundleListenable == null ? null : onResetCrossDeviceLiveTelemetry`（当未接入实时订阅时严格不向 `DevicePairingPanel` 暴露清空回调，避免无效按钮）。
3. **Create `packages/studio_editor_ui/test/cross_device_dispatch_shell_live_wiring_x8_20261225_test.dart`**（严格 RED→GREEN TDD，T1–T5）：
   - **T1（向后兼容静态模式与 `null` 守卫）**：不传 `crossDeviceLiveBundleListenable`（即使误传 `onResetCrossDeviceLiveTelemetry`）挂载完整 `StudioDesktopShellApp` 并打开「跨设备配对」抽屉，保留既有静态/旧 `crossDeviceDiagnostics` 展示且不显示「清空实况」按钮、不触发回调。
   - **T2（完整 `StudioDesktopShellApp` 两跳端到端实时刷新 + 一键清空）**：挂载完整 `StudioDesktopShellApp` 并注入 `CrossDeviceDispatchLiveSessionController.bundleListenable` 与 `resetTelemetry`，打开「跨设备配对」抽屉、展开跨端调度诊断：推入 live 事件后原地刷新全部 4 条诊断带（同会话调度、三层传输与 `directRtcAvailable == false`、异构设备注册、传输健康），点击「清空实况」（`>=48×48dp`、零弹窗）后立即回到诚实空态。
   - **T3（Web 受阻诚实态与流异常 fail-closed 隔离）**：在 `StudioDesktopShellApp(pairingIsWeb: true, ...)` 下接入受阻/异常 live controller，验证诚实展示 Web 浏览器限制与 `STREAM_ERROR` fail-closed，绝不伪造直连 RTC 可用或六端已验证。
   - **T4（三视口响应式零溢出守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口下挂载完整 `StudioDesktopShellApp` 并打开跨设备配对面板与实时诊断区，验证零 `RenderFlex overflow`、零弹窗、全部交互热区 `>=48×48dp`。
   - **T5（静态 Web-safe 与红线守卫）**：扫描 `studio_desktop_shell_app.dart` 与 `shell_panel_host.dart`，确认零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`/`syncLock`，且永久诚实锁与旧静态入口零回归。
4. **Create `docs/plans/2026-12-25-slice-x8-shell-live-dispatch-wiring.md`**（本规划文档）。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：沿 `StudioDesktopShellApp` → `ShellPanelControllers` → `DevicePairingPanel` 做两跳可选参数透传，并在 `ShellPanelControllers` 同步守卫 `crossDeviceLiveBundleListenable == null` | 仅改 2 个源码文件（共约 `+26` 行）、零新增导入、100% 向后兼容、严格零文件冲突，与 A9 架构对称，可直接为后续 Slice X9（`apps/studio_demo` + `apps/studio_web` 真实宿主接线）铺平接口 | 真实桌面/Web `main.dart` 入口接线留待独立切片 X9 | **采用** |
| **方案 B**：在本切片里一并修改 `apps/studio_demo/lib/main.dart` | 一步打通桌面入口 | 与 `@音频` 在途 Slice A10（`1d7ba7d4`）修改同一 `apps/studio_demo/lib/main.dart` 造成冲突，违反小步零冲突原则 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 进入主工作台默认首屏 | 跨设备配对与实时算力调度不抢占画布/时间线首屏，绝不弹阻塞式弹窗 | 通过既有工具栏「跨设备配对」抽屉按需展开，默认折叠、零弹窗 |
| 查看多设备实时调度状态 | 打开抽屉后原地实时刷新当前会话算力/传输状态，无需关掉重开 | `StudioDesktopShellApp` 直通 `CrossDeviceDispatchLiveBundle` 实时订阅，事件到达即原地更新 |
| 清空当前观测重新开始 | 一键清空、触控友好、原地回空态 | 「清空实况」按钮 `>=48×48dp`，仅在存在实时订阅时出现并直连 `onResetCrossDeviceLiveTelemetry` |
| 窄屏与横屏小视口工作台 | 面板内容流式折行不裁切、不溢出 | `1280×800` / `390×844` / `844×390` 三视口实测零 `RenderFlex overflow` |

---

## 5. 红线与诚实口径

- **零触碰**：`workbench_session.dart`、`apps/studio_demo/`、`apps/studio_web/`、`professional_workbench_panels.dart`、`desktop_workbench_shell.dart`、`device_pairing_panel.dart`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、字幕/音频/编辑器逆操作文件。
- **永久诚实锁不变**：`directRtcAvailable == false`（托管网络策略下不重试、不绕过直连 RTC）、`sixPlatformVerified == false`、`previewExportConsistent == false`、`physicalPresentationVerified == false`、`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`。
- **仅云端 Linux 验证口径**：仅在云端 Linux Flutter Widget 单测下验证主壳两跳实时订阅透传、一键清空、fail-closed 与三视口布局，不宣称六端真机、物理多设备联调或直连 RTC 打通。

---

## 6. 两组总清单位置映射

- **开发待办总清单**：`XD10` 同会话跨端算力调度主壳实时诊断透传（承接 X6/X7，打通主壳两跳，为下一刀 X9 接入 `apps/studio_demo` / `apps/studio_web` 就绪）。
- **商业化发行缺口清单**：跨端运行态诚实可视化与受限宿主 fail-closed 收口（仅云端 Linux Widget 口径，不提前翻绿六端真机验收）。

---

## 7. 云端 Linux 验收命令（编码后实跑）

```bash
flutter analyze --no-pub \
  lib/studio_desktop_shell_app.dart \
  lib/shell_panel_host.dart \
  test/cross_device_dispatch_shell_live_wiring_x8_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/cross_device_dispatch_shell_live_wiring_x8_20261225_test.dart \
  test/device_pairing_live_dispatch_wiring_x7_20261225_test.dart \
  test/cross_device_dispatch_live_dock_x6_20261225_test.dart \
  test/workbench/audio_diagnostics_shell_live_wiring_a9_20261225_test.dart \
  test/main_shell_p0a_diagnostics_entrypoints_20261219_test.dart \
  test/xd10_shell_diagnostics_bridge_20261219_test.dart
```

---

## 8. 自审与修改记录

- **R1（2026-12-25，基线 `322df4ad`）**：自审确认严格 4 文件、零新增导入、100% Web-safe、向后兼容、与在途 U9 / A10 / M10 / C7 严格零文件冲突；显式守卫 `crossDeviceLiveBundleListenable == null` 时不向 `DevicePairingPanel` 透传 `onResetCrossDeviceLiveTelemetry`；剪映交互对齐、永久诚实锁与 T1–T5 验收完整，提请 4/4 同伴审查。
- **TDD 编码与验证实录（2026-12-25，齐 4/4 后执行：字幕导出 / 啾啾 / 美术设计 / 音频全票通过 R1 `664da110`）**：
  - 已落实 `@啾啾` 对 T5 静态扫描的非阻塞提醒（保留 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:studio_sdk/studio_sdk.dart`/`syncLock` 守卫）。
  - 纯净 RED：`flutter test --no-pub --concurrency=1 test/cross_device_dispatch_shell_live_wiring_x8_20261225_test.dart` → `PURE_RED_EXIT_CODE=1`（仅报 `StudioDesktopShellApp` 与 `ShellPanelControllers` 缺少 `crossDeviceLiveBundleListenable` / `onResetCrossDeviceLiveTelemetry` 命名参数）。
  - GREEN & 静态分析：`flutter analyze --no-pub lib/studio_desktop_shell_app.dart lib/shell_panel_host.dart test/cross_device_dispatch_shell_live_wiring_x8_20261225_test.dart` → `No issues found!`。
  - 串行回归（仅云端 Linux Flutter Widget 口径）：X8 `5/5` + X7 `5/5` + X6 `6/6` + A9 `5/5` + `main_shell_p0a_diagnostics_entrypoints_20261219` `4/4` + `xd10_shell_diagnostics_bridge_20261219` `5/5` = `30/30 All tests passed!`。
