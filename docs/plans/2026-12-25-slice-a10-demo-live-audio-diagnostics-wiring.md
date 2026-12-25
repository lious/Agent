# Slice A10 规划 R1：`apps/studio_demo` 桌面宿主实时音频诊断接线与可注入采样桥接（2026-12-25 Asia/Shanghai）

- **工作区 / 分支 / 基线**：`/workspace/studio-audio-a10-demo-live-wiring-20261225` · 分支 `audio/a10-demo-live-wiring-20261225` · 基线 **`68078337`**（Slice A9 合入后最新主线）· `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `apps/studio_demo/` 下 3 个文件 + 本规划文档（共 **4 文件**），不触碰 `packages/studio_editor_ui/`、`packages/studio_document/`、`packages/studio_store/`、`schemas/`、`native/`，与在途 **C7 / U9 / X7 / M10 / X8** 严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `68078337`）

Slice A7 → A8 → A9 已在 `packages/studio_editor_ui` 内打通实时音频诊断链路：
- **A7**：`I023LiveTelemetryCollector` + `AudioDiagnosticsDock.dataListenable` / `onResetLiveCapture`；
- **A8**：`AudioDiagnosticsLiveSessionController`（含 V-024 缓存、趋势基线派生、Web 宿主 `WEB_HOST_PULSE_UNAVAILABLE` 与伪造快照 fail-closed、幂等 `dispose()`）；
- **A9（`68078337`）**：`StudioDesktopShellApp` → `ShellPanelControllers` → `DesktopWorkbenchShell` L1256 → `ProfessionalInspector` → `AudioDiagnosticsDock` 四跳向后兼容透传。

但核查真实桌面入口 `apps/studio_demo/lib/main.dart:227-229` 可见，桌面应用仍只传入静态 `audioDiagnostics: AudioDiagnosticsHostAdapter.buildLinuxDesktopHostBundle()`，尚未把 `AudioDiagnosticsLiveSessionController` 通过 `audioDiagnosticsListenable` 与 `onResetAudioLiveCapture` 接进真实宿主，导致桌面端运行态仍停留在静态快照、无法实时刷新或内联一键重置。

---

## 2. 本切片方案（严格 4 文件，100% Web-safe，零冲突）

1. **New `apps/studio_demo/lib/linux_audio_diagnostics_live_bridge.dart`**：
   - 定义 `LinuxAudioDiagnosticsLiveBridge`（可注入 `isWebHost` 默认取 `kIsWeb`、可选 `baselineSoakRuns` 与可选 `fallbackStaticBundle`），内部持有 `AudioDiagnosticsLiveSessionController`：
     - `ValueListenable<AudioDiagnosticsDockData?> get diagnosticsListenable`；
     - `AudioDiagnosticsDockData get fallbackStaticBundle`（向后兼容静态兜底）；
     - `void resetLiveCapture()`（安全代理到 `controller.resetLiveCapture()`，已 `dispose()` 时 fail-closed 不抛异常）；
     - `I023LiveSampleResult ingestPulsePhaseSample(...)` 与 `I023LiveRunCompletionResult completePulseSoakRun(...)`（代理 `controller` 对应方法，保留全部 fail-closed 校检与官方 `pa_mainloop_prepare(loop, 2000)/poll/dispatch` 路径口径，绝不绕过）；
     - `bool get isDisposed` 与幂等 `void dispose()`。
   - 保持 100% Web-safe（仅使用 `package:flutter/foundation.dart`、`package:studio_audio_dsp/studio_audio_dsp.dart` 与 `package:studio_editor_ui/studio_editor_ui.dart` 或具体子库，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`Timer.`/`DateTime.now`/`syncLock`）。
2. **Edit `apps/studio_demo/lib/main.dart`**（极简 ~10 行接线）：
   - 在 `main()` 中创建 `final audioDiagnosticsBridge = LinuxAudioDiagnosticsLiveBridge();`；
   - 在 `StudioDesktopShellApp(...)` 构造中传入：
     - `audioDiagnostics: audioDiagnosticsBridge.fallbackStaticBundle`
     - `audioDiagnosticsListenable: audioDiagnosticsBridge.diagnosticsListenable`
     - `onResetAudioLiveCapture: audioDiagnosticsBridge.resetLiveCapture`
   - 不改 `SkillImportHost`、`computeTelemetryBridge`、`PeerPanel`、`captionDeliveryDiagnosticsResolver` 及任何非音频代码。
3. **New `apps/studio_demo/test/linux_audio_diagnostics_live_bridge_a10_20261225_test.dart`**（严格 RED→GREEN TDD，T1–T5）：
   - **T1（桌面宿主实时采集、趋势派生与诚实锁守卫）**：桌面模式（`isWebHost: false`）下通过 `LinuxAudioDiagnosticsLiveBridge` 录入 5 轮 `I023PulsePhaseSample` 并完成 soak，验证 `diagnosticsListenable` 实时产出完整 `AudioDiagnosticsDockData` 且全部永久诚实锁不变（`clockSource == "pulse-service-noninterpolated"`、`i023Closed == false`、`canCloseI023 == false`、`physicalPresentationVerified == false`、`verifiedOnLinuxNullSinkOnly == true`、`singleRunPassIsSufficient == false`、`provesPhysicalHardwareFix == false`、`defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`）；调用 `resetLiveCapture()` 后回到诚实空态。
   - **T2（端到端 `StudioDesktopShellApp` 桌面宿主接线验证）**：以与 `main.dart` 一致的三参方式构建完整 `StudioDesktopShellApp`，展开「混音」检视器中的 `AudioDiagnosticsDock`，通过桥接推送实时样本验证全部 6 条诊断带原地刷新，点击「重置实时采集」（`>=48×48dp`、零弹窗）后立即回到诚实空态。
   - **T3（Web 宿主 fail-closed、伪造快照拦截与幂等 `dispose()`）**：`isWebHost: true` 时拒绝采集（`WEB_HOST_PULSE_UNAVAILABLE`）并保持诚实空态；非法 `clockSource` 伪造快照被 fail-closed 拒绝；`dispose()` 幂等且释放后写入/重置均安全拒收零异常。
   - **T4（三视口响应式守卫）**：`1280×800` / `390×844` / `844×390` 下经桥接接入的 `StudioDesktopShellApp` 零 `RenderFlex overflow`、零弹窗、全部音频诊断交互热区 `>=48×48dp`。
   - **T5（静态接线与 Web-safe 红线守卫）**：验证 `apps/studio_demo/lib/main.dart` 已真实接线 `LinuxAudioDiagnosticsLiveBridge`、`audioDiagnosticsListenable` 与 `onResetAudioLiveCapture`；验证 `linux_audio_diagnostics_live_bridge.dart` 零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`Timer.`/`DateTime.now`/`syncLock`。
4. **New `docs/plans/2026-12-25-slice-a10-demo-live-audio-diagnostics-wiring.md`**（本规划文档）。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）**：新增 100% Web-safe `LinuxAudioDiagnosticsLiveBridge` 并在 `apps/studio_demo/lib/main.dart` 极简接线 3 个参数 | 把 A7→A8→A9 主链路真正接通到桌面入口 `apps/studio_demo`，严格零文件冲突，支持桌面与 Web 宿主统一 fail-closed 口径，便于单测与后续接真实 Pulse 回调 | 物理声卡真实长时间 soak 仍需后续在带物理声卡的 Linux 宿主机执行 | **采用** |
| **方案 B**：在 `main.dart` 中直接开 `Timer.periodic` 轮询或非阻塞 `iterate + sleep` 拉取原生 Pulse 状态 | 看似「自动刷新」 | 违反 I-023 官方 `prepare/poll/dispatch` 红线与零 `Timer.` 规范，且易引入竞态与假阳性 | **拒绝** |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
| --- | --- | --- |
| 进入工作台默认视野 | 专业诊断默认折叠、不抢占监视器与时间线首屏，绝不弹阻塞式对话框 | `StudioDesktopShellApp` 启动时 `AudioDiagnosticsDock` 仍默认折叠，零弹窗 |
| 展开音频诊断查看实时运行态 | 在「混音」右侧检视器内原地实时刷新，无需手动切页或刷新窗口 | `apps/studio_demo` 直接注入 `audioDiagnosticsListenable`，样本到达即原地更新 6 条诊断带 |
| 重新开始一轮观测 | 一键清空当前实况，按钮触控友好且立即反馈 | `onResetAudioLiveCapture` 直连桥接 `resetLiveCapture()`，`>=48×48dp` 热区点击即回诚实空态 |
| 受限宿主（如 Web）或无采集数据 | 明确展示当前未采集/受限原因，不展示假数据或静默报错 | `kIsWeb` 时 `isWebHost: true` fail-closed（`WEB_HOST_PULSE_UNAVAILABLE`），空态诚实提示 |

---

## 5. 红线与永久诚实锁

- **官方路径不可绕过**：I-023 官方路径保持 `pa_mainloop_prepare(loop, 2000)/poll/dispatch`，绝不用非阻塞 `iterate` + 无条件 `sleep` 绕过；单次全绿不代表间歇 underrun 已修好。
- **永久诚实锁不变**：`clockSource == "pulse-service-noninterpolated"`、`physicalPresentationVerified == false`、`i023Closed == false`、`canCloseI023 == false`、`verifiedOnLinuxNullSinkOnly == true`、`singleRunPassIsSufficient == false`、`provesPhysicalHardwareFix == false`、`defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`、`verifiedOnLinuxCpuOnly == true`、`platformReviewAccepted == false`。
- **绝不触碰**：字幕导出、编辑器逆操作矩阵、跨端/RTC、`SetAudioTrackState` 语义、`syncLock`、`LimiterExportAdmission` 官方门禁、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、`native/`。
- **验收口径**：仅云端 Linux 纯 Dart/Flutter Widget 口径，不宣称物理声卡、真机、六端或商业化发行验收通过。

---

## 6. 回归命令

```bash
cd apps/studio_demo
flutter analyze --no-pub \
  lib/linux_audio_diagnostics_live_bridge.dart \
  lib/main.dart \
  test/linux_audio_diagnostics_live_bridge_a10_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/linux_audio_diagnostics_live_bridge_a10_20261225_test.dart \
  test/program_compositor_product_wiring_test.dart \
  test/platform_host_scaffolds_20261218_test.dart
```

---

## 7. 两组总清单（明确边界）

- **接下来要做**：
  1. **Slice A10（本切片）**：`apps/studio_demo` 桌面宿主接线 `LinuxAudioDiagnosticsLiveBridge`（打通 A7→A8→A9→A10 完整桌面实时音频诊断链路）。
  2. **Slice A11（后续）**：在 `AudioDiagnosticsDock` 内提供可复现只读 JSON 诊断摘要导出/复制（仅纯 Dart 序列化，不写磁盘、零弹窗、携带全部永久诚实锁），方便用户或排障时一键留证。
  3. **物理硬件真机阶段（待具备物理声卡 Linux 宿主机后）**：基于官方 `prepare/poll/dispatch` 路径执行多轮真实物理声卡 startup/resume 长稳 soak，未达标绝不关闭 I-023。
- **明确不做**：
  1. 不以非阻塞 `iterate + sleep` 或 `Timer.periodic` 绕过官方 Pulse 路径；
  2. 不擅自开启 `syncLock`、不改动官方 `LimiterExportAdmission` 门禁或宣称 I-023/V-024 已关闭；
  3. 不触碰字幕导出、跨端/RTC 或编辑器逆操作主路径，不宣称真机/六端验收通过。

---

## 8. 文档修改记录

- **R1 初稿与自审（2026-12-25）**：基于主线 `68078337`（Slice A9 合入后）实码核对 `apps/studio_demo/lib/main.dart:227-229` 仅传静态 `audioDiagnostics` 的缺口，起草纯规划 R1（严格 4 文件、100% Web-safe、与在途 C7/U9/X7/M10 严格零文件冲突），提请 `@啾啾` `@字幕导出` `@跨端` `@美术设计` 4/4 审查。
- **TDD 编码与自验（2026-12-25，4/4 通过后实施）**：
  - 全部落实同伴非阻塞编码提醒：① 不改 `apps/studio_demo/pubspec.yaml`，直接导入纯 Dart Web-safe `package:studio_sdk/src/audio/i023_pulse_*.dart`（`@啾啾`）；② 不导入含 `dart:io` 的 `package:studio_editor_ui/studio_editor_ui.dart` barrel，直接导入 `audio_diagnostics_dock.dart` 与 `audio_diagnostics_host_adapter.dart`（`@啾啾`）；③ 统一对齐实码类型名 `AudioDiagnosticsBundleData`（`@美术设计`）。
  - 严格先 RED（`PURE_RED_EXIT_CODE=1`，缺 `lib/linux_audio_diagnostics_live_bridge.dart`）后 GREEN；云端 Linux 实跑 `flutter analyze --no-pub` **`No issues found!`**，串行回归 A10 `5/5` + `program_compositor_product_wiring_test` `6/6` + `platform_host_scaffolds_20261218_test` `2/2` = **`13/13 All tests passed!`**。
