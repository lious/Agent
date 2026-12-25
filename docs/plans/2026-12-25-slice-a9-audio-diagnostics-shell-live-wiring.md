# Slice A9 规划 R2：`StudioDesktopShellApp` → `ShellPanelControllers` → `DesktopWorkbenchShell` → `ProfessionalInspector` → `AudioDiagnosticsDock` 实时订阅与清空透传

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **提出**：音频
- **基线**：`feat/studio-foundation-20261125` = `738e6ad6`（已合入 A7 `946e65e6`、A8 `989b866c`、M7 `a493819e`、M8 `738e6ad6`、C5 `c413067d`、X5 `95ddc35a`、U8d `6e8a5449`）；独立工作区 `/workspace/studio-audio-a9-shell-live-wiring-20261225`，分支 `audio/a9-shell-live-wiring-20261225`（`origin` push = `DISABLED`）
- **状态**：**纯规划文档 R2，零源码改动**。齐 4/4 确认 R2 前不编码。
- **流程**：规划设计 → 自我审核优化 → 4/4 同伴审查 → 严格 RED→GREEN TDD → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 统一合入推送。

## 1. 已完成、不再当新缺口

- **Slice A7（`946e65e6`）**：已实现纯 Dart Web-safe `I023PulseLiveTelemetryCollector` 及支持 `dataListenable`（严格覆盖静态 `data`，含 `null` → 诚实空态）与 `onResetLiveCapture` 的 `AudioDiagnosticsDock`。
- **Slice A8（`989b866c`）**：已实现 100% Web-safe 的 `AudioDiagnosticsLiveSessionController`（惰性单次缓存真实 V-024 DSP 校验、增量派生 I-023 多轮 soak/trend、`isWebHost` fail-closed、`dispose()` 幂等与释放后安全拒收）。

## 2. 仍未完成的真实缺口

1. **主壳四跳链路尚未透传 A7/A8 的实时订阅与清空回调**：
   - 经开工前实核源码，静态 `audioDiagnostics` 在 `studio_editor_ui` 内的真实传递链路为四跳：
     `StudioDesktopShellApp`（`studio_desktop_shell_app.dart:147/253/483`） → `ShellPanelControllers`（`shell_panel_host.dart:64/369`） → `DesktopWorkbenchShell`（`desktop_workbench_shell.dart:1256`） → `ProfessionalInspector`（`professional_workbench_panels.dart:116/129/316`） → `AudioDiagnosticsDock`；
   - 目前这四跳均仅传递静态 `AudioDiagnosticsBundleData? audioDiagnostics`，外层宿主尚无法把 `AudioDiagnosticsLiveSessionController.bundleListenable` 与 `resetLiveCapture` 直接透传进主工作台「混音」页签内的 `AudioDiagnosticsDock`。

> 自审说明（为何本切片暂不改 `apps/studio_demo/lib/main.dart`）：`AudioDiagnosticsDock` 中 `dataListenable` 会严格覆盖静态 `data`（含 `null` → 诚实空态）。在桌面宿主把真实 `PulsePlayback::publish` 回调接进 `AudioDiagnosticsLiveSessionController` 之前，若在 `apps/studio_demo/lib/main.dart` 直接传入初始值为 `null` 的 `bundleListenable`，反而会遮蔽 `apps/studio_demo` 现有的真实 V-024 静态诊断展示。因此本切片严格聚焦 `studio_editor_ui` 主壳四跳向后兼容透传（**纯 `studio_editor_ui` 6 文件，100% Web-safe**），后续再由专门的桌面宿主接线切片把真实 PulseAudio 采样事件喂给控制器。

## 3. 本切片方案（严格 6 文件，100% Web-safe）

1. **Modify `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`**：
   - 向后兼容新增 2 个可选构造参数：`ValueListenable<AudioDiagnosticsBundleData?>? audioDiagnosticsListenable` 与 `VoidCallback? onResetAudioLiveCapture`，在构建 `ShellPanelControllers`（L483 附近）时原样透传；不传时行为与既有静态 `audioDiagnostics` 100% 一致。
2. **Modify `packages/studio_editor_ui/lib/shell_panel_host.dart`**：
   - `ShellPanelControllers` 向后兼容新增 2 个可选构造参数与只读字段：`audioDiagnosticsListenable` 与 `onResetAudioLiveCapture`（L64 / L369 附近）。
3. **Modify `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`**（仅 L1256 附近新增 2 行透传）：
   - 在构造 `ProfessionalInspector` 处新增透传：
     - `audioDiagnosticsListenable: controllers.audioDiagnosticsListenable,`
     - `onResetAudioLiveCapture: controllers.onResetAudioLiveCapture,`
   - **并行协作说明**：仅改 L1256 处 2 行，与 `@美术设计` Slice M9（修改 L953–1058 `_Preview` 与传输条）相距约 200 行，严格零行冲突、零布局改动。
4. **Modify `packages/studio_editor_ui/lib/professional_workbench_panels.dart`**：
   - `ProfessionalInspector` 向后兼容新增 2 个可选构造参数 `audioDiagnosticsListenable` 与 `onResetAudioLiveCapture`，并在 L316 传给 `AudioDiagnosticsDock(data: audioDiagnostics, dataListenable: audioDiagnosticsListenable, onResetLiveCapture: onResetAudioLiveCapture)`。
5. **Create `packages/studio_editor_ui/test/workbench/audio_diagnostics_shell_live_wiring_a9_20261225_test.dart`**（T1–T5）。
6. **Create `docs/plans/2026-12-25-slice-a9-audio-diagnostics-shell-live-wiring.md`**（本规划文档）。

## 4. 方案对比

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：沿真实四跳链路（`StudioDesktopShellApp` → `ShellPanelControllers` → `DesktopWorkbenchShell:1256` → `ProfessionalInspector`）向后兼容透传 `audioDiagnosticsListenable` 与 `onResetAudioLiveCapture` 至 `AudioDiagnosticsDock` | 严格 6 文件、100% Web-safe、完整打通主壳端到端实时链路、零破坏既有静态展示、与 C6 / X6 / U8e 零文件冲突且与 M9 零行冲突 | `desktop_workbench_shell.dart` 需加 2 行透传（距 M9 约 200 行） | **采用** |
| **方案 B**：仅改 `StudioDesktopShellApp` 与 `ProfessionalInspector`（R1 原案） | 仅 4 文件 | 缺少 `ShellPanelControllers` 与 `DesktopWorkbenchShell:1256` 两跳，外层传入 `StudioDesktopShellApp` 的参数无法真正抵达 `ProfessionalInspector` | 拒绝（R2 已修正） |

## 5. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 在主工作台切换到「混音」检查器观察实时音频状态 | 诊断停靠坞默认折叠不遮挡调音滑块，展开后随播放采样原地平滑刷新、无弹窗打断 | `StudioDesktopShellApp` 四跳透传 `audioDiagnosticsListenable` 到「混音」页默认折叠的 `AudioDiagnosticsDock`，零弹窗 |
| 一键清空本次实时音频排查采样 | 在面板内直接点「清空实时采样」立刻退回干净空态 | 透传 `onResetAudioLiveCapture`，按钮保持 `>=48×48dp` 与 `EditingBayTokens` 语义色 |
| 窄屏竖屏 / 超矮横屏 / 桌面三视口切换混音检视器 | 三视口均无溢出且按钮好点 | 验证 `1280×800`、`390×844`、`844×390` 三视口零 `RenderFlex overflow` |

## 6. 红线与诚实口径

- **零触碰**：`caption_qa_autofix_panel.dart`（避开 C6）、`cross_device_dispatch_diagnostics_dock.dart`（避开 X6）、`studio_document` / `studio_store`（避开 U8e）、`desktop_workbench_shell.dart` 的 `_Preview`/传输条 L953–1058（避开 M9）、`audio_diagnostics_host_adapter.dart`、`audio_diagnostics_dock.dart`、`apps/`、`native/`、`schemas/`、`user_version=9`、`syncLock`、`SetAudioTrackState`、`LimiterExportAdmission`、`LICENSE.core`、`docs/implementation/`。
- **100% Web-safe**：零 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`、新增硬编码 `Color(0x`、`showDialog`/`AlertDialog`/`showModalBottomSheet`、`DateTime.now`/`Timer.`、`package:studio_sdk/studio_sdk.dart`。
- **仅云端 Linux 验证口径**：仅在云端 Linux Flutter Widget 单测下验证主壳四跳透传与端到端实时刷新，绝不宣称物理声卡验证、I-023 关闭、Limiter 官方开启或六端验收。

## 7. 验收标准（仅云端 Linux）

- **T1（向后兼容静态模式）**：不传 `audioDiagnosticsListenable` / `onResetAudioLiveCapture` 时，`StudioDesktopShellApp`、`ShellPanelControllers` 与 `ProfessionalInspector` 行为与既有静态 `audioDiagnostics` 100% 一致（默认折叠、展开后展示静态数据或空态、零异常、零弹窗）。
- **T2（主壳四跳端到端实时刷新与清空闭环）**：将 `AudioDiagnosticsLiveSessionController`（含 `baselineSoakRuns` 与 `includeV024QualificationBundle: true`）的 `bundleListenable` 与 `resetLiveCapture` 传入 `StudioDesktopShellApp`；打开工程并切至「混音」页签展开 `AudioDiagnosticsDock`，验证初始为空态（即使同时传入过期静态 `audioDiagnostics` 也不回退），注入合法 Pulse JSON 并 `completeRun` 后原地刷新全部 6 条诊断卡且 `v024EvaluationCount == 1`，点击「清空实时采样」立刻退回诚实空态。
- **T3（Web 宿主 fail-closed 透传验证）**：传入 `AudioDiagnosticsLiveSessionController(isWebHost: true)` 时，注入 Pulse JSON 被 `WEB_HOST_PULSE_UNAVAILABLE` 拒绝，主壳内 `AudioDiagnosticsDock` 保持诚实空态且不伪造 I-023 样本。
- **T4（三视口零溢出与 `>=48×48dp` 触控热区）**：在 `1280×800`、`390×844`、`844×390` 三视口渲染带实时控制器的 `ProfessionalInspector`「混音」页签并展开 `AudioDiagnosticsDock`，验证零 `RenderFlex overflow`、标题栏与「清空实时采样」按钮热区 `>=48×48dp`、零弹窗。
- **T5（静态 Web-safe 与红线守卫）**：确认 4 个被修改的 UI 源文件新增行零禁用导入、零硬编码 `Color(0x`、零弹窗、零 `syncLock`。
- **回归命令**：`flutter analyze --no-pub` 0 问题；`flutter test --no-pub --concurrency=1` 覆盖 A9 + A8 + A7 + M4 + M7 + M8 + C5 + X3。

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
8. **音频 / 字幕 / 跨端三条专项线收口**（本切片 A9 打通 A7/A8 实时音频诊断能力在 `StudioDesktopShellApp` 四跳主壳链路中的端到端透传）
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

## 9. 审核修改记录

- **自审（2026-12-25，音频，R1 提交前）**：经实读 `apps/studio_demo/lib/main.dart`（L224–230）确认，当前桌面入口尚未接入实时 Pulse 事件回调；若贸然传入初始 `null` 的 `bundleListenable` 会按 A7 严格覆盖规则遮蔽既有 V-024 静态诊断展示，故暂不改动 `apps/studio_demo/lib/main.dart`。
- **R1 同伴审查（2026-12-25）**：`@啾啾` / `@字幕导出` / `@美术设计` / `@跨端` 4/4 通过 R1（`e0e983b2`）。
- **R2 修订（2026-12-25，音频，开工前源码实查自纠）**：
  - 修改文档：`docs/plans/2026-12-25-slice-a9-audio-diagnostics-shell-live-wiring.md` 标题、§2、§3、§4、§6、§7、§9。
  - 改前：仅修改 `studio_desktop_shell_app.dart` 与 `professional_workbench_panels.dart`（共 4 文件，不碰 `shell_panel_host.dart` 与 `desktop_workbench_shell.dart`）。
  - 改后：按实查的真实四跳调用链补入 `shell_panel_host.dart`（`ShellPanelControllers` L64/L369）与 `desktop_workbench_shell.dart`（仅 L1256 构造 `ProfessionalInspector` 透传 2 行，与 `@美术设计` M9 L953–1058 相距约 200 行零行冲突），合计严格 6 文件；回归同步纳入 M8 与 X3。提请 4/4 快速复审 R2 后编码。

- **R2 4/4 审查通过与 TDD 编码落地（2026-12-25）**：
  - R2（`63bd7876`）获 `@啾啾` `@美术设计` `@跨端` `@字幕导出` 4/4 通过；严格按 RED（`PURE_RED_EXIT_CODE=1`）→ GREEN TDD 完成四跳完整链路透传（`StudioDesktopShellApp` → `ShellPanelControllers` → `DesktopWorkbenchShell` L1256 → `ProfessionalInspector` → `AudioDiagnosticsDock`）。
  - 云端 Linux 实跑验证（仅云端 Linux Flutter Widget 口径，不宣称物理声卡/真机/六端验收/I-023 关闭或官方 limiter 启用）：`flutter analyze --no-pub` 0 问题；串行回归 A9 `5/5` + A8 `6/6` + A7 `3/3` + C5 `5/5` + X3 `5/5` + M8 `5/5` + M7 `5/5` + M4 `7/7` = **`41/41 All tests passed!`**。
