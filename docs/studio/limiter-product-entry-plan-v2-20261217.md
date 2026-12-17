# I-060 Limiter 产品入口未决项收敛 · 规划 v2（2026-12-17 Asia/Shanghai）

> 阶段：规划设计（仅文档，不改产品代码、不编码、不推送、不合入 `main`）。
> 基线：`feat/studio-foundation-20261125` = `1ddcc540`；工作区 `/workspace/studio-audio-plans-20261217`；分支 `audio/closed-items-plans-20261217`（push URL `DISABLED`）。
> 承接：`audio/limiter-entry-20261210`（`31a81efb`）中的 `docs/studio/limiter-product-entry-plan.md` 与 `review-jiujiu-limiter-product-entry-rereview-20261210.md`。
> **预览与导出仍然不一致。V-024 / I-060 仍为 planned；`OfficialLimiterAdvancedDspGate.isQualified == false`、`defaultExportUsesLimiter == false`。**

## 1. 基线只读核对（`1ddcc540`）

- I-060 / V-024 真分块 Limiter 算法与导出合格测第一切片（`b1ab8e1e`/`ac59b0ab`）已随 `7c1cfb5a` 合入共享分支。
- `packages/studio_editor_ui/lib/desktop_workbench_shell.dart` L877–960：`_DrawerPane` 已持有父组件 `StudioDesktopShellApp` 构造的唯一一份 `controllers`（`ShellPanelControllers`），抽屉工具 `audioLoudness` 通过 `controllers.buildPanel(StudioFeatureEntry.audioLoudness)` 返回 `AudioLoudnessLimiterPanel(controller: controllers.loudness)`。
- 同一 `_DrawerPane` 在 L940 调用 `ProfessionalInspector(controller: session.professional, tab: session.professional.inspectorTab)`；`ProfessionalInspector`（`professional_workbench_panels.dart` L83–91）目前仅接收 `controller` 与 `tab`，故检查器「混音」标签内尚无 `AudioLoudnessLimiterPanel`。

## 2. 三处未决项收敛提案（请四方表决）

### Q1：同一份 `ShellPanelControllers.loudness` 如何传入检查器「混音」
- **方案 A（推荐）**：在 `ProfessionalInspector` 新增可选参数 `final EditorLoudnessMeterController? loudnessController;`（默认 `null`，不破坏任何现有调用方与测试）。`_DrawerPane`（`desktop_workbench_shell.dart` L940）传入 `loudnessController: controllers.loudness`。在 `ProfessionalInspector` 的 `'混音'` 分支内，当 `loudnessController != null` 时直接复用已有 `AudioLoudnessLimiterPanel(controller: loudnessController!)`，保持原有诚实徽章（`code-layer DSP / V-024 and I-060 remain planned`，写明不在默认导出路径）。
- 方案 B（在 `_DrawerPane` 外层包 `Column` 拼接面板）：会打断 `ProfessionalInspector` 内部单一 `SingleChildScrollView` 滚动与键盘焦点，不推荐。
- 方案 C（检查器内新建 `EditorLoudnessMeterController()`）：违反「同一面板、同一份控制器」要求，否定。

### Q2：首页快捷工具文案（`音频分离与响度` vs `音频`）
- **提案**：本切片**保持**现有 `creation-hub-tool-audio` 文案与行为不变，不破坏既有 `creation_hub_and_workbench_test.dart`；若美术设计后续统一首页快捷工具命名，在美术视觉切片中统一调整。

### Q3：首页到面板之间是否新增独立「音频工具面」
- **提案**：**不新增**空白中间页。首页 `creation-hub-tool-audio` 继续直达抽屉 `audioLoudness`（`AudioLoudnessLimiterPanel`），检查器「混音」内嵌同一 `AudioLoudnessLimiterPanel`（共享 `ShellPanelControllers.loudness`），两条路径状态同步、零重复面板。

## 3. 范围与红线（不变）

- **不**把 Limiter 接进产品默认导出（`OfficialLimiterAdvancedDspGate.isQualified == false`、`defaultExportUsesLimiter == false`）。
- **不**在本切片改导出策略里的 Limiter 选项（继续等预览与导出一致性收口）。
- **不**改手调音量、不碰 `prepare/poll/dispatch` / Pulse / I-023、不改 `SetAudioTrackState` / `syncLock`。
- **零新增** `dart:io`；不改 `user_version=9`、冻结测试、`LICENSE.core`、`remainingAcceptance`。
- 仅在 Linux 本地验收 Widget/单测，不宣称全平台完成，不把 V-024 / I-060 写成通过。

## 4. 审核通过后的改动文件与验收测试（仅限 Linux）

- `packages/studio_editor_ui/lib/professional_workbench_panels.dart`：`ProfessionalInspector` 增加可选 `loudnessController`，`'混音'` 分支复用 `AudioLoudnessLimiterPanel`。
- `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`：`_DrawerPane` 传入 `loudnessController: controllers.loudness`。
- 新增测试 `packages/studio_editor_ui/test/workbench/limiter_inspector_entry_20261217_test.dart`：
  1. 切换到检查器「混音」出现 `audio-loudness-limiter-panel` 且展示诚实徽章。
  2. 在抽屉 `audioLoudness` 与检查器「混音」之间切换时，控制器状态为同一实例（改一处参数，另一处读到同一状态）。
  3. 首页 `creation-hub-tool-audio` 既有到达路径继续通过；不断言默认导出启用 Limiter。

## 5. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应轮次 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-17 | `limiter-product-entry-plan-v2-20261217.md` | 全文新增 | `audio/limiter-entry-20261210`（`31a81efb`）将传递路径、首页文案、中间音频工具面三处留为不定、暂停编码 | 基于 `1ddcc540` 核对 `_DrawerPane` / `ProfessionalInspector` 现状，给出 Q1（可选 `loudnessController` 参数复用 `ShellPanelControllers.loudness`）、Q2（保持首页文案与测试稳定）、Q3（不新造空白中间页）收敛提案，送四方审核；未编码、未推送 | 啾啾跟进待推进切片与未决项收敛 |
