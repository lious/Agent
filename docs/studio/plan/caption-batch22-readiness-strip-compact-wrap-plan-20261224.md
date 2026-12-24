# Caption Batch 22：`CaptionExportReadinessGateStrip` 窄屏（`390×844`）`192px` 右侧溢出修复与全 9 项外挂字幕 Dock 窄屏零溢出收口（纯文档规划 R1）

> **状态**：R1 纯文档规划，提请 `Studio开发` 四方 4/4 审阅；未推送、未合入、零代码改动。
> **基线**：`feat/studio-foundation-20261125` @ `374981d6`，独立工作区 `/workspace/studio-caption-batch22-readiness-strip-compact-wrap-plan-20261224`，分支 `caption/batch22-readiness-strip-compact-wrap-plan-20261224`（`push=DISABLED`）。
> **验证口径**：仅限云端 Linux 本机纯 Dart / Flutter 组件单测与静态分析，不宣称六端真机验收、不宣称任意 ASS 无损往返、不宣称整体预览与导出一致；外挂字幕零烧录（不烧录进 MP4 或预览帧）。

---

## 1. 问题锚点与根因（Caption Batch 21 T5 实测发现，基线 `374981d6`）

- 在 Caption Batch 21 T5 实测全 9 项 `CaptionDeliveryDiagnosticsDock(initiallyExpanded: true)` 于 `390×844` 窄屏展开渲染时，定位到既有文件 `packages/studio_editor_ui/lib/caption_export_readiness_gate_strip.dart:344–356` 存在确定性 `RenderFlex` 右侧溢出（`192px`）：
  - 该处“重叠冲突阻塞导出”切换按钮（`ConstrainedBox(minWidth: 48, minHeight: 48)` → `Container`）内部使用了 `Row(mainAxisSize: MainAxisSize.min, children: [Text('重叠冲突阻塞导出 (blockOnOverlapConflicts): ...')])`；
  - `Row` 对未包裹 `Flexible`/`Expanded` 的子 `Text` 给出无限横向约束，导致长中英文混合标签无法换行，在 `390px` 视口下横向溢出 `192px`。
- 核查其余 Strip 1–5（`caption_export_readiness_gate_strip.dart:201`、`caption_sidecar_bundle_export_strip.dart:282`、`caption_sidecar_delivery_manifest_strip.dart:170`、`caption_sidecar_delivery_package_strip.dart:217/365/485`、`caption_sidecar_roundtrip_audit_strip.dart:151/352`）及 Strip 6–9 后，其余窄屏 `Row` 均仅含短徽章或已包裹 `Expanded`，仅 `:344–356` 存在该溢出。

---

## 2. 方案对比与选型

- **方案 A（推荐，最小外科手术改动）**：
  1. 仅修改 `packages/studio_editor_ui/lib/caption_export_readiness_gate_strip.dart:344–356`：移除多余的 `Row(mainAxisSize: MainAxisSize.min, ...)` 包裹，直接将 `Text(..., softWrap: true)` 放入带 `padding` 与 `ConstrainedBox(minWidth: 48, minHeight: 48)` 的 `Container`（保留完整中英文文案、颜色字号、`>=48×48dp` 触控区、点击切换 `_blockOnOverlapConflicts` 与重算行为 100% 不变）；
  2. 在 `packages/studio_editor_ui/lib/caption_export_readiness_gate_strip.dart:201` 确认短标签+徽章在 `390×844` 下零溢出，如极端字号/长文本有边界风险亦可在不改外观前提下维持安全布局（优先最小改动，仅改 `:344–356`）。
- **方案 B（放弃）**：删减文案或截断为 `TextOverflow.ellipsis`——会隐藏 `blockOnOverlapConflicts` 当前“开启/关闭”关键语义状态，放弃。

---

## 3. 严格先红后绿 TDD 验收计划（仅限云端 Linux 本机口径）

新增独立测试 `packages/studio_editor_ui/test/caption_export_readiness_gate_strip_compact_20261224_test.dart`（T1–T3）：

- **T1（RED → GREEN：`390×844` 单条带零溢出与交互保真）**：在 `390×844` 与 `320×568` 窄屏渲染 `CaptionExportReadinessGateStrip`，断言 `tester.takeException() == null`、按钮触控区 `>=48×48dp`，并验证点击切换 `blockOnOverlapConflicts` 开启/关闭仍即时重算且零异常。
- **T2（`390×844` 与 `1280×800` 全 9 项 `CaptionDeliveryDiagnosticsDock(initiallyExpanded: true)` 零溢出）**：同时填充全部 9 项真实条带（含 Strip 1 `readinessGate` 与其余 8 项），在 `390×844` 与 `1280×800` 均断言零 `RenderFlex` 溢出。
- **T3（既有套件零回归）**：`dart analyze` 零告警，联合回归 `caption_export_readiness_gate_strip` 既有测试、`caption_delivery_diagnostics_builder_20261219_test.dart`、`main_shell_p0a_diagnostics_entrypoints_20261219_test.dart` 与 `ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart` 全绿。

---

## 4. 边界、纯度与诚实口径声明

- **仅改文件（编码阶段）**：`packages/studio_editor_ui/lib/caption_export_readiness_gate_strip.dart` + 新增测试 + 本文档 §6 留证。
- **零文件重叠与零触碰**：与 Caption Batch 21（`caption_delivery_diagnostics_builder.dart`）、UI Batch 50（`bezier_curve_editor_card.dart`/`play_presentation_host.dart`）、XD10 Batch 43、Audio Batch 2、PEC G48 **完全零文件重叠**；零触碰 barrel、`workbench_editing_bay_theme.dart`、`caption_delivery_diagnostics_dock.dart`、`CaptionStore`、`studio_document/lib/`、`studio_sdk/lib/`、`studio_peer_*`、`native/`、`apps/`、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试。
- **纯度门禁**：零新增 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`DateTime.now`/`Timer.`。
- **诚实口径**：外挂字幕零烧录；不宣称任意 ASS 无损往返；仅限云端 Linux 本机组件单测与静态分析口径，未完成六端真机验收。

---

## 5. 修改记录

- **R1（2026-12-24）**：基于 `374981d6` 与 Caption Batch 21 T5 实测结果，提交纯文档规划供四方 4/4 审阅。

## §6 TDD 实测留证（2026-12-24，基线 `a3ae8cff`，云端 Linux 本机口径）

- **独立工作区与分支**：`/workspace/studio-caption-batch22-readiness-strip-compact-wrap-code-20261224`（分支 `caption/batch22-readiness-strip-compact-wrap-code-20261224`，基线 `a3ae8cff`，`push=DISABLED`，未推送）。
- **改动文件（仅 3 文件）**：
  1. `packages/studio_editor_ui/lib/caption_export_readiness_gate_strip.dart`（`:344–356` 移除多余 `Row(mainAxisSize: MainAxisSize.min)` 包裹，改为直接 `Text(..., softWrap: true)`，完整保留中英文文案、`>=48×48dp` 触控区与切换重算逻辑）；
  2. `packages/studio_editor_ui/test/caption_export_readiness_gate_strip_compact_20261224_test.dart`（新增 T1–T2，锁定 `390×844` / `320×568` 独立条带零溢出、触控区与实时切换，以及 `390×844` / `1280×800` 下全 9 项 `CaptionDeliveryDiagnosticsDock(initiallyExpanded: true)` 零溢出）；
  3. 本规划文档 §6 TDD 实测留证。
- **先红后绿实测**：
  - **RED**（未改生产代码前运行 T1–T2）：`RUNTIME_RED_EXIT=1`（`+0 -2`，T1 复现 `A RenderFlex overflowed by 170 pixels on the right.`，T2 复现 `A RenderFlex overflowed by 192 pixels on the right.`）；
  - **GREEN & 回归**：
    - `dart analyze lib/caption_export_readiness_gate_strip.dart test/caption_export_readiness_gate_strip_compact_20261224_test.dart` → `No issues found!`；
    - `flutter test --no-pub --concurrency=1` 运行 `caption_export_readiness_gate_strip_compact_20261224_test.dart`（2）+ `caption_export_readiness_gate_strip_20261218_test.dart`（3）+ `caption_delivery_diagnostics_builder_batch21_20261224_test.dart`（5）+ `caption_delivery_diagnostics_builder_20261219_test.dart`（6）+ `ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart`（4）→ **`20/20 All tests passed!`**。
- **纯度与边界门禁**：零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`DateTime.now`/`Timer.`，零触碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`apps/`、`native/`、`schemas/`、音频/跨端域及冻结测试；仅限云端 Linux 本机组件单测口径，绝不将字幕烧录进 MP4 或预览帧，不宣称任意 ASS 无损往返或六端真机验收。
