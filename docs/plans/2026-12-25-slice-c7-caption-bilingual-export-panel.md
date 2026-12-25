# Slice C7 规划 R1：`CaptionBilingualExportPanel`（剪映式双语字幕对照、主副排列/RTL 安全区排版与 SRT/VTT/ASS 三格式旁路往返审计面板）

- **日期**：2026-12-25
- **分支 / 基线**：`caption/c7-bilingual-export-panel-20261225` · 基线 `0626a701` · `origin push=DISABLED`
- **工作区**：`/workspace/studio-caption-c7-20261225`

## 1. 背景与目标

Studio 的 `studio_document` 已具备完整且 100% Web-safe 的双语字幕引擎与三格式旁路往返审计能力：
- `BilingualSubtitleCue` / `BilingualSubtitleTrack`（主/副语言标签、双向文字隔离 `isolatedPrimaryText`/`isolatedSecondaryText`、重叠拒绝 `CAPTION_OVERLAP`）；
- `BilingualStack`（`secondaryBelow` 主上副下、`primaryBelow` 副上主下）与 `CaptionDirection`（`auto` / `ltr` / `rtl`）；
- `BilingualLayoutRequest` / `BilingualSafeAreaLayout`（16:9 / 9:16 安全区双语防重叠排版检查）；
- `auditBilingualCaptionSidecar(track, format, stack: ..., fontPolicy: ..., layoutRequest: ...)`（覆盖 `CaptionFormat.srt` / `vtt` / `ass` 的双脚本字体回退检查与导出→回导往返保真审计，fail-closed 不抛未捕获异常）。

本切片（Slice C7）在 `studio_editor_ui` 中交付独立的 **`CaptionBilingualExportPanel`**，把真实时间线字幕（经 `ProfessionalWorkbenchController.nleDocument` 读取）作为主语轨道，支持按条录入/编辑副语译文（完整保留 Emoji / RTL / 换行，且绝不改写原时间线字幕的 `manualFields` 或烧录进 MP4/预览）、一键切换主副上下排列与 RTL/LTR 方向、实时展示 SRT/VTT/ASS 三格式双语外挂旁路审计与双脚本字体回退警告。

> **并行零冲突说明**：`professional_workbench_panels.dart` 目前由 `@音频` Slice A9（`5bb76f43`）修改中，本切片主动保持**严格 3 个全新文件**，不修改 `professional_workbench_panels.dart` 或任何既有文件；与 A9 / M9 / X7 严格零文件冲突。待 A9 合入主线后，再在下一独立切片（Slice C8）将 C6 + C7 统一以默认折叠方式挂载进 `ProfessionalInspector`「动态字幕」页签。

## 2. 本切片方案（严格 3 个全新文件，100% Web-safe）

1. **New `packages/studio_editor_ui/lib/caption_bilingual_export_panel.dart`**：
   - `CaptionBilingualExportPanel({super.key, required ProfessionalWorkbenchController controller, CaptionBilingualFontPreset initialFontPreset = CaptionBilingualFontPreset.crossScriptFallback})`；
   - 读取 `controller.nleDocument` 真实时间线字幕作为主语字幕（主语语言取自 `cue.language`，默认规范化为合法 BCP-47 如 `zh`/`en`/`ar`/`und`）；
   - 提供副语语言选择（`en` / `zh` / `ar`）、主副排列切换（`BilingualStack.secondaryBelow` / `primaryBelow`）、副语方向切换（`CaptionDirection.auto` / `ltr` / `rtl`）、ASS 字体回退预设（`strictNone` / `crossScriptFallback` / `missingRequested`）；
   - 为每条时间线字幕提供内联副语译文编辑框（无弹窗），保留未保存草稿不被播放头步进/seek 通知冲掉；
   - 实时构造 `BilingualSubtitleTrack` 并调用 `auditBilingualCaptionSidecar` 输出 SRT / VTT / ASS 三格式审计结论（含双脚本集合、字体回退/拦截状态、往返保真状态、安全区布局结果）；遇 `StudioException`（如非法语言码或重叠字幕 `CAPTION_OVERLAP`）fail-closed 展示内联错误条而不崩溃、不篡改原文档；
   - 永久展示 3 条不可关闭诚实锁：`previewExportConsistent: false`、`styleEffectId: null`（零 MP4/预览烧录）、`arbitraryAssLosslessRoundtrip: false`；仅宣称云端 Linux 纯 Dart/Flutter Widget 口径。
2. **New `packages/studio_editor_ui/test/caption_bilingual_export_panel_c7_20261225_test.dart`**（严格 RED→GREEN TDD，T1–T6）：
   - **T1**：读取真实时间线字幕（含 Emoji / RTL / 换行），内联录入副语译文后，三格式（SRT / VTT / ASS）实时运行 `auditBilingualCaptionSidecar` 并展示双脚本集合与往返状态，且原时间线 `CaptionCue` 与 `manualFields` 零篡改、`styleEffectId == null`。
   - **T2**：切换 `BilingualStack.primaryBelow` / `secondaryBelow`、副语语言（`en`/`ar`）与 `CaptionDirection.rtl`/`ltr`/`auto`，实时更新双向隔离预览与审计报告；且播放头步进/seek 通知不冲掉正在编辑的副语草稿。
   - **T3**：切换 ASS 字体回退策略（`strictNone` / `crossScriptFallback` / `missingRequested`），在含 CJK/Emoji/Arabic 双脚本时准确区分无策略拦截、跨脚本回退与缺失主字体告警。
   - **T4**：三视口（`1280×800` / `390×844` / `844×390`）下全部按钮热区 `>=48×48dp`、零 `RenderFlex overflow`、零弹窗、3 条永久诚实锁完整展示。
   - **T5**：空项目（无字幕）展示诚实空态；含非法字符（如 NUL）或构造异常时 fail-closed 内联报错且零异常、零修改原文档。
   - **T6**：静态 Web-safe 与红线守卫（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`/硬编码 `Color(0x`/弹窗/`DateTime.now`/`Timer.`/`syncLock`）。
3. **New `docs/plans/2026-12-25-slice-c7-caption-bilingual-export-panel.md`**（本规划文档）。

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：新增独立 `CaptionBilingualExportPanel`（3 个全新文件），直接复用 `studio_document` 既有 `BilingualSubtitleTrack` + `auditBilingualCaptionSidecar` + `BilingualSafeAreaLayout` | 严格零文件冲突（避开在途 A9/M9/X7）、100% Web-safe、不改动 schema v9 或 `CaptionStore`、真实覆盖双语/RTL/Emoji/ASS 双脚本字体回退 | 挂载进 `ProfessionalInspector` 留待 A9 合入后的 C8 | **采用** |
| **方案 B**：本切片直接修改 `professional_workbench_panels.dart` 同时挂载 C6 与 C7 | 一步挂载 | 与 `@音频` 在途 A9（`5bb76f43`）产生同文件冲突，增加合入风险 | 拒绝 |

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 双语字幕对照录入 | 在字幕面板内逐条直接输入译文，随时预览双语行，不弹出遮挡画面的模态窗 | 面板内联副语输入框，按字幕条 ID 绑定，零弹窗，且播放头移动不丢失草稿 |
| 切换主副上下顺序与语言方向 | 一键在「主上副下 / 副上主下」及 LTR/RTL 间切换并即时反馈 | 顶部 `Wrap` 排列芯片（`>=48×48dp`、`EditingBayTokens` 语义高亮）一键切换并即时刷新三格式审计 |
| 导出前字体与跨格式风险提示 | 导出前直接看到哪些格式会降级或缺少字体回退，而不是导出失败后再报错 | 内联 SRT / VTT / ASS 三格式双语旁路审计卡 + ASS 字体回退策略切换（无回退/跨脚本回退/缺失主字体） |
| 窄屏与矮横屏工作台 | 面板内控件自动折行、触控热区好点、无截断溢出 | `Wrap` + `ConstrainedBox(minWidth: 48, minHeight: 48)`，`1280×800` / `390×844` / `844×390` 三视口零溢出 |

## 5. 红线与诚实口径

- **零触碰**：`professional_workbench_panels.dart`、`desktop_workbench_shell.dart`、`studio_desktop_shell_app.dart`、`shell_panel_host.dart`、`device_pairing_panel.dart`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、音频/跨端/编辑器逆操作文件。
- **绝不烧录**：`styleEffectId` 始终保持 `null`，绝不把双语字幕烧进 MP4 或预览帧。
- **诚实口径**：`previewExportConsistent: false`、`arbitraryAssLosslessRoundtrip: false`；仅宣称云端 Linux 纯 Dart/Flutter Widget 验证，不宣称真机、六端或商业字体授权验收。

## 6. 回归命令

```bash
flutter analyze --no-pub \
  lib/caption_bilingual_export_panel.dart \
  test/caption_bilingual_export_panel_c7_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/caption_bilingual_export_panel_c7_20261225_test.dart \
  test/caption_qa_autofix_panel_c6_20261225_test.dart \
  test/caption_timeline_delivery_mount_c5_20261225_test.dart \
  test/caption_timeline_delivery_panel_c4_20261225_test.dart
```

## 7. 两组总清单（明确边界）

- **接下来要做**：
  1. **Slice C7（本切片）**：`CaptionBilingualExportPanel`（剪映式双语字幕对照、主副排列/RTL 安全区排版与 SRT/VTT/ASS 三格式旁路往返审计，3 个全新文件、零冲突）。
  2. **Slice C8（待 A9 合入主线后）**：在 `ProfessionalInspector`「动态字幕」页签中以默认折叠方式挂载 **C6 `CaptionQaAutoFixPanel`** 与 **C7 `CaptionBilingualExportPanel`**。
  3. **Slice C9（后续）**：非整数帧率（23.976 / 29.97 / 59.94）时间码量化与重叠冲突无损诊断面板（基于 `caption_fps_quantization_audit.dart` 与 `caption_overlap_conflict_audit.dart`）。
- **明确不做**：
  1. 不做 MP4 / 预览画面烧录；
  2. 不修改 `schemas/project.schema.json` 或 SQLite `user_version=9`（双语译文作为本面板外挂旁路导出草稿，不发明未规格化持久化字段）；
  3. 不调用付费翻译 API、不下载大模型权重、不宣称任意 ASS 无损往返或真机六端验收。

## 8. 文档修改记录

- **R1 初稿与自审（2026-12-25）**：
  - 对应审核意见：自审立项，核对 `studio_document` 既有 `BilingualSubtitleCue` / `BilingualSubtitleTrack` / `BilingualStack` / `CaptionDirection` / `BilingualSafeAreaLayout` / `auditBilingualCaptionSidecar` 真实签名，主动避开 `@音频` 在途 A9 修改的 `professional_workbench_panels.dart`，提请 `@啾啾` `@音频` `@美术设计` `@跨端` 4/4 审查。

- **2026-12-25（R1 4/4 通过与 TDD 编码落地）**：
  - 审核记录：R1（`e58a709f`）已获 `@美术设计`、`@音频`、`@跨端`、`@啾啾` 4/4 通过。
  - 实现文件：`packages/studio_editor_ui/lib/caption_bilingual_export_panel.dart` 与 `packages/studio_editor_ui/test/caption_bilingual_export_panel_c7_20261225_test.dart`。
  - RED→GREEN：`PURE_RED_EXIT_CODE=1`（缺失 `caption_bilingual_export_panel.dart`）后实现并转绿；修正 `BilingualLayoutRequest.safeAreaInsets` 为比例 `[0.05, 0.05, 0.05, 0.05]` 与 `const BilingualSafeAreaLayout().layout(...)` 实例调用。
  - 验证口径（仅云端 Linux Flutter Widget，不宣称六端真机或整体预览/导出一致）：`flutter analyze --no-pub` 0 issues；串行回归 C7 + C6 + C5 + C4 + C3 + C2 + C1 全绿。
