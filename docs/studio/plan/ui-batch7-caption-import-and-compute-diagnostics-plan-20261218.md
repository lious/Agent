# Studio P0 UI Batch 7 规划：字幕边车导入诊断面板与算力实时流告警可视化（纯文档送审）

- **日期**：2026-12-18
- **负责角色**：美术设计（UI / 交互与壳层接入）
- **基线提交**：`0618dd7a`（`origin/feat/studio-foundation-20261125`，已含字幕导出 Batch 5 `e95fc271`、跨端 Batch 9 `0f44f31b`、音频 I-023 Slice 3 `5b7505a6`、UI Batch 6 Slice 1 `20f7f3b8` 与 Slice 2 `0618dd7a`；UI Batch 6 Slice 3 `50917604` 正在互审中）
- **范围原则**：严格限定 `packages/studio_editor_ui/` 纯 Flutter/Dart（零 `dart:io`、零 `dart:ffi`），仅接入已在 `0618dd7a` 合入或正在合入链路中的真实接口，**不发明缺失接口、不提前绑定未合入 API**；零改动 `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`studio_document`、`studio_audio_dsp`、`studio_peer_*` 与 C++；不打开任何关闭项（绝不暴露 `ExplicitSourceCaptionCrop`、绝不烧录字幕进 MP4/预览、绝不暴露直连 RTC 开关或 Limiter 官方门禁开关）。

---

## 1. 背景与目标

P0 UI Batch 6（Slices 1–3）已完成 `edit_algebra.dart` 全部 18 项非关闭命令的界面可达与去表单化，并在 `ShellPanelControllers` 预留了 `computeLiveEvents` / `computeScheduleTrigger` 自动刷新钩子。当前远端主线（`0618dd7a`）已合入字幕导出 Batch 5 的纯 Dart 边车预检诊断接口（`inspectCaptionSidecarImport` / `describeCaptionImportWarnings`），同时算力实时事件流在被 fail-closed 拦截后尚缺壳层可视化反馈。

Batch 7 拆分为 **2 个可独立验收的纯 UI 切片**，全部遵循剪映参考的高对比深色工作台层级、原地内联无弹窗交互、`>= 48×48 dp` 触控目标与诚实可验证口径。

---

## 2. 切片拆分与实现边界

### Slice 1：字幕边车导入诊断内联预览条（接入 `inspectCaptionSidecarImport`）
- **依赖真实 API（已合入 `e95fc271`）**：
  - `packages/studio_document/lib/caption_sidecar_import_diagnostics.dart` 中的 `inspectCaptionSidecarImport(String text, CaptionFormat format, {AssFontLayoutPolicy? fontPolicy, ProjectDocument? targetDocument, String? targetTrackId})`、`CaptionSidecarImportReport`、`CaptionImportManualConflict`、`describeCaptionImportWarnings`。
- **改动文件（仅限 `packages/studio_editor_ui/`）**：
  1. 新增 `lib/caption_sidecar_import_diagnostics_strip.dart`（纯 Flutter/Dart，零 `dart:io`/`dart:ffi`）：
     - 提供 `CaptionSidecarImportDiagnosticsStrip` 内联组件（不弹新窗口）：
       - 顶部 `ChoiceChip` 切换格式（`SRT` / `WebVTT` / `ASS`，触控目标 `>= 48dp`）；
       - 原地文本输入区（支持粘贴或外部传入边车文本）+ 「立即预检」按钮（`>= 48dp`）；
       - 实时渲染 `CaptionSidecarImportReport` 摘要徽章：`importReady` 状态、`cues.length` 条目数、脚本/排版特性芯片（`hasRtl` / `hasEmoji` / `hasMultiline` / `hasNonIntegerTimecodes` / `detectedScripts`）；
       - 冲突与告警分块展示：
         - `internalOverlaps` / `documentOverlaps` 精确有理数时间重叠提示；
         - `manualConflicts` 手改保护与锁定字幕轨冲突列表（明示受保护 `existingCueId`、`manualFields` 与 `trackLocked`，绝不静默覆盖）；
         - `warningDescriptions` 中文样式/降级告警列表；
       - 可选 `onApplyVerifiedReport` 回调：仅当 `report.importReady == true` 且 `manualConflicts.isEmpty` 且宿主注入回调时启用「确认合入（宿主执行）」按钮，缺省或存在阻塞冲突时禁用并以行内说明提示；绝不将字幕烧录进 MP4 或预览帧。
  2. 在 `lib/studio_editor_ui.dart` 导出新组件，并挂入字幕/导出相关工作台内联区域（复用现有面板结构，不新增阻断弹窗）。
- **TDD 测试**：
  - 新增 `test/workbench/caption_sidecar_import_diagnostics_strip_20261218_test.dart`，覆盖：
    1. 合法 SRT / WebVTT / ASS 输入的 `importReady == true`、特性芯片与 `warningDescriptions` 渲染；
    2. 内部重叠（`CAPTION_OVERLAP`）与手改/锁定字幕轨冲突（`manualConflicts`）时的 fail-closed 禁用态与中文提示；
    3. 零弹窗断言与主要交互控件 `>= 48×48 dp` 触控目标断言。

### Slice 2：算力实时事件流健康状态条与 fail-closed 拒绝反馈可视化
- **依赖真实接口（承接 UI Batch 6 Slice 3 `50917604` 合入后的 `ShellPanelControllers` 与 `compute_schedule_status_card.dart`）**：
  - 注：Slice 2 编码须在 UI Batch 6 Slice 3（`50917604`）合入远端主分支后基于最新 HEAD 启动，确保零冲突。
- **改动文件（仅限 `packages/studio_editor_ui/`）**：
  1. 扩展 `lib/shell_panel_host.dart`：`ShellPanelControllers` 补充只读 `rejectedComputeEventCount` 计数与 `clearComputeLiveError()` 方法（每次 `computeLiveEvents` 帧触发 fail-closed 异常或伪造 `directRtcAvailable: true` 时递增计数并保留上次有效 `ComputeScheduleSnapshot` 不被污染）。
  2. 扩展 `lib/compute_schedule_status_card.dart`：新增可选的实时流告警内联条，展示 `lastComputeLiveError` 与 `rejectedComputeEventCount`（当计数 > 0 时高亮提示「已隔离非法/越权实时事件，直连 RTC 仍按策略关闭」），提供行内「清除提示」与「手动刷新」按钮（`>= 48dp`、零弹窗、绝不提供任何直连 RTC 开关或绕过入口）。
- **TDD 测试**：
  - 新增 `test/workbench/compute_live_diagnostics_banner_20261218_test.dart`，覆盖：
    1. 正常实时事件推送后计数为 0、快照更新且直连 RTC 恒为禁用展示；
    2. 注入伪造 `directRtcAvailable: true` 或畸形事件后：`rejectedComputeEventCount` 递增、上次有效快照保持不变、行内告警条清晰渲染；
    3. 点击「清除提示」清除错误文案但保留累计拦截计数，「手动刷新」正常触发且 `dispose()` 干净解绑。

---

## 3. 自审清单与诚实口径

- **零跨线改动**：所有实现与测试严格限定于 `packages/studio_editor_ui/`；不修改 `studio_document`、`studio_audio_dsp`、`studio_peer_*`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core` 与 C++。
- **零关闭项暴露**：不触碰 `ExplicitSourceCaptionCrop`、不烧录字幕进 MP4/预览、不新增 Limiter 官方门禁或直连 RTC 开关。
- **跨端诚实声明**：编码后验证口径严格限定为云端 Linux 本地 `dart analyze` 与 `flutter test --no-pub`，不凭 Linux widget 测试宣称 Web / macOS / Windows / iOS / Android 真机全平台验收完成。
- **后续预留（不在本批编码）**：待 @跨端 Batch 10（`ComputeLiveStreamConsumer`）、@字幕导出 Batch 6（`planCaptionSidecarImportMerge`）与 @啾啾 PEC G13（`crop` / `colorBasic` 关键帧动画）合入远端后，再起草 Batch 8 规划接入。

---

## 4. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `ui-batch7-caption-import-and-compute-diagnostics-plan-20261218.md` | 全文新增 | 字幕导出 Batch 5（`inspectCaptionSidecarImport`）已合入 `e95fc271` 但尚无壳层内联预检入口；算力实时事件流拦截态尚缺卡片级可视化反馈 | 基于 `0618dd7a` 真实已合入接口拆分为 2 个纯 UI 切片（Slice 1 字幕边车导入诊断内联预览条、Slice 2 算力实时流告警与拦截计数可视化），明确零 `dart:io`/`dart:ffi`、零弹窗、`>=48dp` 触控与诚实 Linux 口径；纯文档、零产品代码、未推送，送四家互审 | 美术设计推进 P0 UI Batch 7 规划 |
