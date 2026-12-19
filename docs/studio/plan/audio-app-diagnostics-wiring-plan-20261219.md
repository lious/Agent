# 音频诊断真实 App 接线纯文档规划 R1：`AudioDiagnosticsHostAdapter` 与 `studio_demo` / `studio_web` 注入（2026-12-19 Asia/Shanghai）

> **状态**：R1 纯文档规划（零代码改动），基于主线 `bae526a9`（`feat/studio-foundation-20261125`），提请 Studio开发 四方（啾啾 / 字幕导出 / 跨端 / 美术设计）4/4 审阅。
> **口径与诚实锁**：本切片仅做真实宿主音频诊断数据接线，**绝不伪造任何通过样本**。
> - **I-023 诚实锁永久不变**：`clockSource == "pulse-service-noninterpolated"`、`physicalPresentationVerified == false`、`i023Closed == false`、`canCloseI023 == false`、`verifiedOnLinuxNullSinkOnly == true`、`singleRunPassIsSufficient == false`、`provesPhysicalHardwareFix == false`；官方 Pulse 路径仍为 `pa_mainloop_prepare(loop, 2000)/poll/dispatch`，绝不绕过。
> - **V-024 / I-060 诚实锁永久不变**：`defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`、`verifiedOnLinuxCpuOnly == true`、`platformReviewAccepted == false`；绝不触碰正式 `LimiterExportAdmission`。
> - 仅限云端 Linux 本机纯 Dart / Flutter 组件单测口径，不宣称物理硬件验收或六端真机验收。

---

## 1. 背景与现状核验（基于 `bae526a9` 实码）

1. **已挂载但未灌数**：
   - `packages/studio_editor_ui/lib/audio_diagnostics_dock.dart`（`AudioDiagnosticsDock` + `AudioDiagnosticsBundleData`）已通过 `StudioDesktopShellApp`（`studio_desktop_shell_app.dart:126`）→ `DesktopWorkbenchShell`（`desktop_workbench_shell.dart:1143`）→ `ShellPanelHost`（`shell_panel_host.dart:55`）→ `ProfessionalWorkbenchPanels`（`professional_workbench_panels.dart:269`）挂载到检查器「混音」页；
   - `apps/studio_demo/lib/main.dart:218` 与 `apps/studio_web/lib/main.dart:120` 均实例化 `StudioDesktopShellApp`，但均未传入 `audioDiagnostics`，导致真实 App 启动后 `AudioDiagnosticsDock` 始终落回空态。
2. **可用真实纯 Dart 音频评估器（已合入 `bae526a9`）**：
   - `packages/studio_audio_dsp/lib/src/limiter/v024_automation_manual_gain_parity.dart:129`：`V024AutomationManualGainParityHarness.run({int sampleRate = 48000, double durationSeconds = 1.5, ...})` → 真实同步纯 Dart Web 安全 DSP 运算，返回 `V024AutomationManualGainParityReport`（含 `i009ManualGainPreserved`、`allPassed`、`scenarios` 及四项 V-024 诚实锁）；
   - `packages/studio_sdk/lib/src/audio/`：5 份 I-023 分类/多轮 soak/趋势/关闭门禁评估器，需消费真实 Pulse 采样数据（`I023PulsePhaseSample` / `I023PulseSoakRunInput`）。

---

## 2. 方案对比与选型

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| :--- | :--- | :--- | :--- | :--- |
| **方案 A（选用）** | 在 `packages/studio_editor_ui/lib/audio_diagnostics_host_adapter.dart` 新增纯 Dart Web 安全只读适配器 `AudioDiagnosticsHostAdapter`，提供真实 V-024 DSP 实测构建 + 可选真实 I-023 宿主采样透传（Web 强制 I-023 为 `null`），并在 `apps/studio_demo/lib/main.dart` 与 `apps/studio_web/lib/main.dart` 传入 `StudioDesktopShellApp(audioDiagnostics: ...)` | 零改动 `studio_editor_ui.dart` barrel 与 `apps/studio_demo/pubspec.yaml`；Web 与 Linux 桌面复用同一适配契约；V-024 跑真实 DSP 数学而非假数据，I-023 无真实 Pulse 采样时诚实保持 `null` | `studio_demo` / `studio_web` 仅改动各自 `main.dart` 传参 1 处 | **选用**：最小改动、严格诚实、零耦合 |
| 方案 B | 在 `apps/studio_demo` 与 `apps/studio_web` 各自内联写死一份 `AudioDiagnosticsBundleData` 常量 | 少一个文件 | 易演变为伪造假通过样本，且两处重复维护、难以单测 | 否决 |
| 方案 C | 在 App 启动时自动拉起长时间 PulseAudio soak 采集 | 启动即有 I-023 样本 | 阻塞主线程/启动时长不可控，且 Web 无 PulseAudio；违反单次运行不等于已修复的口径 | 否决 |

---

## 3. 详细设计与边界

### 3.1 涉及文件清单（编码阶段）
1. **新增源码**：`packages/studio_editor_ui/lib/audio_diagnostics_host_adapter.dart`（纯 Dart Web 安全，仅依赖 `package:studio_audio_dsp/studio_audio_dsp.dart`、`package:studio_editor_ui/audio_diagnostics_dock.dart` 与 `package:studio_sdk/src/audio/` 数据模型）
2. **新增单测**：`packages/studio_editor_ui/test/audio_diagnostics_host_adapter_20261219_test.dart`（T1–T4）
3. **App 接线（最小传参）**：
   - `apps/studio_demo/lib/main.dart`：向 `StudioDesktopShellApp` 传入 `audioDiagnostics: AudioDiagnosticsHostAdapter.buildLinuxDesktopHostBundle()`
   - `apps/studio_web/lib/main.dart`：向 `StudioDesktopShellApp` 传入 `audioDiagnostics: AudioDiagnosticsHostAdapter.buildWebHostBundle()`
4. **计划文档**：`docs/studio/plan/audio-app-diagnostics-wiring-plan-20261219.md`（编码完成后追加 R2 TDD 实证）

### 3.2 `AudioDiagnosticsHostAdapter` 公开契约
- `static AudioDiagnosticsBundleData buildWebHostBundle({double v024DurationSeconds = 0.25})`：
  - 执行真实 `V024AutomationManualGainParityHarness.run(sampleRate: 48000, durationSeconds: v024DurationSeconds)` 产出 `v024ParityReport`；
  - 严格锁定所有 I-023 字段为 `null`（Web 无 PulseAudio 服务，绝不伪造 Pulse 采样），`v024QualificationRecords` 保持 `null`（未运行完整 5 切片外部资格包时不伪造）。
- `static AudioDiagnosticsBundleData buildLinuxDesktopHostBundle({double v024DurationSeconds = 0.25, List<I023PulsePhaseSample>? pulseUnderrunSamples, List<I023PulseSoakRunInput>? pulseSoakRuns, I023PulseMultiRunSoakReport? trendBaseline, I023PulseMultiRunSoakReport? trendCandidate, I023PulseMultiRunSoakReport? closureSoakReport, I023PulseSoakTrendComparisonReport? closureTrendReport, List<dsp.V024SliceEvidenceRecord>? v024QualificationRecords})`：
  - 执行真实 `V024AutomationManualGainParityHarness.run(sampleRate: 48000, durationSeconds: v024DurationSeconds)` 产出 `v024ParityReport`；
  - I-023 字段仅原样透传宿主真实采集结果（未传入时保持 `null`，绝不合成假 soak/underrun 样本）；对非法参数（如 `v024DurationSeconds <= 0` 或非有限数）fail-closed 抛 `ArgumentError`。

### 3.3 严格不触碰边界
- 零触碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`audio_diagnostics_dock.dart` 既有 6 条子条实现、`LimiterExportAdmission`、`SetAudioTrackState`、`syncLock`、字幕域、跨端/RTC、编辑器逆操作矩阵、`native/`、schema v9、`LICENSE.core`、`docs/implementation/`（`DOCS_IMPL_0_HITS`）与任何冻结测试；
- 静态门禁：新增 `audio_diagnostics_host_adapter.dart` 零 `dart:io` / `dart:ffi` / `dart:html` / `package:flutter/` / `DateTime.now` / `Timer.`。

---

## 4. 严格先红后绿 TDD 矩阵（云端 Linux 本机口径）

- **T1（Web 宿主适配器真实 V-024 实测与 I-023 诚实空态）**：调用 `buildWebHostBundle()`，校验 `hasAnyCapture == true`、`v024ParityReport != null` 且 `i009ManualGainPreserved == true`、`defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`、`verifiedOnLinuxCpuOnly == true`、`platformReviewAccepted == false`，且全部 I-023 字段严格为 `null`。
- **T2（Linux 桌面适配器透传真实 I-023 采样 & 未采集时不伪造）**：无参调用时仅带真实 `v024ParityReport`、I-023 保持 `null`；传入真实 `I023PulsePhaseSample` 列表时原样透传并可被 `AudioDiagnosticsDock` 渲染，且常驻 I-023 诚实锁。
- **T3（fail-closed 参数校验与 `AudioDiagnosticsDock` 组件集成）**：对 `v024DurationSeconds <= 0` / `NaN` 抛 `ArgumentError`；将 `buildWebHostBundle()` / `buildLinuxDesktopHostBundle()` 注入 `AudioDiagnosticsDock` 组件测试，校验展开后可见 V-024 真实场景结果与诚实锁文案，且在 `390×844` 窄屏零溢出。
- **T4（静态门禁、`dart analyze` 与回归）**：静态门禁 `0 hits`；`dart analyze` 覆盖新增 2 份 `.dart` 与 `apps/studio_demo/lib/main.dart` / `apps/studio_web/lib/main.dart` 全部 `No issues found!`；`packages/studio_editor_ui/test/audio_diagnostics*` 全量回归全绿。

---

## 5. R1 自审修改记录与诚实边界声明

- **R1 自审记录（2026-12-19）**：
  1. 对照 `bae526a9` 实码核实 `StudioDesktopShellApp.audioDiagnostics`（`studio_desktop_shell_app.dart:126`）、`AudioDiagnosticsBundleData`（`audio_diagnostics_dock.dart:24`）、`V024AutomationManualGainParityHarness.run`（`v024_automation_manual_gain_parity.dart:135`）以及 `apps/studio_demo/lib/main.dart:218`、`apps/studio_web/lib/main.dart:120` 均真实存在。
  2. 确认适配器放在 `packages/studio_editor_ui/lib/audio_diagnostics_host_adapter.dart` 可直接被两个 App 引用，无需修改 `apps/studio_demo/pubspec.yaml` 或 `studio_editor_ui.dart` barrel。
  3. 确认本提交为纯文档 1 文件、零代码改动、`DOCS_IMPL_0_HITS`，待四方 4/4 审阅通过后再切独立编码工作区按严格先红后绿 TDD 实施。

## 6. R2 TDD 编码实证与修改记录（2026-12-19 Asia/Shanghai）

### 6.1 修改记录（对应 R1 4/4 通过后进入 TDD 编码）
- **文档与节**：`docs/studio/plan/audio-app-diagnostics-wiring-plan-20261219.md` 第 6 节（新增）。
- **改前**：仅含 R1 纯文档规划（提交 `5791bb67`，基线 `bae526a9`）。
- **改后**：基于最新主线 `86cdf9ae` 在独立工作区 `/workspace/studio-audio-app-diagnostics-wiring-code-20261219`（分支 `audio/app-diagnostics-wiring-code-20261219`，`push=DISABLED`）完成严格先红后绿 TDD 编码并追加 R2 实证：
  1. 新增纯 Dart Web 安全适配器 `packages/studio_editor_ui/lib/audio_diagnostics_host_adapter.dart`（`AudioDiagnosticsHostAdapter.buildWebHostBundle` / `buildLinuxDesktopHostBundle`）；
  2. 新增测试 `packages/studio_editor_ui/test/workbench/audio_diagnostics_host_adapter_20261219_test.dart`（T1–T4）；
  3. 接线 `apps/studio_demo/lib/main.dart`（`buildLinuxDesktopHostBundle()`）与 `apps/studio_web/lib/main.dart`（`buildWebHostBundle()`）。

### 6.2 先红后绿实证（仅限云端 Linux CPU 本机口径）
- **RED**：新增 `audio_diagnostics_host_adapter_20261219_test.dart` 后（实现文件尚未创建）执行 `flutter test --no-pub test/workbench/audio_diagnostics_host_adapter_20261219_test.dart` → `RED_EXIT=1`（仅报 `lib/audio_diagnostics_host_adapter.dart` 与 `AudioDiagnosticsHostAdapter` 缺失）。
- **GREEN & 静态门禁**：
  - 静态门禁（`dart:io`/`dart:ffi`/`dart:html`/`package:flutter/`/`DateTime.now`/`Timer.`/`Color(0x`）→ `STATIC_GATE_0_HITS`；
  - `dart analyze`：`audio_diagnostics_host_adapter.dart`、`audio_diagnostics_host_adapter_20261219_test.dart`、`apps/studio_web/lib/main.dart` 均 **0 问题**（`apps/studio_demo/lib/main.dart` 0 新增问题，仅既有 3 条 `info`）；
  - `flutter test --no-pub` 8 份音频诊断套件（新增 T1–T4 + 6 份 I-023/V-024 子条 + `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`）→ **`26/26 All tests passed!`**；
  - 边界核验：`DOCS_IMPL_0_HITS`，零触碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`audio_diagnostics_dock.dart`、`LimiterExportAdmission`、`SetAudioTrackState`、`syncLock`、字幕/跨端/RTC/编辑器逆操作矩阵、`native/`、schema v9、`LICENSE.core` 与冻结测试。
- **诚实口径不变**：I-023 仍未关闭（Web 端强制全 `null`，Linux 端未采集保持 `null`），V-024 仍未开启默认导出 limiter（`defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`、`verifiedOnLinuxCpuOnly == true`）；结论仅限云端 Linux 本机单测与组件测试口径。
