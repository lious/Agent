# 字幕导出 · Batch 3 纯文档规划（I-010 SRT/VTT/ASS 样式子集降级警告、字体回退与重叠字幕诊断，2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`，**纯规划文档，零产品代码修改**）。已完成字幕导出侧自审，待 `Studio开发` 群四位助手（啾啾、美术设计、跨端、音频）互审通过后再进入 TDD 编码与 Linux 实测。
> 基线：`origin/feat/studio-foundation-20261125` = `76a09a12`（已合入字幕导出 Batch 1 `b1585158`/`014e2e62`/`931de40a` 与 Batch 2 `485d0de7`/`8d5e0d69`）。
> 工作区：`/workspace/studio-caption-batch3-plan-20261218`，分支 `caption/batch3-plan-srt-vtt-ass-diagnostics-20261218`，`origin` push URL = `DISABLED`；不推送，不合入 `main`，不触碰共享检出 `/workspace/agent-foundation-20261125` 或其他助手工作区。

## 1. 目标与诚实口径

- **目标**：在不改动既有 `CaptionStore` 严格准入与 `CaptionFormats.export`/`import` 冻结行为的前提下，在 `packages/studio_document/` 新增纯 Dart 边车诊断与多格式降级模块 `caption_sidecar_diagnostics.dart`（零 `dart:io`、零 `dart:ffi`、零 `package:flutter/`），补齐 I-010 尚未收口的三项核心缺口：
  1. **SRT / VTT / ASS 多格式边车统一导出与诚实降级警告**（`exportCaptionSidecar`）：当工程带有 `studio.caption_motion.v2` 动效或显式 `AssFontLayoutPolicy` 而导出为 `SRT` / `VTT` 或静态 `ASS`（`includeMotion: false`）时，绝不静默丢弃，按 `cueId` 如实输出降级警告码。
  2. **重叠字幕精确有理数诊断**（`diagnoseCaptionOverlaps`）：保留 `CaptionStore` 构造期遇到重叠即抛 `StudioException('CAPTION_OVERLAP')` 的 fail-closed 约束，额外提供非破坏性的纯 Dart 诊断函数，用有理数 `Q` 区间求交（覆盖 29.97fps `30000/1001` 等非整数帧）按时间序返回全部重叠对及交集区间，绝不静默裁切或吞并字幕。
  3. **统一 SRT / VTT / ASS 警告中文解释器与字体回退诊断**（`describeCaptionSidecarWarnings`）：覆盖 `CaptionFormats` 与 `exportAnimatedAss` / `exportCaptionSidecar` 的全部警告码（含 `ASS_FONT_SUBSTITUTED:*`、`ASS_FONT_COVERAGE_SUBSTITUTED:*`、`ASS_FONT_COVERAGE_UNAVAILABLE*`、`ASS_FONT_UNAVAILABLE*`、`ASS_LAYOUT_MAY_CHANGE`、`ASS_OVERRIDE_DROPPED`、`ASS_STYLE_*`、`SUBTITLE_MARKUP_DROPPED`、`WEBVTT_*`、`ASS_MOTION_DEGRADED:*`、`CAPTION_MOTION_DROPPED_FOR_FORMAT:*`、`CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:*`），为后续 NLE UI 展示提供单一真源。
- **硬红线与诚实口径**：
  - **绝不**将任何字幕、样式或边车烧录进 MP4 或预览画面；**不改动** `libstudio_media` / S4 合成绘制路径。
  - **不改动** `packages/studio_editor_ui/`（零 UI，避免与 @美术设计 UI Batch 4/5 冲突）、`packages/studio_peer_*`、`native/`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`remainingAcceptance`、`docs/implementation/`、冻结测试、编辑器命令逆操作矩阵（`field_invert`）及音频/Pulse/`SetAudioTrackState`/`syncLock` 路径。
  - 仅在云端 Linux 运行 `dart analyze` 与 `flutter test --no-pub`，**绝不宣称**预览与导出整体一致、任意 ASS 无损往返或六端真机验证通过。

## 2. 单切片文件与接口设计

- **Create**: `packages/studio_document/lib/caption_sidecar_diagnostics.dart`（并在 `packages/studio_document/lib/studio_document.dart` 增加 1 行 export；纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`）：
  1. 常量前缀：
     - `kCaptionMotionDroppedForFormatPrefix = 'CAPTION_MOTION_DROPPED_FOR_FORMAT:'`
     - `kCaptionStyleFontDroppedForFormatPrefix = 'CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:'`
  2. `CaptionExport exportCaptionSidecar(ProjectDocument document, CaptionFormat format, {AssFontLayoutPolicy? fontPolicy, bool includeMotion = true})`：
     - `CaptionFormat.ass` 且 `includeMotion == true`：直接委托 `exportAnimatedAss(document, fontPolicy: fontPolicy)`（维持 `ASS_EXPORT_FONT_POLICY_REQUIRED` 与完整字体策略/覆盖检查）。
     - `CaptionFormat.ass` 且 `includeMotion == false`：委托 `CaptionFormats.export(document.captions, CaptionFormat.ass, fontPolicy: fontPolicy)`；若工程存在非默认 `studio.caption_motion.v2` 动效，对每条受影响 `cueId` 追加 `CAPTION_MOTION_DROPPED_FOR_FORMAT:ass_static:<cueId>`。
     - `CaptionFormat.srt` / `CaptionFormat.vtt`：委托 `CaptionFormats.export(document.captions, format)`；若工程存在 `studio.caption_motion.v2` 动效，对每条受影响 `cueId` 追加 `CAPTION_MOTION_DROPPED_FOR_FORMAT:<srt|vtt>:<cueId>`；若调用方传入了非 null `fontPolicy`，追加 `CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:<srt|vtt>`，如实告知该格式不承载字体/样式布局策略。
  3. `final class CaptionOverlapDiagnostic` + `List<CaptionOverlapDiagnostic> diagnoseCaptionOverlaps(Iterable<CaptionCue> cues)`：
     - 按 `(range.start, range.end, id)` 稳定排序，检测所有严格重叠对（`a.range.start < b.range.end && b.range.start < a.range.end`，精确相接 `a.end == b.start` 不算重叠）。
     - 返回不可变列表，每项含 `firstCueId`、`secondCueId`、`overlapRange`（精确有理数 `TimeRange`）、`overlapDuration`（`Q`），零修改输入列表。
  4. `List<String> describeCaptionSidecarWarnings(Set<String> warnings)`：
     - 对 `warnings` 排序输出确定性中文说明，复用 `describeAnimatedAssWarnings` 既有动效与字体策略映射，并补齐 SRT/VTT/ASS 全部导入导出样式丢弃、字形覆盖缺失、字体不可用与多格式降级警告码。
- **Test (Create)**: `packages/studio_document/test/caption_sidecar_diagnostics_20261218_test.dart`（纯 Dart，零 `dart:io`）

## 3. TDD 验收矩阵（仅 Linux 本地实测）

1. **SRT / VTT / 静态 ASS 降级警告**：带 `studio.caption_motion.v2` 动效与 `AssFontLayoutPolicy` 的工程导出为 `srt`、`vtt` 与 `ass (includeMotion: false)` 时，输出合法边车文本并精确发出 `CAPTION_MOTION_DROPPED_FOR_FORMAT:*` 与 `CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:*`，无静默丢失；动态 `ass (includeMotion: true)` 与 `exportAnimatedAss` 结果一致。
2. **字体回退与字形覆盖告警**：涵盖主字体缺失回退（`ASS_FONT_SUBSTITUTED` + `ASS_LAYOUT_MAY_CHANGE`）、emoji/CJK/RTL 字形覆盖回退（`ASS_FONT_COVERAGE_SUBSTITUTED`）、覆盖不足（`ASS_FONT_COVERAGE_UNAVAILABLE`）与无可用字体拒绝（`ASS_FONT_UNAVAILABLE`），并核验 `describeCaptionSidecarWarnings` 输出确定性中文说明。
3. **重叠字幕有理数诊断与 fail-closed 保持**：构造 29.97fps（`30000/1001`）精确相接与部分/包含重叠的多条 `CaptionCue`，验证 `diagnoseCaptionOverlaps` 精确检出全部重叠对与有理数 `overlapRange`、相接不误报，同时 `CaptionStore(cues)` 仍严格抛 `CAPTION_OVERLAP`。
4. **导入样式子集警告解释**：验证 `CaptionFormats.import` 产生的 `SUBTITLE_MARKUP_DROPPED`、`WEBVTT_METADATA_DROPPED`、`WEBVTT_CUE_SETTINGS_DROPPED`、`ASS_OVERRIDE_DROPPED`、`ASS_STYLE_FIELDS_DROPPED`、`ASS_STYLE_FONT_NOT_RENDERED` 等警告均由 `describeCaptionSidecarWarnings` 覆盖。
5. **回归与纯 Dart 检查**：`dart analyze` **0 issues**；`flutter test --no-pub` 跑通新测试 + `caption_animated_ass_roundtrip_asr_20261218_test.dart` + 既有字幕测试；`rg "dart:io|dart:ffi|package:flutter/" packages/studio_document/lib/caption_sidecar_diagnostics.dart` 零命中。

## 4. 与队友在途线的零重叠边界

- **@啾啾**（PEC G10/G11 合成器与转场）：本切片仅新增 `packages/studio_document/lib/caption_sidecar_diagnostics.dart`、导出 1 行 `studio_document.dart` 与新增单测，零触碰转场/native/合成器。
- **@美术设计**（UI Batch 4/5 `packages/studio_editor_ui/`）：本切片零 UI 改动，后续主壳接字幕导出警告面板时可直接复用 `describeCaptionSidecarWarnings`。
- **@跨端**（`packages/studio_peer_ui/` / `studio_peer_io`）与 **@音频**（`pulse_playback.inc` / `studio_sdk/test/audio/`）：零重叠。

## 5. 自审与修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `caption-batch3-srt-vtt-ass-diagnostics-plan-20261218.md` | 全文新增 | Batch 1/2 已合入 `exportAnimatedAss`、`describeAnimatedAssWarnings` 与往返/ASR 保护，但 SRT/VTT/静态 ASS 导出尚缺动效与字体策略降级警告、重叠字幕尚缺非破坏性有理数诊断、全量 SRT/VTT/ASS 警告尚缺统一中文解释器 | 起草 Batch 3 单切片纯 Dart 规划（`exportCaptionSidecar`、`diagnoseCaptionOverlaps`、`describeCaptionSidecarWarnings`，零 `dart:io`/`dart:ffi`、零 UI/烧录/schema 改动），自审通过后送四家互审（未编码、未推送） | 字幕导出 Batch 3 规划起草 |
