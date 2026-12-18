# P0-A UI Batch 26 纯文档规划：主壳真实诊断 / 交付 / 跨端调度入口挂载与真实数据绑定契约（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待四方审阅齐 4/4 后再进入编码）。
> **阶段**：Stage 1 规划设计（遵循 `brainstorming` + `writing-plans` 规范）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`origin/feat/studio-foundation-20261125` = **`106ec318`**（已合入 P0-B UI Batch 25 `d8636a2e`，26 个 `*_strip.dart` 已统一收敛至 `EditingBayTokens`）。
> **工作区 / 分支**：`/workspace/studio-art-ui-batch26-p0a-plan-20261219` / `art/ui-batch26-main-shell-entrypoints-plan-20261219`（`remote.origin.pushurl = DISABLED`，作者 `Grok Bot <grok-bot@example.invalid>`）。
> **诚实口径**：本批次仅完成「云端 Linux 本机 Widget 入口挂载、诚实空态与只读真实数据绑定契约」验证；**不宣称**六端（Web / macOS / Windows / Linux / iOS / Android）真机视觉验收通过，**不宣称**直接 RTC 可用，**不宣称** I-023 或 V-024/I-060 已关闭，**不宣称**预览与导出整体一致。

---

## 1. 背景与缺口定位（基于 `106ec318` 实测事实）

在 `docs/studio/plan/global-art-ui-gap-audit-20261219.md`（已合入 `22042f0f`）确认的 P0 优先级中：
- **P0-B（Batch 25，`106ec318`）已完成**：26 个 `*_strip.dart` 的 241 处 UI 硬编码色值已全部收敛至 `EditingBayTokens`（WCAG AA 4.5:1）。
- **P0-A（本批次 Batch 26）核心缺口**：当前仓库共 28 个 `*_strip.dart`：
  - `playback_perf_hud_strip.dart`（1 个）已挂载在 `DesktopWorkbenchShell`；
  - `sequence_background_rgba_strip.dart`（1 个）明确留待 **P0-C（Batch 27）** 与 `SetSequenceBackgroundRgba` 文档命令一并接线，避免在 Batch 26 提前挂成无写能力的只读壳；
  - 其余 **26 个**（**9 个字幕交付/审计**、**6 个音频诊断/门禁**、**11 个跨端调度/审计**）虽然已统一 `EditingBayTokens`，但在 `StudioDesktopShellApp` 导入闭包中仍不可达（0 命中）。

对照 `106ec318` 主壳真实挂载点：
- `packages/studio_editor_ui/lib/desktop_workbench_shell.dart:1022`：`ProfessionalInspector` 右侧检查器已有 6 个页签：`['基础', '动效', '调色', '混音', '动态字幕', '品牌']`；
- `packages/studio_editor_ui/lib/professional_workbench_panels.dart:188–231`：`'混音'`（含 `AudioLoudnessLimiterPanel`）与 `'动态字幕'` 页签已就位；
- `packages/studio_editor_ui/lib/shell_panel_host.dart:98–113, 251–261`：`ShellPanelControllers` 已真实持有 `computeCoordinator`、`computeScheduleNotifier`、`computeLiveDiagnosticsNotifier` 并注入 `DevicePairingPanel`（`packages/studio_editor_ui/lib/device_pairing_panel.dart:12–100`）。

---

## 2. 方案设计：三域内联可折叠宿主 + 诚实空态 + 可选真实数据源注入

### 2.1 设计原则（严格对齐用户指令与四方红线）
1. **就地内联、零弹窗**：所有入口均以可折叠内联区段（`ExpansionTile` / 自定义 `EditingBayTokens` 折叠头）挂载在现有主壳面板中，**零弹窗、零模态层、零新路由强切**，所有可点击触控目标 `>= 48×48dp`。
2. **绝不伪造通过样例（Honest Empty / Uncollected State）**：当本机尚无真实采集的音频 soak/parity 报告、尚无字幕外挂交付/导入会话产物、或跨端仍处于单机 `standalone`（`connectedPeerCount == 0`、`jobs.isEmpty`）时，对应区段展示诚实的「未采集 / 单机本机回退 / 暂无字幕轨或交付产物」空态提示，**绝不**构造假的绿色通过数据喂给任何 strip。
3. **三枚不可关闭诚实锁常驻**：主壳诊断汇总头固定展示且不可关闭：
   - `直接 RTC 不可用（托管网络策略）`
   - `仅限云端 Linux 本机验证`
   - `未完成六端真机验收`
4. **纯 Dart / Flutter Web-safe**：`packages/studio_editor_ui/lib/` 内零 `dart:io`、零 `dart:ffi`、零 `package:studio_sdk/studio_sdk.dart`、零 `package:flutter/material.dart`（统一使用 `package:material_ui/material_ui.dart`），零改 `studio_editor_ui.dart` barrel、零改 `workbench_editing_bay_theme.dart`。

### 2.2 三个主壳真实入口与 26 个 Strip 归属映射

| 领域 | 主壳挂载位置（`106ec318` 真实入口） | 新增宿主组件 | 纳入的 `*_strip.dart`（合计 26 个） | 真实数据来源与空态口径 |
| --- | --- | --- | --- | --- |
| **字幕交付与外挂审计（9 个）** | `ProfessionalInspector` → `'动态字幕'` 页签内联折叠区（`professional_workbench_panels.dart:220`） | `CaptionDeliveryDiagnosticsDock`（新文件 `caption_delivery_diagnostics_dock.dart`） | `CaptionExportReadinessGateStrip`、`CaptionSidecarBundleExportStrip`、`CaptionSidecarDeliveryManifestStrip`、`CaptionSidecarDeliveryPackageStrip`、`CaptionSidecarRoundtripAuditStrip`、`CaptionBilingualSidecarAuditStrip`、`CaptionSidecarImportDiagnosticsStrip`、`CaptionSidecarImportMergeStrip`、`CaptionAsrFieldMergeStrip` | 读取当前工程真实字幕轨/条目统计（来自 `ProfessionalWorkbenchController` / `CaptionDeliveryDiagnosticsData` 可选注入）；无字幕条目或未执行导出/导入会话时显示诚实空态；外挂字幕零烧录、不触碰 `CaptionStore` 与 schema v9。 |
| **音频 I-023 / V-024 诊断（6 个）** | `ProfessionalInspector` → `'混音'` 页签内联折叠区（`professional_workbench_panels.dart:188`） | `AudioDiagnosticsDock`（新文件 `audio_diagnostics_dock.dart`） | `AudioI023UnderrunPhaseStrip`、`AudioI023MultiRunSoakStrip`、`AudioI023SoakTrendStrip`、`AudioI023ClosureEvidenceGateStrip`、`AudioV024ParityDiagnosticsStrip`、`AudioV024QualificationBundleStrip` | 读取宿主/会话可选注入的 `AudioDiagnosticsBundleData`（本机真实采集结果）；未注入或为空时显示诚实「未采集本机音频诊断样本」空态；强制维持 `i023Closed == false`、`physicalPresentationVerified == false`、`verifiedOnLinuxNullSinkOnly == true`、`defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`；不触碰 `SetAudioTrackState` / `syncLock` / 官方 Limiter 门禁 / 声线克隆。 |
| **跨端 XD10 调度与审计（11 个）** | `DevicePairingPanel` 内联折叠区（`device_pairing_panel.dart:96`，由 `ShellPanelControllers.buildPanel(StudioFeatureEntry.devicePairing)` 直连，工作台与设置中心均可到达） | `CrossDeviceDispatchDiagnosticsDock`（新文件 `cross_device_dispatch_diagnostics_dock.dart`） | `CrossDeviceWorkloadPartitionStrip`、`CrossDeviceChunkAssemblyStrip`、`CrossDeviceLeaseWatchdogStrip`、`CrossDeviceChunkRetryOrchestratorStrip`、`CrossDeviceWorkloadCheckpointResumeStrip`、`CrossDeviceExecutionFinalizerStrip`、`CrossDeviceMultiWorkloadSchedulerStrip`、`CrossDeviceSessionAuditBundleStrip`、`CrossDeviceAuditHandoffComparatorStrip`、`CrossDevicePeerDrainStrip`、`CrossDevicePeerQuarantineStrip` | 直接消费 `DevicePairingPanel` 已有的 `ComputeSessionScheduleSnapshot` + `ComputeLiveDiagnosticsState`（并预留可选 `CrossDeviceDiagnosticsData` 只读聚合模型接口，无缝对接 @跨端 即将提交的 `packages/studio_peer_ui/` 同会话聚合适配器）；当 `localRole == standalone` 或无活跃任务/无聚合子报告时显示诚实「单机本机回退，无跨端活跃分片/审计数据」空态；强制维持 `directRtcAvailable == false` 与三枚诚实锁。 |

### 2.3 对四方协同接口的解耦约定（避免阻塞彼此）
- **美术设计（本批次 Batch 26）**：负责主壳 3 个内联折叠宿主组件（`EditingBayTokens` 视觉规范、`>= 48×48dp` 触控热区、三枚不可关闭诚实锁、诚实空态、26 个 strip 的按需条件渲染）以及 `StudioDesktopShellApp` / `ShellPanelControllers` / `ProfessionalInspector` / `DevicePairingPanel` 的只读可选数据注入参数，全部默认 `null`（不破坏任何既有构造函数调用点与既有测试）。
- **跨端（并行推进）**：在 `packages/studio_peer_ui/` 提供纯 Dart Web-safe 的同会话只读聚合适配器；合入后，主壳宿主可直接将其聚合输出映射进 `CrossDeviceDiagnosticsData`，无需改 UI 结构。
- **字幕导出（并行/复审把关）**：审核 `CaptionDeliveryDiagnosticsDock` 的字幕统计口径、外挂零烧录表述及 9 个字幕 strip 的空态/实数据映射，确保不碰 `CaptionStore` 与 schema v9。
- **音频（并行/复审把关）**：审核 `AudioDiagnosticsDock` 的未采集空态与 I-023 / V-024 诚实锁，确保绝不伪造 soak/parity 通过样本，不碰 `SetAudioTrackState` / `syncLock` / 官方 Limiter 门禁。

---

## 3. 编码阶段文件清单（严格先红后绿 TDD）

### 新增文件（4 个）
1. `packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart`：字幕交付与外挂审计内联折叠宿主 + `CaptionDeliveryDiagnosticsData` 只读数据壳（导入全部 9 个 `caption_*_strip.dart`，仅在对应真实字段非空时渲染该 strip，否则渲染诚实空态行）。
2. `packages/studio_editor_ui/lib/audio_diagnostics_dock.dart`：音频 I-023 / V-024 诊断内联折叠宿主 + `AudioDiagnosticsBundleData` 只读数据壳（导入全部 6 个 `audio_*_strip.dart`，未采集时渲染诚实空态行）。
3. `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`：跨端 XD10 调度与审计内联折叠宿主 + `CrossDeviceDiagnosticsData` 只读数据壳（导入全部 11 个 `cross_device_*_strip.dart`，单机/空闲时渲染诚实空态行，顶部常驻三枚诚实锁）。
4. `packages/studio_editor_ui/test/main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`：纯 Flutter Widget TDD 守卫测试（T1–T6，零 `dart:io`，统一 `package:material_ui/material_ui.dart`）。

### 修改文件（4 个，均为向后兼容可选参数扩展）
1. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`：在 `ProfessionalInspector` 的 `'动态字幕'` 页签挂载 `CaptionDeliveryDiagnosticsDock`，在 `'混音'` 页签挂载 `AudioDiagnosticsDock`；新增向后兼容的可选参数 `captionDeliveryDiagnostics`、`audioDiagnostics`（默认 `null`）。
2. `packages/studio_editor_ui/lib/device_pairing_panel.dart`：在 `DevicePairingPanel` 的 `scheduleCard` 下方挂载 `CrossDeviceDispatchDiagnosticsDock`；新增向后兼容的可选参数 `crossDeviceDiagnostics`（默认 `null`）。
3. `packages/studio_editor_ui/lib/shell_panel_host.dart`：`ShellPanelControllers` 透传可选的 `crossDeviceDiagnostics`、`audioDiagnostics`、`captionDeliveryDiagnostics`（默认 `null`）。
4. `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart` / `desktop_workbench_shell.dart`：透传可选诊断数据到 `ShellPanelControllers` 与 `ProfessionalInspector`，不改变 4 区布局、不破坏任何既有构造函数与既有测试。

### 明确零改动红线
- 零改动：`packages/studio_editor_ui/lib/workbench_editing_bay_theme.dart`、`packages/studio_editor_ui/lib/studio_editor_ui.dart`、26 个既有 `*_strip.dart` 本体、`sequence_background_rgba_strip.dart`（留待 P0-C Batch 27）、`schemas/project.schema.json`、SQLite `user_version=9`、`CaptionStore`、`LICENSE.core`、`docs/implementation/`、`native/`、`packages/studio_document/`、`packages/studio_sdk/`、`packages/studio_peer_ui/`、所有冻结测试。

---

## 4. TDD 测试矩阵（`main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`）

| 编号 | 验证目标 | 断言要点 |
| --- | --- | --- |
| **T1** | 主壳 `StudioDesktopShellApp` 导入闭包可达性 + 诚实空态（字幕） | 挂载 `ProfessionalInspector(tab: '动态字幕')`（`captionDeliveryDiagnostics: null`），可见 `Key('caption-delivery-diagnostics-dock')`；展开后展示诚实未生成交付产物空态，**零**伪造通过徽章，且外挂零烧录文案可见；传入真实 `CaptionDeliveryDiagnosticsData` 子项时，对应字幕 strip 正确渲染。 |
| **T2** | 主壳 `ProfessionalInspector(tab: '混音')` 音频诊断诚实空态与真实数据渲染 | `audioDiagnostics: null` 时可见 `Key('audio-diagnostics-dock')`，展开后展示诚实「未采集本机音频诊断样本」空态，**零**伪造 soak/parity 通过样本；传入真实 `AudioDiagnosticsBundleData` 子项时，对应音频 strip 正确渲染且维持 I-023 / V-024 诚实锁。 |
| **T3** | `DevicePairingPanel` 跨端调度诊断诚实空态与真实数据渲染 | 默认单机快照下可见 `Key('cross-device-dispatch-diagnostics-dock')`，常驻三枚不可关闭诚实锁（`直接 RTC 不可用（托管网络策略）`、`仅限云端 Linux 本机验证`、`未完成六端真机验收`）；`crossDeviceDiagnostics: null` 时展示诚实单机回退空态；传入真实 `CrossDeviceDiagnosticsData` 子项时，对应跨端 strip 正确渲染。 |
| **T4** | 全量 26 个 strip 从三宿主可达（按需渲染） | 向三宿主分别传入对应全量真实子数据，验证 9 个字幕 + 6 个音频 + 11 个跨端 strip 全部可无异常渲染，且零溢出错（`takeException() == null`）。 |
| **T5** | `EditingBayTokens` 与触控热区守卫 | 三宿主折叠头与交互按钮高度/宽度 `>= 48.0dp`，且零硬编码 `Color(0x...)`（全部使用 `EditingBayTokens`）。 |
| **T6** | 零弹窗 / 零禁止导入静态守卫（由验证命令辅助复核） | `rg -n "dart:io|dart:ffi|package:studio_sdk|package:flutter/material\.dart|showDialog|AlertDialog|\bDialog\b"` 对新增/修改文件 0 命中；`dart analyze` 零问题；既有主壳测试与 93 个 strip/theme 测试全绿。 |

---

## 5. 自审清单

- [x] 已在 `106ec318` 实测确认 28 个 `*_strip.dart` 分类（1 已挂载 + 1 留待 P0-C Batch 27 + 26 纳入本批次 Batch 26）。
- [x] 已核实主壳真实挂载点：`ProfessionalInspector`（`混音` / `动态字幕`）、`DevicePairingPanel`、`ShellPanelControllers`、`StudioDesktopShellApp`。
- [x] 严格坚持「就地内联零弹窗 + 诚实空态不伪造数据 + 三枚不可关闭诚实锁 + `EditingBayTokens` + `>= 48×48dp`」。
- [x] 所有新增参数均为向后兼容可选参数（默认 `null`），零破坏既有构造函数与既有测试。
- [x] 零触碰关闭项、schema v9、`CaptionStore`、`SetAudioTrackState`、`syncLock`、官方 Limiter 门禁、直接 RTC、`workbench_editing_bay_theme.dart`、barrel 与冻结测试。
- [x] 诚实标注仅云端 Linux 本机 Widget 验证口径，不宣称六端真机或整包验收；未推送、未合入。

---

## 6. 修改记录

| 日期 | 版本 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | R1 | 全文 | 无 | 基于 `106ec318` 起草 P0-A UI Batch 26 纯文档规划：定义三域主壳内联可折叠宿主（字幕 9 / 音频 6 / 跨端 11）、诚实空态与可选真实数据注入契约、T1–T6 TDD 矩阵 | 落地 `global-art-ui-gap-audit-20261219.md` P0-A 主壳真实入口与数据绑定 |
| 2026-12-19 | `ui-batch26-p0a-main-shell-entrypoints-plan-20261219.md` | R2 编码验收记录 | 4/4 纯文档规划 `527016a8` 待进入 TDD 编码 | 基于最新主线 `f6207a1d` 完成严格先红后绿 TDD 编码：新增 3 个内联折叠 Dock（`caption_delivery_diagnostics_dock.dart` 纳管 9 字幕条、`audio_diagnostics_dock.dart` 纳管 6 音频条、`cross_device_dispatch_diagnostics_dock.dart` 纳管 11 跨端条 + 3 条不可关闭诚实锁徽章）并向后兼容接入 `ProfessionalInspector` / `DevicePairingPanel` / `ShellPanelControllers` / `desktop_workbench_shell.dart` / `StudioDesktopShellApp`；`StudioDesktopShellApp` 传递导入闭包覆盖 27/28 个 `*_strip.dart`（含全部 26 个诊断/交付/调度条，仅余 `sequence_background_rgba_strip.dart` 留给 P0-C Batch 27）；T1–T5 4/4 通过，全量 strip 与主题/壳回归 97/97 通过，4 个新增文件 `dart analyze` 零问题，T6 静态扫描（`Color(0x`、Web-safe、`package:flutter/material.dart`、`package:studio_sdk/studio_sdk.dart`、弹窗）全部 0 命中（仅限云端 Linux 本机 Widget 测试口径） | P0-A UI Batch 26 编码送审 |
