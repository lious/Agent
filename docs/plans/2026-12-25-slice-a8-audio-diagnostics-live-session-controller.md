# Slice A8 规划 R1：`AudioDiagnosticsLiveSessionController`（I-023 实时会话控制器与 V-024 缓存合并桥接）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **提出**：音频
- **基线**：基于已获 4/4 复测通过的 Slice A7（`e5e46643`），独立工作区 `/workspace/studio-audio-a8-live-session-controller-20261225`，分支 `audio/a8-live-session-controller-20261225`（`origin` push = `DISABLED`）
- **状态**：R1 已齐 4/4（美术设计 ✅ / 啾啾 ✅ / 跨端 ✅ / 字幕导出 ✅），A7 已合入主线 `946e65e6`；已按严格 RED→GREEN TDD 完成实现与云端 Linux 验证。
- **流程**：规划设计 → 自我审核优化 → 4/4 同伴审查 → 严格 RED→GREEN TDD → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 统一合入推送。

## 1. 已完成、不再当新缺口

- **Slice A7（`e5e46643`，已齐 4/4 待合入）**：已提供纯 Dart Web-safe 的 `I023PulseLiveTelemetryCollector` 与支持 `ValueListenable<AudioDiagnosticsBundleData?>` / `onResetLiveCapture` 实时订阅刷新的 `AudioDiagnosticsDock`。
- **`AudioDiagnosticsHostAdapter`**：已支持运行真实 V-024 DSP 校验并基于真实 I-023 轮次派生 `closureSoakReport` / `trendBaseline` / `trendCandidate` / `closureTrendReport`。

## 2. 仍未完成的真实缺口

1. **采集器与 UI 订阅之间缺少状态控制器，且直接反复调用 `buildLinuxDesktopHostBundle` 会重复重跑 V-024 DSP**：
   - `AudioDiagnosticsHostAdapter.buildLinuxDesktopHostBundle()` 每次调用都会重新执行 0.25s–1.0s 的真实 V-024 DSP 校验（`_runRealV024Parity` / `_buildAllFourV024Records`）。若桌面播放循环在每次 `startup`/`resume`/`seek`/`deviceRebind` 状态刷新时直接调它，会拖慢实时 UI 线程。
   - 目前缺少一个 100% Web-safe 的会话控制器，能够：
     - 将一次性的真实 V-024 校验结果缓存为会话基线（不造假、不重复重跑）；
     - 持有 `I023PulseLiveTelemetryCollector` 与 `ValueNotifier<AudioDiagnosticsBundleData?>`；
     - 在合法 Pulse JSON 写入或 `completeRun` 后增量派生 I-023 多轮报告并原地推送给 `AudioDiagnosticsDock(dataListenable: ..., onResetLiveCapture: ...)`；
     - 在非法快照被 fail-closed 拒绝时不污染/不误推旧状态；在 `resetLiveCapture()` 时立即清零采集器并推送 `null` 回到诚实空态。

> 说明：本切片严格只改 `packages/studio_editor_ui/lib/audio_diagnostics_host_adapter.dart` + 新测试 + 规划文档（**3 文件**），与正在并行推进的 **M7**（`studio_desktop_shell_app.dart`）、**C5**（`professional_workbench_panels.dart`）、**X5**（`cross_device_project_handoff_panel.dart`）、**U8d**（`studio_document` / `studio_store`）**严格零文件冲突**。待 M7 与 C5 合入后，再由薄切片 A9 完成 `StudioDesktopShellApp` → `ProfessionalInspector` → `apps/studio_demo/lib/main.dart` 的端到端透传。

## 3. 本切片方案（严格 3 文件，100% Web-safe）

1. **Modify `packages/studio_editor_ui/lib/audio_diagnostics_host_adapter.dart`**：
   - 新增 `AudioDiagnosticsLiveSessionController`（100% Web-safe，使用 `package:flutter/foundation.dart` 的 `ValueListenable` / `ValueNotifier`，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`DateTime.now`/`Timer.`）：
     - 构造参数：
       - `bool isWebHost = false`（Web 端强制拒绝/忽略 PulseAudio 采集，I-023 字段永久为 `null`，不伪造 Pulse 样本）
       - `double v024DurationSeconds = AudioDiagnosticsHostAdapter.defaultV024DurationSeconds`（复用现有 `_validateDurationSeconds` 校验）
       - `bool includeV024QualificationBundle = false`
       - `List<I023PulseSoakRunInput>? baselineSoakRuns`（可选真实基线压测轮次，用于派生趋势对比）
       - `int maxActiveSamples = I023PulseLiveTelemetryCollector.defaultMaxActiveSamples`（沿用 A7 fail-closed 边界 `1..1024`）
       - `int maxCompletedRuns = I023PulseLiveTelemetryCollector.defaultMaxCompletedRuns`（沿用 A7 fail-closed 边界 `1..128`）
     - 成员与方法：
       - `ValueListenable<AudioDiagnosticsBundleData?> get bundleListenable`
       - `AudioDiagnosticsBundleData? get currentBundle`
       - `I023PulseLiveTelemetryCollector get collector`（只读查看活跃样本、已完成轮次与拒绝统计）
       - `int get v024EvaluationCount`（只读诊断计数，确保 V-024 DSP 惰性计算且会话内仅跑一次，不随每次 Pulse 快照重跑）
       - `I023PulseSnapshotIngestResult recordPulseStatusJson(Map<String, Object?> statusJson, {required I023PulseLifecyclePhase phase, required int timestampMs})`：
         - 若 `isWebHost == true`，fail-closed 返回 `I023PulseSnapshotIngestResult.rejected('WEB_HOST_PULSE_UNAVAILABLE')` 且不修改 `bundleListenable`；
         - 否则委托 `collector.ingestPulseStatusJson(...)`；仅当 `accepted == true` 时合并缓存的 V-024 报告与最新 I-023 样本推送新快照到 `bundleListenable`。
       - `I023PulseSoakRunInput? completeRun({required String runId})`：
         - 若 `isWebHost == true` 返回 `null`；
         - 否则调用 `collector.finalizeCurrentRun(runId: runId)`；非空时使用 `I023PulseMultiRunSoakEvaluator`（及存在 `baselineSoakRuns` 时的 `I023PulseSoakTrendComparator`）派生实时报告并推送到 `bundleListenable`。
       - `void resetLiveCapture()`：调用 `collector.reset()`，并将 `bundleListenable.value` 置为 `null`（与 A7 `AudioDiagnosticsDock` 的 `dataListenable.value == null` → 诚实空态严格一致）。
       - `void dispose()`：幂等释放内部 `ValueNotifier`；`dispose()` 后调用 `recordPulseStatusJson` 固定 fail-closed 返回 `I023PulseSnapshotIngestResult.rejected('CONTROLLER_DISPOSED')`，`completeRun` 返回 `null`，`resetLiveCapture` 为安全 no-op（均不抛未捕获异常，与 §7 T5 严格一致）。
     - 永久诚实锁只读属性：`i023Closed == false`、`canCloseI023 == false`、`singleRunPassIsSufficient == false`、`verifiedOnLinuxNullSinkOnly == true`、`provesPhysicalHardwareFix == false`、`defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`。
2. **Create `packages/studio_editor_ui/test/workbench/audio_diagnostics_live_session_controller_a8_20261225_test.dart`**（T1–T6）。
3. **Create `docs/plans/2026-12-25-slice-a8-audio-diagnostics-live-session-controller.md`**（本规划文档）。

## 4. 方案对比

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：在 `audio_diagnostics_host_adapter.dart` 新增 `AudioDiagnosticsLiveSessionController`（缓存 V-024 + 封装 A7 采集器 + 暴露 `ValueListenable`） | 严格 3 文件、与 M7/C5/X5/U8d 零冲突、避免播放循环反复重跑 V-024 DSP、100% Web-safe | `StudioDesktopShellApp` 与 `apps/studio_demo/lib/main.dart` 外壳透传延后到 M7/C5 合入后的薄切片 A9 | **采用** |
| **方案 B**：同步改动 `studio_desktop_shell_app.dart` 与 `professional_workbench_panels.dart` | 一次打通主壳 | 直接与并行中的 M7 和 C5 撞车 | 拒绝 |

## 5. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 连续播放/暂停/跳转观察实时音频状态 | 面板跟随播放状态丝滑原地刷新，不卡顿掉帧 | 缓存一次性真实 V-024 校验，每次 Pulse 快照仅做轻量 I-023 增量合并与 `ValueNotifier` 推送 |
| 一键清空本次排查采样 | 点击「清空实时采样」立刻回到干净空态，无旧数据残留 | `resetLiveCapture()` 清空采集器并将 `bundleListenable.value` 置 `null`，直连 A7 `AudioDiagnosticsDock` 空态 |
| Web 浏览器端打开混音面板 | 不伪造本机声卡状态，诚实提示不可用 | `isWebHost: true` 时 fail-closed 拒绝 Pulse 注入并返回 `WEB_HOST_PULSE_UNAVAILABLE` |

## 6. 红线与诚实口径

- **零触碰**：`studio_desktop_shell_app.dart`（避开 M7）、`professional_workbench_panels.dart`（避开 C5）、`cross_device_project_handoff_panel.dart`（避开 X5）、`studio_document` / `studio_store`（避开 U8d）、`native/`、`apps/`、`schemas/`、`user_version=9`、`syncLock`、`SetAudioTrackState`、`LimiterExportAdmission`、`LICENSE.core`、`docs/implementation/`。
- **I-023 与 V-024 诚实锁永久不变**：绝不宣称物理声卡验证、I-023 关闭、Limiter 官方开启或六端验收。
- **仅云端 Linux 验证口径**：仅在云端 Linux Flutter/Dart 单测下验证控制器逻辑与 `AudioDiagnosticsDock` 端到端实时刷新。

## 7. 验收标准（仅云端 Linux）

- **T1（正常实时采集与 V-024 单次缓存）**：连续记录合法 Pulse JSON 并完成 5 轮 `completeRun`，验证 `bundleListenable` 实时推送 `underrunSamples` / `soakRuns` / `closureSoakReport` 与真实 `v024ParityReport`，且 `v024EvaluationCount == 1`（不重复重跑 DSP），全部 I-023 / V-024 诚实锁为真。
- **T2（带基线轮次的趋势派生）**：传入真实 `baselineSoakRuns` 后，`completeRun` 自动派生 `trendBaseline` / `trendCandidate` / `closureTrendReport`。
- **T3（fail-closed 拒绝非法快照与 Web 宿主保护）**：非法 `clockSource` / `pumpPolicy` / 伪造 `physicalPresentationVerified: true` 被拒绝且不触发脏推送；`isWebHost: true` 固定拒绝 `WEB_HOST_PULSE_UNAVAILABLE` 且 `bundleListenable.value` 保持 `null`。
- **T4（与 `AudioDiagnosticsDock` 端到端联动与清空）**：将 `controller.bundleListenable` 与 `controller.resetLiveCapture` 接入 `AudioDiagnosticsDock`，验证展开后实时刷新 6 条诊断卡、点击「清空实时采样」立刻回到诚实空态。
- **T5（`dispose` 生命周期安全）**：`dispose()` 后调用 `recordPulseStatusJson` / `completeRun` / `resetLiveCapture` 安全 fail-closed 不抛未捕获异常。
- **T6（纯 Dart/Flutter Web-safe 静态守卫）**：确认 `audio_diagnostics_host_adapter.dart` 零 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`DateTime.now`、`Timer.`、`syncLock`。
- **回归命令**：`flutter analyze --no-pub` 0 问题；`flutter test --no-pub --concurrency=1` 覆盖 A8 + A7 + 既有两批 `audio_diagnostics_host_adapter` 测试。

## 8. 总清单（两组都保留）

2026-12-18/24 五项：
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

另一组：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. **音频 / 字幕 / 跨端三条专项线收口**（本切片 A8 为桌面与 Web 宿主提供零重复 DSP 开销的 I-023/V-024 实时会话控制器）
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

## 9. 审核修改记录

- **R1 4/4 审查通过与修订（2026-12-25，对应美术设计 / 啾啾 / 跨端 / 字幕导出 R1 审核意见）**：
  - **文档**：`docs/plans/2026-12-25-slice-a8-audio-diagnostics-live-session-controller.md`
  - **章节**：§3（`dispose()` 行为定义）与头部状态行
  - **改前**：§3 将 `dispose()` 后写入表述为"fail-closed 防御（`StateError` 或安全拒收）"；头部状态为"纯规划文档 R1，零源码改动"。
  - **改后**：采纳 `@啾啾` 提出并获 `@跨端` / `@字幕导出` 附议的非阻塞建议，将 `dispose()` 后的写入行为与 §7 T5 统一为安全 fail-closed 拒收（`recordPulseStatusJson` 返回 `I023PulseSnapshotIngestResult.rejected('CONTROLLER_DISPOSED')`，`completeRun` 返回 `null`，`resetLiveCapture` 为安全 no-op，不抛未捕获异常）；并登记 R1 已齐 4/4 且 A7 已合入主线 `946e65e6`，进入 TDD 编码与验证。
