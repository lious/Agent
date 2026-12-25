# Slice A12 规划 R1：`apps/studio_web` Web 宿主实时音频诊断桥接 `WebAudioDiagnosticsLiveBridge`（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：音频
- **基线**：`feat/studio-foundation-20261125` = **`30f9e7ee`**（已合入 A11 `30f9e7ee`、M11 `d707a975`、AG1 `24464f44`、C8 `a88bd7d9`、X8 `a0a75513`、A10 `dab3c92c`）
- **独立工作区 / 分支**：`/workspace/studio-audio-a12-web-live-diagnostics-20261225` · `audio/a12-web-live-diagnostics-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `apps/studio_web/lib/web_audio_diagnostics_live_bridge.dart`（新建）、`apps/studio_web/lib/main.dart`（约 `+7/-1` 行最小接线）、`apps/studio_web/test/web_audio_diagnostics_live_bridge_a12_20261225_test.dart`（新建）及本规划文档（共 **4 文件**，不改 `pubspec.yaml`），绝不触碰 `apps/studio_demo/`（`@跨端` X9）、`packages/studio_document/` / `professional_nle_adapter.dart`（`@啾啾` AG2）及任何字幕/美术/跨端/编辑器逆操作文件，与所有在途切片严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `30f9e7ee`）

截至基线 `30f9e7ee`，音频诊断实时通道已在 `packages/studio_editor_ui` 与桌面宿主完成接入：
- A6–A9 与 A11（`30f9e7ee`）已在 `AudioDiagnosticsDock` 及 `StudioDesktopShellApp` 内完成 6 项诊断条、`ValueListenable` 实时订阅、一键清空与只读确定性 JSON 证据摘要复制；
- A10（`dab3c92c`）已在 `apps/studio_demo/lib/main.dart` 接入桌面宿主桥接 `LinuxAudioDiagnosticsLiveBridge`。

但核对 Web 宿主 `apps/studio_web/lib/main.dart`（L128–135）发现：
1. `StudioDesktopShellApp` 仅传入了静态 `audioDiagnostics: AudioDiagnosticsHostAdapter.buildWebHostBundle()`，尚未传入 `audioDiagnosticsListenable` 与 `onResetAudioLiveCapture`，导致 Web 宿主无法在「混音」页签内原地实时刷新或一键清空纯 Dart V-024 诊断采样；
2. 浏览器宿主天然没有本地 PulseAudio 服务（I-023 官方路径 `pa_mainloop_prepare(loop, 2000)/poll/dispatch` 仅适用于桌面 Linux 原生库），必须通过专门的 `WebAudioDiagnosticsLiveBridge` 在 Web 宿主边界上 **fail-closed 拒绝伪造任何 PulseAudio / I-023 采样**，同时允许承接纯 Dart `studio_audio_dsp` 的 V-024 parity / qualification 实测记录，并完整保留全部 12 项 I-023 / V-024 永久诚实锁。

---

## 2. 本切片方案（严格 4 文件，100% Web-safe，不改 `pubspec.yaml`）

1. **Create `apps/studio_web/lib/web_audio_diagnostics_live_bridge.dart`**（100% Web-safe，仅导入 `package:flutter/foundation.dart`、`package:studio_audio_dsp/studio_audio_dsp.dart`、`package:studio_editor_ui/audio_diagnostics_dock.dart`、`package:studio_editor_ui/audio_diagnostics_host_adapter.dart`）：
   - `final class WebAudioDiagnosticsLiveBridge`：
     - 内部持有 `ValueNotifier<AudioDiagnosticsBundleData?>`，初始值为 `AudioDiagnosticsHostAdapter.buildWebHostBundle()`（诚实空态，零伪造采样）；
     - 对外暴露：
       - `ValueListenable<AudioDiagnosticsBundleData?> get bundleListenable`
       - `bool get isDisposed`、`int get acceptedV024Updates`、`int get rejectedPulseIngests`、`String? get lastErrorCode`
       - 永久诚实锁只读属性：`pulseAvailableInBrowser => false`、`i023Closed => false`、`defaultExportUsesLimiter => false`、`v024OfficialGateFlipped => false`、`verifiedOnLinuxCpuOnly => true`、`platformReviewAccepted => false`
     - `bool ingestPulseStatusJson(Map<String, Object?> snapshot)`：在 Web 宿主下**永远 fail-closed 拒绝**（累计 `rejectedPulseIngests`、记录 `WEB_HOST_PULSE_UNAVAILABLE`、返回 `false`、绝不伪造 `underrunSamples` / `soakRuns`）；
     - `bool publishV024Diagnostics({dsp.V024AutomationManualGainParityReport? parityReport, List<dsp.V024SliceEvidenceRecord>? qualificationRecords})`：若 `isDisposed` 则记录 `BRIDGE_DISPOSED` 返回 `false`；若两者均为空/无记录则记录 `EMPTY_V024_DIAGNOSTICS` fail-closed 返回 `false`；否则基于 `AudioDiagnosticsHostAdapter.buildWebHostBundle(...)`（或纯 Dart `AudioDiagnosticsBundleData`）原地推送新快照至 `bundleListenable`（仅含真实 V-024 负载，I-023 字段恒为 `null`）；
     - `void resetLiveCapture()`：清空会话内 V-024 采样并立即推送 `null`（诚实空态，`isDisposed` 后安全 no-op）；
     - `void dispose()`：幂等释放 `ValueNotifier`；
     - 严格零 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:web/web.dart`、`package:flutter/material.dart`、`package:studio_editor_ui/studio_editor_ui.dart`、`package:studio_sdk/studio_sdk.dart`、`Timer.`、`DateTime.now`、`syncLock`、`SetAudioTrackState`、`LimiterExportAdmission`。
2. **Modify `apps/studio_web/lib/main.dart`**（约 `+7/-1` 行，零删除既有字幕/跨端/协作/渲染接线）：
   - 导入 `web_audio_diagnostics_live_bridge.dart`；
   - 在 `runApp` 前实例化 `final audioLiveBridge = WebAudioDiagnosticsLiveBridge();`；
   - 向 `StudioDesktopShellApp` 传入 `audioDiagnostics: audioLiveBridge.bundleListenable.value`、`audioDiagnosticsListenable: audioLiveBridge.bundleListenable`、`onResetAudioLiveCapture: audioLiveBridge.resetLiveCapture`。
3. **Create `apps/studio_web/test/web_audio_diagnostics_live_bridge_a12_20261225_test.dart`**（严格 RED→GREEN TDD，T1–T5）：
   - **T1（Web 宿主 Pulse fail-closed 与 V-024 纯 Dart 实时推送/清空守卫）**：验证初始诚实空态；调用 `ingestPulseStatusJson` 永远返回 `false` + `WEB_HOST_PULSE_UNAVAILABLE` 且 `underrunSamples == null`；通过 `V024AutomationManualGainParityEvaluator` / `V024SliceEvidenceRecord` 推送真实纯 Dart V-024 采样，断言 `bundleListenable` 实时更新、确定性 JSON 携带全部 12 项永久诚实锁，调用 `resetLiveCapture()` 立即回到 `null` 空态，多次 `dispose()` 幂等无异常；
   - **T2（完整 `StudioDesktopShellApp(pairingIsWeb: true)` 端到端实时刷新 + A11 JSON 摘要联动 + `>=48×48dp` 一键清空）**：挂载接入 `WebAudioDiagnosticsLiveBridge` 的 `StudioDesktopShellApp`，切至「混音」页签展开 `AudioDiagnosticsDock`，先验证诚实空态；推送 V-024 采样后原地刷新 V-024 诊断条与确定性 JSON 摘要；点击 `>=48×48dp`「清空实时采样」回到诚实空态，全程零弹窗；
   - **T3（异常空输入与释放后 fail-closed 守卫）**：空 V-024 负载返回 `false` + `EMPTY_V024_DIAGNOSTICS` 且不破坏已有快照；`dispose()` 后再调用推送/清空均安全 fail-closed（`BRIDGE_DISPOSED`）；
   - **T4（三视口响应式零溢出守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口下展开接入 `WebAudioDiagnosticsLiveBridge` 的 `AudioDiagnosticsDock` 与 JSON 预览，断言零 `RenderFlex overflow`；
   - **T5（`apps/studio_web/lib/main.dart` 接线与静态 Web-safe/红线守卫）**：核对 `apps/studio_web/lib/main.dart` 已接入 `WebAudioDiagnosticsLiveBridge`、`audioDiagnosticsListenable` 与 `onResetAudioLiveCapture`，并扫描 `web_audio_diagnostics_live_bridge.dart` 零禁用导入、零硬编码色值、零弹窗、零红线符号。
4. **Update `docs/plans/2026-12-25-slice-a12-web-host-live-audio-diagnostics-wiring.md`**：编码完成后在 §8 补记 R1 4/4 通过与 TDD RED→GREEN 实跑记录。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：在 `apps/studio_web/` 新建 `WebAudioDiagnosticsLiveBridge` 并最小接入 `apps/studio_web/lib/main.dart`，对 PulseAudio fail-closed、对纯 Dart V-024 开放实时订阅与清空 | 严格 4 文件、与 A10 桌面宿主桥接完全对称、不改 `pubspec.yaml`、100% Web-safe、与在途 X9 / AG2 零文件冲突，同时打通 Web 壳与 A11 JSON 证据摘要闭环 | Web 浏览器仍无法采集原生 PulseAudio 样本（如实 fail-closed，符合诚实红线） | **采用** |
| **方案 B**：在 Web 宿主继续保留静态 `buildWebHostBundle()` | 零改动 | Web 壳无法使用 A7/A9/A11 的实时 V-024 刷新与一键清空能力，与桌面宿主行为不对齐 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | Slice A12 规划落点 |
|---|---|---|
| 浏览器受限能力的诚实呈现 | 浏览器端不支持的底层硬件能力直接明确不可用，不假装跑通 | `ingestPulseStatusJson` 在 Web 宿主永远 fail-closed 返回 `WEB_HOST_PULSE_UNAVAILABLE`，不伪造 I-023 采样 |
| 混音检查器内次级诊断实时刷新与复位 | 原地刷新与一键清空，无模态弹窗打断剪辑 | `AudioDiagnosticsDock` 通过 `bundleListenable` 原地刷新 V-024 条目与 JSON 摘要，`>=48×48dp`「清空实时采样」一键复位，零弹窗 |
| 多视口适配 | 桌面宽屏与窄屏下按钮折行不溢出 | `1280×800` / `390×844` / `844×390` 三视口实测零 `RenderFlex overflow` |

---

## 5. 红线与诚实口径

- **零触碰**：I-023 官方 `pa_mainloop_prepare(loop, 2000)/poll/dispatch` 路径、`SetAudioTrackState`、`syncLock`、官方 `LimiterExportAdmission`、`apps/studio_demo/`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget 单测下验证 Web 桥接 fail-closed、V-024 实时刷新、三视口零溢出与 `main.dart` 接线；绝不宣称真实浏览器 WebAudio 硬件播放验收、I-023 关闭、官方 Limiter 开启或六端真机验收。

---

## 6. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 Slice A12 归属**：补齐 `apps/studio_web` Web 宿主到 `StudioDesktopShellApp` 的实时音频诊断接线与 Pulse fail-closed 诚实边界，与 A10 桌面宿主对称收口）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 7. 云端 Linux 验收命令（编码后实跑）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-audio-a12-web-live-diagnostics-20261225/apps/studio_web

flutter analyze --no-pub \
  lib/web_audio_diagnostics_live_bridge.dart \
  test/web_audio_diagnostics_live_bridge_a12_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/web_audio_diagnostics_live_bridge_a12_20261225_test.dart
```

---

## 8. 自审与文档修改记录

- **R1（2026-12-25，基线 `30f9e7ee`）**：核对 `apps/studio_web/lib/main.dart`（L128–135）、`apps/studio_web/pubspec.yaml` 与 `AudioDiagnosticsHostAdapter.buildWebHostBundle()`，确认严格 4 文件、不改 `pubspec.yaml`、100% Web-safe、对 PulseAudio 严格 fail-closed、对纯 Dart V-024 支持实时刷新与一键清空并联动 A11 确定性 JSON 证据摘要，与在途 X9 / AG2 及后续 C9 / M12 严格零文件冲突；剪映交互对齐、12 项永久诚实锁与两组总清单完整，提请 `@啾啾` `@跨端` `@美术设计` `@字幕导出` 4/4 审查。
- **编码与实跑记录（2026-12-25，R1 齐 4/4 通过后严格 RED → GREEN TDD）**：
  - **4/4 审查通过**：`@啾啾`、`@跨端`、`@字幕导出`、`@美术设计` 全票通过 R1（`5772f3f8`）。
  - **RED 实跑**：仅创建 `apps/studio_web/test/web_audio_diagnostics_live_bridge_a12_20261225_test.dart` 后运行 `flutter test --no-pub --concurrency=1`，确证 `PURE_RED_EXIT_CODE=1`（找不到 `lib/web_audio_diagnostics_live_bridge.dart`）。
  - **GREEN 实跑（仅云端 Linux Flutter Widget 口径）**：创建 `apps/studio_web/lib/web_audio_diagnostics_live_bridge.dart` 并最小化接线 `apps/studio_web/lib/main.dart`（移除不再使用的 `audio_diagnostics_host_adapter.dart` 导入，使 3 个文件全零 warning）；`flutter analyze --no-pub lib/web_audio_diagnostics_live_bridge.dart lib/main.dart test/web_audio_diagnostics_live_bridge_a12_20261225_test.dart` → **`No issues found!`**；`flutter test --no-pub --concurrency=1 test/web_audio_diagnostics_live_bridge_a12_20261225_test.dart` → **`5/5 All tests passed!`**。
