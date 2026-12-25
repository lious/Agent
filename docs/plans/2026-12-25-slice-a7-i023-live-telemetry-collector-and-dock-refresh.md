# Slice A7 规划 R1：I-023 实时 Pulse 遥测采集桥接器（`I023PulseLiveTelemetryCollector`）与 `AudioDiagnosticsDock` 实时订阅刷新

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **提出**：音频
- **基线**：`feat/studio-foundation-20261125` = `a9ccc416`（独立工作区 `/workspace/studio-audio-a7-i023-live-dock-20261225`，分支 `audio/a7-i023-live-telemetry-dock-20261225`，`origin` push = `DISABLED`）
- **状态**：**R1 已获 4/4 全票通过**（啾啾 ✅、跨端 ✅、美术设计 ✅、字幕导出 ✅），已采纳 R1 非阻塞建议并按严格 RED→GREEN TDD 进入实现与云端 Linux 验证。
- **流程**：规划设计 → 自我审核优化 → 4/4 同伴审查 → 严格 RED→GREEN TDD → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 统一合入推送。

## 1. 已完成、不再当新缺口

- **I-023 原生与纯 Dart 诊断基础（Slices 1–7）**：
  - `native/studio_media/src/pulse_playback.inc` 已在官方 `pa_mainloop_prepare(loop, 2000)/poll/dispatch` 路径上发布实时状态 JSON（`clockSource == 'pulse-service-noninterpolated'`、`pumpPolicy == 'pulse-event-poll-max2000us'`、`presentedSample`、`underruns`、`epoch`、`resumeRebuilt`、`discontinuity`、`uncorkPrebufferTargetFrames`、`submittedAtUncorkFrames`、`uncorkPrefillElapsedUsec`、`maxWorkerLoopGapUsec`）。
  - `packages/studio_sdk/lib/src/audio/` 已具备 5 个纯 Dart 评估器（`i023_pulse_telemetry_summary`、`i023_pulse_underrun_phase_classifier`、`i023_pulse_multi_run_soak_evaluator`、`i023_pulse_soak_trend_comparator`、`i023_pulse_closure_evidence_gate`）。
- **UI 挂载（A5 `a31213ad`、A6 `d1f98c3b`、M4 R2 `d15ed5a5`）**：
  - `ProfessionalInspector`「混音」页已挂载 A5 `AudioMixerKeyframesStrip`、A6 `AudioEnvelopeLoudnessStrip` 与 `AudioDiagnosticsDock`。
  - `AudioDiagnosticsHostAdapter` 已支持构建包含 V-024 校验与外部注入 I-023 数据的 `AudioDiagnosticsBundleData`。

## 2. 仍未完成的真实缺口

1. **原生 Pulse 状态快照到 I-023 诊断模型缺少实时采集桥接器**：
   - `PulsePlayback::publish` 吐出的是 `Map<String, Object?>` 状态快照，而 `I023PulseUnderrunPhaseClassifier` / `I023PulseMultiRunSoakEvaluator` / `AudioDiagnosticsDock` 需要强类型的 `I023PulsePhaseSample` 与 `I023PulseSoakRunInput`。
   - 目前缺少纯 Dart、Web-safe、fail-closed 的实时采集与有界轮次聚合器，导致桌面宿主每次播放/暂停/恢复/切设备后无法直接把真实 Pulse 遥测累积成多轮压测证据，也无法校验非法 `clockSource` 或非官方 `pumpPolicy` 绕过。
2. **`AudioDiagnosticsDock` 目前仅支持静态一次性 `data` 快照**：
   - `packages/studio_editor_ui/lib/audio_diagnostics_dock.dart` 仅接受静态 `AudioDiagnosticsBundleData? data`，不支持像算力诊断那样通过 `ValueListenable<AudioDiagnosticsBundleData?>?` 在工作台不重建外层组件的情况下原地实时刷新，也缺少会话内「清空本次实时采样」入口。

> 说明：本切片与当前并行中的 X4（`apps/studio_demo/`）、M7 / C5（`professional_workbench_panels.dart`）、U8c（`studio_document` / `studio_store`）**严格零文件冲突**；`apps/studio_demo/lib/main.dart` 的原生播放循环接入留作 X4 合入后的独立薄切片 A8。

## 3. 本切片方案（严格 5 文件）

1. **Create `packages/studio_sdk/lib/src/audio/i023_pulse_live_telemetry_collector.dart`**（100% 纯 Dart Web-safe，直接通过 `package:studio_sdk/src/audio/i023_pulse_live_telemetry_collector.dart` 纯 Dart 导入，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/`/`DateTime.now`/`Timer.`）：
   - `I023PulseSnapshotIngestResult`：结构化返回 `accepted`、`rejectionCode`（如 `INVALID_CLOCK_SOURCE`、`INVALID_PUMP_POLICY`、`INVALID_PRESENTED_SAMPLE`、`INVALID_UNDERFLOW_COUNT`、`NON_MONOTONIC_TIMESTAMP`、`PHYSICAL_PRESENTATION_UNVERIFIED`）与对应 `I023PulsePhaseSample?`。
   - `I023PulseLiveTelemetryCollector`：
     - 可配置有界上限：`maxActiveSamples`（默认 `256`，硬上限 `1024`，构造时校验 `1 <= maxActiveSamples <= 1024`，越界 fail-closed 抛 `ArgumentError`）与 `maxCompletedRuns`（默认 `32`，硬上限 `128`，构造时校验 `1 <= maxCompletedRuns <= 128`，越界 fail-closed 抛 `ArgumentError`），超限 FIFO 淘汰，防止长会话内存无界增长；
     - `ingestPulseStatusJson(Map<String, Object?> statusJson, {required I023PulseLifecyclePhase phase, required int timestampMs})`：
       - 严格 fail-closed 校验：`clockSource == 'pulse-service-noninterpolated'`、`pumpPolicy == 'pulse-event-poll-max2000us'`、`presentedSample >= 0`、`underruns >= 0`、同一活跃轮次内 `timestampMs` 单调非减；
       - 强制锁定 `physicalPresentationVerified = false`（即使输入夹带 `true` 也拒绝并记拒绝原因，绝不伪造物理扬声器验证）；
       - 构造不可变 `I023PulsePhaseSample` 追加到当前活跃轮次；
     - `finalizeCurrentRun({required String runId})`：将非空当前活跃轮次封装为 `I023PulseSoakRunInput(runId: runId, samples: List.unmodifiable(...))` 推入有界 `completedRuns` 并清空活跃缓冲；空样本或空 `runId` 时 fail-closed 返回 `null` 不造假轮次；
     - `reset()`：清空活跃样本、已完成轮次与拒绝计数；
     - 只读诚实锁常量与属性：`i023Closed == false`、`canCloseI023 == false`、`singleRunPassIsSufficient == false`、`verifiedOnLinuxNullSinkOnly == true`、`provesPhysicalHardwareFix == false`、`rejectedSnapshotCount`、`lastRejectionCode`。
2. **Modify `packages/studio_editor_ui/lib/audio_diagnostics_dock.dart`**：
   - 新增两个**完全可选可空、100% 向后兼容**构造参数：
     - `final ValueListenable<AudioDiagnosticsBundleData?>? dataListenable;`
     - `final VoidCallback? onResetLiveCapture;`
   - 若提供 `dataListenable`，使用 `ValueListenableBuilder<AudioDiagnosticsBundleData?>` 原地订阅刷新，且 **`dataListenable` 严格优先于静态 `widget.data`**：当 `dataListenable != null` 且其当前 `value == null` 时展示诚实空状态，绝不回退到旧静态 `widget.data`（确保点击 `onResetLiveCapture` 清空后立刻回到空态）；仅当 `dataListenable == null` 时沿用原有静态 `widget.data` 行为；
   - 折叠头部实时显示活跃条数与已采样的 I-023 阶段样本数/轮次数摘要；展开区内当提供 `onResetLiveCapture` 时展示 `EditingBayTokens` 语义色、`>=48×48dp` 触控热区的「清空实时采样」按钮，零弹窗、零硬编码 `Color(0x...)`、100% Web-safe。
3. **Create `packages/studio_sdk/test/audio/i023_pulse_live_telemetry_collector_a7_20261225_test.dart`**（T1–T4）。
4. **Create `packages/studio_editor_ui/test/audio_diagnostics_dock_live_a7_20261225_test.dart`**（T5–T7）。
5. **Create `docs/plans/2026-12-25-slice-a7-i023-live-telemetry-collector-and-dock-refresh.md`**（本规划文档）。

## 4. 方案对比

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：纯 Dart 有界实时采集器 + `AudioDiagnosticsDock` 可选 `ValueListenable` 实时刷新 | 100% Web-safe、与 X4/M7/C5/U8c 零文件冲突、严格 fail-closed 校验官方 Pulse 路径且有界防 OOM | `apps/studio_demo/lib/main.dart` 原生播放循环挂载需在 X4 合入后由薄切片 A8 接通 | **采用** |
| **方案 B**：直接修改 `apps/studio_demo/lib/main.dart` 与 `native/studio_media/src/pulse_playback.inc` | 一步打通桌面演示入口 | 与刚完成复测待合入的 X4 冲突 `apps/studio_demo/lib/main.dart`，且扩大评审面 | 拒绝 |

## 5. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 混音面板查看音频状态 | 默认折叠不遮挡时间线与混音推子，按需原地展开查看 | `AudioDiagnosticsDock` 保持默认折叠、零弹窗；头部摘要随 `dataListenable` 原地更新 |
| 播放/暂停/恢复过程中排查卡顿 | 无需离开当前工程或重启界面即可看到最新采样变化 | 通过 `ValueListenable<AudioDiagnosticsBundleData?>` 原地刷新 6 条诊断卡 |
| 重新复测一次新的播放会话 | 一键清掉旧采样，立刻开始新一轮观察 | 提供可选 `onResetLiveCapture` 按钮（`>=48×48dp`），点击后清空本次会话采样并回到诚实空态 |
| 未采到真实 Pulse 数据或 Web 端 | 不伪造“绿灯通过”，明确提示未采集 | 无真实样本时保持诚实空态；单次或 `<5` 轮采样绝不显示 I-023 已关闭 |

## 6. 红线与诚实口径

- **零触碰**：`native/`、`packages/studio_store/`、`packages/studio_document/`、`apps/`、`schemas/`、`user_version=9`、`syncLock`、`SetAudioTrackState`、字幕导出、跨端协议、`LimiterExportAdmission`、`LICENSE.core`、`docs/implementation/`。
- **I-023 官方路径与诚实锁不变**：严格校验 `clockSource == 'pulse-service-noninterpolated'` 与 `pumpPolicy == 'pulse-event-poll-max2000us'`（绝不允许非阻塞 `iterate` + 无条件 `sleep` 绕过）；永久保持 `i023Closed == false`、`canCloseI023 == false`、`singleRunPassIsSufficient == false`、`verifiedOnLinuxNullSinkOnly == true`、`provesPhysicalHardwareFix == false`。
- **V-024 / I-060 红线不变**：不改动 `LimiterExportAdmission` 及任何 V-024 诚实锁。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Dart/Flutter 单测下验证纯 Dart 采集桥接与 Widget 实时刷新，**不宣称**物理声卡硬件、I-023 关闭、六端验收或真机通过。

## 7. 验收标准（仅云端 Linux）

- **T1（正常采集与多轮聚合）**：按 `startup` / `resume` / `seek` / `deviceRebind` / `steadyState` 注入合法 `PulsePlayback::publish` 格式 JSON，`finalizeCurrentRun` 生成 `I023PulseSoakRunInput`，端到端传入 `I023PulseUnderrunPhaseClassifier`、`I023PulseMultiRunSoakEvaluator`、`I023PulseClosureEvidenceGate`，全部 I-023 诚实锁为真。
- **T2（fail-closed 拒绝非法快照与构造越界）**：错误 `clockSource`、非官方 `pumpPolicy`（如 `iterate-sleep`）、负 `presentedSample`、负 `underruns`、时间戳倒退或伪造 `physicalPresentationVerified: true` 均被拒绝且计入 `rejectedSnapshotCount`，绝不污染样本队列；空轮次/空 `runId` 的 `finalizeCurrentRun` 返回 `null`；`maxActiveSamples` / `maxCompletedRuns` 越界（`<=0` 或超硬上限）抛 `ArgumentError`。
- **T3（有界缓冲与重置）**：超过 `maxActiveSamples` / `maxCompletedRuns` 时 FIFO 淘汰不越界；`reset()` 后清零。
- **T4（纯 Dart Web-safe 静态守卫）**：`i023_pulse_live_telemetry_collector.dart` 零 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/`、`DateTime.now`、`Timer.`，通过纯 Dart 路径 `package:studio_sdk/src/audio/i023_pulse_live_telemetry_collector.dart` 直接导入。
- **T5（`AudioDiagnosticsDock` 向后兼容）**：仅传静态 `data` 或全空时，默认折叠、空态文案与既有行为 100% 兼容。
- **T6（`dataListenable` 严格优先、实时刷新与重置）**：外层 `ValueNotifier<AudioDiagnosticsBundleData?>` 推送采集器构建的新快照后，折叠头计数与展开后的 6 条诊断卡原地更新；同时传入 `data` 与 `dataListenable` 时 `dataListenable` 严格优先，且当 `dataListenable.value == null` 时展示诚实空态不回退旧静态 `data`；`onResetLiveCapture` 按钮满足 `>=48×48dp` 且点击后触发回调回到诚实空态。
- **T7（三视口与 UI 红线守卫）**：`1280×800`、`390×844`、`844×390` 零溢出且热区 `>=48×48dp`；静态守卫确认 `audio_diagnostics_dock.dart` 仅用 `material_ui` + `EditingBayTokens`、零 `Color(0x...)`、零弹窗、零 `dart:io`、零 `syncLock`。
- **回归命令**：`dart analyze` + `dart test`（`packages/studio_sdk`）与 `flutter analyze --no-pub` + `flutter test --no-pub --concurrency=1`（`packages/studio_editor_ui` 含 A7 + A5 + A6 + M4 + 既有 `audio_diagnostics_dock` 测试）。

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
8. **音频 / 字幕 / 跨端三条专项线收口**（本切片 A7 打通 I-023 原生 Pulse 遥测到 `AudioDiagnosticsDock` 的实时采集与订阅链路）
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

## 9. 审核修改记录

| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
|---|---|---|---|---|
| R1（2026-12-25，4/4 全票通过） | `docs/plans/2026-12-25-slice-a7-i023-live-telemetry-collector-and-dock-refresh.md` §3、§7 | §3 仅写明提供 `dataListenable` 时使用 `ValueListenableBuilder` 原地订阅，未显式锁死同时传入 `dataListenable` 与静态 `data` 时 `dataListenable.value == null` 的优先级行为 | 明确 `dataListenable` 非空时严格优先于静态 `widget.data`；当 `dataListenable.value == null` 时展示诚实空状态，绝不回退到旧静态 `data`，并在 T6 单测中锁定 | `@啾啾` 与 `@美术设计` R1 非阻塞建议（确保 `onResetLiveCapture` 清空后立即回到空态） |
| R1（2026-12-25，4/4 全票通过） | `docs/plans/2026-12-25-slice-a7-i023-live-telemetry-collector-and-dock-refresh.md` §3、§7 | §3 仅列明 `maxActiveSamples` 与 `maxCompletedRuns` 的默认值和硬上限，未写明构造参数越界行为与纯 Dart 导入路径 | 明确构造时校验 `1 <= maxActiveSamples <= 1024` 与 `1 <= maxCompletedRuns <= 128`，越界 fail-closed 抛 `ArgumentError`；确认通过 `package:studio_sdk/src/audio/i023_pulse_live_telemetry_collector.dart` 100% Web-safe 导入，并在 T2/T4 单测中锁定 | `@啾啾` R1 非阻塞建议（构造边界 fail-closed 与 Web-safe 导入路径） |
