# Caption Batch 20 纯文档规划 R1：`CaptionDeliveryDiagnosticsBuilder` 实时派生器与真实 App（`studio_demo` / `studio_web`）诊断接线（2026-12-19 Asia/Shanghai）

> **状态**：R1 纯文档规划（零代码改动），基于主线 `bae526a9`，提请 Studio开发 四方（啾啾 / 音频 / 跨端 / 美术设计）4/4 审阅。

## 1. 背景与现状核验（基于 `bae526a9` 实码）
1. **已挂载壳层**：`CaptionDeliveryDiagnosticsDock` 与 `CaptionDeliveryDiagnosticsData`（`packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart:30`）已贯通 `StudioDesktopShellApp`（`:127` / `:393`）→ `ShellPanelControllers`（`shell_panel_host.dart:56`）→ `DesktopWorkbenchShell`（`:1144`）→ `ProfessionalInspector`（`professional_workbench_panels.dart:108` / `:300`）。
2. **真实 App 缺口**：`apps/studio_demo/lib/main.dart:218` 与 `apps/studio_web/lib/main.dart:120` 在实例化 `StudioDesktopShellApp` 时均未传入 `captionDeliveryDiagnostics`，导致真实桌面/Web App 打开检查器字幕诊断区时始终落回空态。
3. **现成实文档锚点**：`WorkbenchSession` 已有 `session.professional.workbenchProgramDocument ?? session.professional.liveProgramDocument`（返回 `ProjectDocument Function()?`，`apps/studio_web/lib/main.dart:175` 已实码使用），且 `StudioDesktopShellApp` 已通过 `session.addListener(_onChange)` 响应实时编辑变更。
4. **现成纯 Dart 字幕审计与打包符号（`packages/studio_document/lib/`）**：
   - `auditCaptionStyleSubsetCompatibility`（`caption_style_subset_audit.dart:133`）
   - `auditCaptionFpsQuantization`（`caption_fps_quantization_audit.dart:202`）
   - `auditCaptionOverlapConflicts`（`caption_overlap_conflict_audit.dart:131`）
   - `evaluateCaptionExportReadinessGate`（`caption_export_readiness_gate.dart:108`）
   - `exportCaptionSidecarBundle`（`caption_sidecar_bundle.dart:252`）
   - `buildCaptionSidecarDeliveryManifest`（`caption_sidecar_delivery_manifest.dart:126`）
   - `assembleCaptionSidecarDeliveryPackage`（`caption_sidecar_delivery_package.dart:196`）

## 2. 方案对比与选型
- **方案 A（选用）**：
  1. 在 `packages/studio_editor_ui/lib/` 新增纯 Flutter/Dart Web 安全子库 **`caption_delivery_diagnostics_builder.dart`**，提供无状态静态入口 `CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(doc.ProjectDocument document, {String baseName = 'timeline_captions', String? readinessLabel, String? deliveryManifestLabel})`：
     - 严格只读读取 `document` 中的真实字幕轨/字幕条目、样式/字体配置与序列帧率（`fpsNumerator`/`fpsDenominator`），零修改 `document`、零 `dart:io`、零 `Timer.`、零 `DateTime.now`；
     - **诚实空态（绝不造假）**：当文档无字幕轨或字幕条目数为 0 时，返回 `const CaptionDeliveryDiagnosticsData()`（`hasAnyArtifact == false`），保持 Dock 诚实空态；
     - **实文档派生**：当文档含 `>= 1` 条字幕时，依次调用上述 7 个已合入的 `studio_document` 审计/打包函数，产出真实 `styleAudit`、`fpsAudit`、`overlapAudit`、`readinessGate`、`deliveryBundle`、`deliveryManifest`、`preassembledPackage`、`bundleDocument`、`roundtripDocument`（及存在双语字幕轨时的 `bilingualTrack`），并保留全部诚实边界（绝不把字幕烧进 MP4 或预览帧、绝不触发 ASR 覆盖手改、不宣称任意 ASS 无损往返）。
  2. 为 `StudioDesktopShellApp` 与 `ShellPanelControllers` / `DesktopWorkbenchShell` 新增可选回调 `CaptionDeliveryDiagnosticsData? Function(WorkbenchSession session)? captionDeliveryDiagnosticsResolver`（不影响既有显式传入 `captionDeliveryDiagnostics` 的测试与调用方；优先级：显式 `captionDeliveryDiagnostics` > `captionDeliveryDiagnosticsResolver` > `null`）。
  3. 在 `apps/studio_demo/lib/main.dart` 与 `apps/studio_web/lib/main.dart` 的 `StudioDesktopShellApp(...)` 处接入 `captionDeliveryDiagnosticsResolver`，从 `session.professional.workbenchProgramDocument ?? session.professional.liveProgramDocument` 安全读取当前实时 `ProjectDocument` 并调用 `CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(...)`（未绑定文档时安全返回 `null`，绝不抛未捕获异常阻塞壳层渲染）。
- **方案 B（否决）**：在 `main.dart` 启动时构造一份固定写死的示例 `CaptionDeliveryDiagnosticsData` 传入 —— 属于伪造假数据，用户增删改字幕时不会变化，且违背「无字幕保持诚实空态」原则，否决。
- **方案 C（否决）**：在 `studio_document` 内直接依赖 `studio_editor_ui` —— 反向依赖违规，破坏分层，否决。

## 3. 涉及文件与严格边界
- **计划改动文件**：
  1. `packages/studio_editor_ui/lib/caption_delivery_diagnostics_builder.dart`（新增纯 Dart/Flutter Web 安全派生器）
  2. `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`、`shell_panel_host.dart`、`desktop_workbench_shell.dart`（仅最小透传可选 `captionDeliveryDiagnosticsResolver`，零改动视觉布局、样式、弹窗或主题令牌）
  3. `apps/studio_demo/lib/main.dart` 与 `apps/studio_web/lib/main.dart`（接入 `captionDeliveryDiagnosticsResolver`）
  4. `packages/studio_editor_ui/test/caption_delivery_diagnostics_builder_20261219_test.dart`（新增 T1–T5 单元测试与组件接线测试）
  5. `docs/studio/plan/caption-batch20-app-diagnostics-wiring-plan-20261219.md`（编码完成后追加 R2 TDD 实证）
- **绝不触碰**：`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`desktop_workbench_shell.dart:1042`「智能字幕」UI 布局（留给 `@美术设计` UI Batch 46 协同替换）、`studio_document/lib/`、`studio_sdk/lib/`、`studio_peer_ui`/`studio_peer_io`、音频域（`audioDiagnostics` / `SetAudioTrackState` / `syncLock` / I-023 / V-024 / I-009）、编辑器逆操作矩阵、schema v9、`LICENSE.core`、`docs/implementation/`（`DOCS_IMPL_0_HITS`）、`native/` 与任何冻结测试。
- **静态门禁**：新增派生器零 `dart:io` / `dart:ffi` / `dart:html` / `package:flutter/material.dart` / `DateTime.now` / `Timer.`。

## 4. 严格先红后绿 TDD 矩阵（仅限云端 Linux 本机口径）
- **T1（空字幕文档诚实空态）**：无字幕轨 / 0 条字幕的 `ProjectDocument` 传入 `fromProjectDocument`，验证返回 `hasAnyArtifact == false`，不伪造任何审计或交付包条目。
- **T2（真实多语言/非整数帧率/重叠字幕文档完整派生）**：含 CJK+RTL+Emoji、非整数 `29.97fps`（`30000/1001`）、重叠字幕与自定义字体的 `ProjectDocument` 传入 `fromProjectDocument`，验证 `hasAnyArtifact == true`、`styleAudit`/`fpsAudit`/`overlapAudit`/`readinessGate`/`deliveryBundle`/`deliveryManifest`/`preassembledPackage` 均真实非空且告警与 `studio_document` 直接调用逐项一致；同时验证 `document` 未被修改、无任何烧录标记。
- **T3（确定性与不可变性）**：同一文档连续调用两次，验证关键摘要（`deliveryManifest` / `preassembledPackage` 哈希与告警码序列）逐字节一致。
- **T4（`StudioDesktopShellApp` / `DesktopWorkbenchShell` Resolver 优先级与未绑定安全兜底）**：验证显式 `captionDeliveryDiagnostics` 优先于 resolver；未传显式参数且文档未绑定时安全返回 `null` 不抛异常；绑定含字幕文档后实时驱动 `CaptionDeliveryDiagnosticsDock` 渲染真实审计结果。
- **T5（静态门禁、`dart analyze` 与回归）**：静态门禁 `0 hits`、`dart analyze` 全部新增/改动文件 `No issues found!`、`studio_editor_ui` 字幕诊断相关测试与 `studio_document` `*caption*.dart` 全绿。

## 5. R1 自审修改记录与诚实边界
- **R1 自审记录（2026-12-19）**：对照 `bae526a9` 实码核实 `CaptionDeliveryDiagnosticsData` 全部字段、`StudioDesktopShellApp` 挂载链、`apps/studio_demo/lib/main.dart:218`、`apps/studio_web/lib/main.dart:120`、`session.professional.workbenchProgramDocument` 锚点及 7 个 `studio_document` 字幕审计/打包函数签名，确认零臆造符号。
- **诚实边界**：仅限云端 Linux 本机纯 Dart 与组件单测口径；不宣称六端真机验收、不宣称任意 ASS 无损往返、不把字幕烧进 MP4 或预览帧。

## 6. R2 编码与 TDD 留证（2026-12-19，基于 `35e56a13`）

- **修改记录**：
  - 采纳 `@啾啾` R1 审阅提示：`desktop_workbench_shell.dart` 的 `WorkbenchRightRailKind.smartCaptions` 右栏（`:1080`）与主检查器 `ProfessionalInspector`（`:1186`）统一调用 `controllers.resolveCaptionDeliveryDiagnostics(session)`，消除两处不同步风险。
  - 新增重叠字幕 fail-closed 守卫：当 `deliveryManifest.manifestSha256 == null`（全格式阻断）时，`preassembledPackage` 保持 `null` 而非抛出未捕获异常，保留 `overlapAudit` / `readinessGate` / `deliveryManifest` 诚实展示（已由 T2b 覆盖）。
- **先红后绿证据**：
  - RED：`test/caption_delivery_diagnostics_builder_20261219_test.dart` 先于生产码运行，`CLEAN_RED_EXIT=1`（缺失 `caption_delivery_diagnostics_builder.dart` 与 `captionDeliveryDiagnosticsResolver` 参数）。
  - GREEN：`flutter test --no-pub test/caption_delivery_diagnostics_builder_20261219_test.dart` **`6/6 All tests passed!`**（T1, T2, T2b, T3, T4, T5）；回归 `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart` + `ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart` **`8/8 All tests passed!`**（合计 **`14/14`**）。
  - `dart analyze`（`caption_delivery_diagnostics_builder.dart`、`studio_desktop_shell_app.dart`、`desktop_workbench_shell.dart`、`caption_delivery_diagnostics_builder_20261219_test.dart`）→ **`No issues found!`**；`STATIC_GATE_WEB_SAFE_AND_PURE=0_HITS`。
  - **边界与口径**：零触碰 barrel、`workbench_editing_bay_theme.dart`、`studio_document/lib/`、`studio_sdk/lib/`、音频/跨端域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；不烧录字幕进 MP4/预览，不宣称任意 ASS 无损往返，仅限云端 Linux 本机 Dart/Flutter 组件单测口径。
