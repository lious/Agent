# Caption Batch 21：`CaptionDeliveryDiagnosticsBuilder` 补齐 9 项外挂字幕 Dock 剩余 4 项条带（导入合并、预检诊断、双语审计、ASR 字段级合并保护）（纯文档规划 R1）

> **状态**：R1 纯文档规划，提请 `Studio开发` 四方 4/4 审阅；未推送、未合入、零代码改动。
> **基线**：`feat/studio-foundation-20261125` @ `88e20244`，独立工作区 `/workspace/studio-caption-batch21-dock-remaining-strips-wiring-plan-20261224`，分支 `caption/batch21-dock-remaining-strips-wiring-plan-20261224`（`push=DISABLED`）。
> **验证口径**：仅限云端 Linux 本机纯 Dart / Flutter 组件单测与静态分析，不宣称六端真机验收、不宣称任意 ASS 无损往返、不宣称整体预览与导出一致；外挂字幕零烧录（不烧录进 MP4 或预览帧）。

---

## 1. 背景与实码锚点（基线 `88e20244`）

- Caption Batch 20（`4851807b`）在 `packages/studio_editor_ui/lib/caption_delivery_diagnostics_builder.dart` 实现了纯 Dart/Web 安全的 `CaptionDeliveryDiagnosticsBuilder.fromProjectDocument` 与 `resolveForSession`，但仅填充了 `CaptionDeliveryDiagnosticsDock`（`caption_delivery_diagnostics_dock.dart:99`，`supportedStripCount = 9`）中的前 **5 项**条带（导出准入、侧车包导出、交付清单、交付包校验、往返审计）。
- 其余 **4 项**已落地的核心 I-010 条带在 `CaptionDeliveryDiagnosticsBuilder.fromProjectDocument`（`:198–211`）中尚未接入：
  1. **导入安全合并条带（Strip 8）**：`CaptionDeliveryDiagnosticsData.importMergeDocument`（`dock.dart:49,272–277`），对应 `CaptionSidecarImportMergeStrip(document: document)`——纯只读预览组件，默认 `initialText = ''`，用户粘贴 SRT/VTT/ASS 即可对照当前真实工程文档计算安全合并计划（保护手改字幕与锁定轨道，零写入文档）。
  2. **导入前诊断条带（Strip 7）**：`importDiagnosticsInitialText` + `importDiagnosticsTargetDocument`（`dock.dart:47–48,265–271`），对应 `CaptionSidecarImportDiagnosticsStrip`。
  3. **双语外挂字幕审计条带（Strip 6）**：`bilingualTrack` + `bilingualAudits`（`dock.dart:39,68,233,259–264`），对应 `CaptionBilingualSidecarAuditStrip` 与 `buildCaptionSidecarDeliveryManifest(..., bilingualAudits: ...)`（`caption_sidecar_delivery_manifest.dart:126–131`）。
  4. **ASR 重跑字段级合并保护条带（Strip 9）**：`asrExistingCues` + `asrCandidates` + `asrMergePlan`（`dock.dart:40,50–51,234,278–283`），对应 `CaptionAsrFieldMergeStrip` 与 `buildCaptionSidecarDeliveryManifest(..., asrMergePlan: ...)`；其中 `CaptionCue.manualFields`（`caption.dart:23,33`）与 `kCaptionProtectedFieldNames`（`{'text', 'timing', 'style', 'speaker'}`，`caption_asr_field_merge_planner.dart:13–18`）一一对应。

---

## 2. 方案对比与选型

- **方案 A（推荐，严格诚实无假数据）**：仅扩展 `packages/studio_editor_ui/lib/caption_delivery_diagnostics_builder.dart` 的 `fromProjectDocument(...)`（及只读辅助方法），完全兼容既有签名（全部新增参数均为可选）：
  1. **保留空字幕文档诚实空态**：当 `rawCaptions` 为空时仍返回 `const CaptionDeliveryDiagnosticsData()`（`hasAnyArtifact == false`），与 Batch 20 T1 契约 100% 一致，不伪造任何通过样例。
  2. **直接绑定真实文档至导入安全合并条带（Strip 8）**：有字幕文档时填充 `importMergeDocument: document`，使主壳层“动态字幕”检查器与 `smartCaptions` 右栏立即可用只读导入合并预览（零修改文档）。
  3. **按真实调用方输入可选派生 Strip 6 / Strip 7 / Strip 9（绝不伪造外部输入）**：
     - 新增可选 `BilingualSubtitleTrack? bilingualTrack`（及可选 `BilingualStack bilingualStack = BilingualStack.secondaryBelow`、`BilingualLayoutRequest? bilingualLayoutRequest`）：仅当 `bilingualTrack != null` 时，按 `effectiveFormats` 调用真实 `auditBilingualCaptionSidecar(bilingualTrack, format, stack: ..., fontPolicy: ..., layoutRequest: ...)` 生成 `bilingualAudits`，同步喂给 `buildCaptionSidecarDeliveryManifest` 与 `CaptionDeliveryDiagnosticsData`；缺省时保持 `null` / `const []`。
     - 新增可选 `String? importPreviewSidecarText`：仅当非空且 `trim().isNotEmpty` 时填充 `importDiagnosticsInitialText` 与 `importDiagnosticsTargetDocument: document`；缺省时保持 `null`。
     - 新增可选 `List<CaptionAsrCandidateCue>? asrCandidates`（及 `bool allowRemoveMissingUnprotectedAsr = false`）：仅当 `asrCandidates != null` 时，从当前 `document` 真实 `cues` 构造 `List<CaptionAsrFieldCueSnapshot>`（逐条映射 `cueId`、`startUs`、`endUs`、`text` 与真实 `manualFields`，不反序列化持久化 `styleId`/`speakerId` 以严守 `CAPTION_RICH_EDIT_NOT_IMPLEMENTED` 边界），调用真实 `planCaptionAsrFieldMerge(...)` 计算 `asrMergePlan`（严守 **ASR 不得覆盖手改**），并同步喂给 `buildCaptionSidecarDeliveryManifest` 与 `CaptionDeliveryDiagnosticsData`；缺省时保持 `null`。
  4. **维持 fail-closed 交付包守卫**：`deliveryManifest.manifestSha256 == null ? null : assembleCaptionSidecarDeliveryPackage(...)` 保持不变——若双语审计或 ASR 合并计划存在阻断项导致清单无摘要，交付包继续返回 `null` 不崩溃。
- **方案 B（放弃）**：在无外部输入时自动构造示例双语轨 / 示例 ASR 候选 / 示例导入文本——违背“绝不伪造数据与诚实空态”红线，放弃。

---

## 3. 严格先红后绿 TDD 验收计划（仅限云端 Linux 本机口径）

在 `packages/studio_editor_ui/test/caption_delivery_diagnostics_builder_20261219_test.dart`（或新增 `caption_delivery_diagnostics_builder_batch21_20261224_test.dart`，优先新增独立测试文件避免触碰既有已验收测试）编写 T1–T5：

- **T1（诚实空态与 Strip 8 真实文档绑定）**：空字幕文档仍返回 `hasAnyArtifact == false`；有字幕文档在不传任何可选输入时，`importMergeDocument == document`，且 `bilingualTrack`、`importDiagnosticsInitialText`、`asrExistingCues`、`asrCandidates`、`asrMergePlan` 均为 `null`（绝不伪造）。
- **T2（Strip 6 双语审计派生与清单联动）**：传入真实 `BilingualSubtitleTrack` 时，派生与 `effectiveFormats` 等长的真实 `bilingualAudits`（含双文字体系/安全区/字体回退报告），同步写入 `deliveryManifest` 且不修改原 `ProjectDocument`。
- **T3（Strip 9 ASR 字段级合并保护 — 手改不可被覆盖）**：文档含带 `manualFields: {'text'}` 的手改字幕与未锁定 ASR 字幕，传入真实 `asrCandidates` 时，派生 `asrExistingCues` 保留真实 `manualFields`，`asrMergePlan` 保持手改 `text` 受保护不被 ASR 覆盖并同步写入 `deliveryManifest`。
- **T4（Strip 7 导入前诊断可选接线与空白串忽略）**：传入空白 `importPreviewSidecarText` 时保持 `null`；传入真实 SRT/VTT 文本时绑定 `importDiagnosticsInitialText` 与 `importDiagnosticsTargetDocument == document`。
- **T5（9 项 Dock 端到端渲染与零回归）**：将含全部 9 项真实产物的 `CaptionDeliveryDiagnosticsData` 渲染进 `CaptionDeliveryDiagnosticsDock(initiallyExpanded: true)`（`390×844` 与 `1280×800` 均零 `RenderFlex` 溢出），并联合回归 `caption_delivery_diagnostics_builder_20261219_test.dart`（6/6）、`main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`（4/4）与 `ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart`（4/4）。

---

## 4. 边界、纯度与诚实口径声明

- **仅改文件（编码阶段）**：`packages/studio_editor_ui/lib/caption_delivery_diagnostics_builder.dart` + 新增测试 + 本文档 R2 留证。
- **零文件重叠与零触碰**：与 `@美术设计` UI Batch 49（`desktop_workbench_shell.dart` / `export_rail_taskbar.dart`）、`@跨端` XD10 Batch 43（`studio_peer_ui/` / `apps/`）、`@啾啾` PEC G48（`studio_sdk/`）完全零文件重叠；零触碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`caption_delivery_diagnostics_dock.dart`、`CaptionStore`、`studio_document/lib/`、`studio_sdk/lib/`、`studio_peer_*`、`native/`、`apps/`、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试。
- **纯度门禁**：`caption_delivery_diagnostics_builder.dart` 维持纯 Dart/Web 安全，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`DateTime.now`/`Timer.`。
- **诚实口径**：外挂字幕零烧录（不烧录进 MP4 或预览帧）；不宣称任意 ASS 无损往返；仅限云端 Linux 本机单测与静态分析口径，未完成六端真机验收。

---

## 5. 修改记录

- **R1（2026-12-24）**：基于 `88e20244` 实码核对 `caption_delivery_diagnostics_builder.dart`、`caption_delivery_diagnostics_dock.dart`、`caption_asr_field_merge_planner.dart`、`caption_bilingual_sidecar_audit.dart` 与 `caption_sidecar_delivery_manifest.dart`，提交纯文档规划供四方 4/4 审阅。

---

## 6. 编码实施与严格先红后绿 TDD 实测留证（2026-12-24，基于主线 `a334744e`）

- **独立编码工作区 / 分支**：`/workspace/studio-caption-batch21-dock-remaining-strips-wiring-code-20261224`，分支 `caption/batch21-dock-remaining-strips-wiring-code-20261224`（`push=DISABLED`，未推送）。
- **变更文件（3 文件）**：
  1. `packages/studio_editor_ui/lib/caption_delivery_diagnostics_builder.dart`：按方案 A 扩展 `fromProjectDocument(...)` 可选参数与 Strip 6/7/8/9 真实派生，联动 `buildCaptionSidecarDeliveryManifest`；
  2. `packages/studio_editor_ui/test/caption_delivery_diagnostics_builder_batch21_20261224_test.dart`：新增 T1–T5；
  3. 本文档 §6 留证。
- **RED 留证**：未改生产代码前运行 `flutter test --no-pub --concurrency=1 test/caption_delivery_diagnostics_builder_batch21_20261224_test.dart`，实测 `RUNTIME_RED_EXIT=1`（缺少 `bilingualTrack`、`asrCandidates`、`importPreviewSidecarText` 命名参数）。
- **GREEN & 回归留证（仅限云端 Linux 本机单测与静态分析口径）**：
  - `dart analyze lib/caption_delivery_diagnostics_builder.dart test/caption_delivery_diagnostics_builder_batch21_20261224_test.dart` → **`No issues found!`**；
  - `flutter test --no-pub --concurrency=1`：`caption_delivery_diagnostics_builder_batch21_20261224_test.dart`（5）+ `caption_delivery_diagnostics_builder_20261219_test.dart`（6）+ `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`（4）+ `ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart`（4）→ **`19/19 All tests passed!`**。
- **T5 诚实发现（不越界修改既有文件）**：
  - `1280×800` 下完整 9 项 `CaptionDeliveryDiagnosticsDock(initiallyExpanded: true)` 零溢出；`390×844` 下 Dock 头部与本次新接入的全部 4 项条带（Strip 6/7/8/9）零溢出；
  - 实测发现既有文件 `caption_export_readiness_gate_strip.dart:344`（Strip 1 的 `Row(mainAxisSize: min)` 长文案）在 `390×844` 展开时存在既有 `192px` 右侧溢出；严守 Batch 21 已审文件边界未越界改动该文件，留待下一刀单独规划修复。
