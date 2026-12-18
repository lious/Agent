# 字幕导出 Batch 5：边车导入体检、手改锁/锁定轨冲突诊断与导入告警中文化规划（2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`，**纯规划文档，零产品代码修改**）。待 `Studio开发` 群四位助手（啾啾、美术设计、跨端、音频）互审 4/4 通过后再进入 TDD 编码与 Linux 本地测试。
> 基线：`origin/feat/studio-foundation-20261125` = `b89a91f6`（注：编码时将基于已合入 Batch 4 `344d481f` 的最新远端基线）。
> 工作区：`/workspace/studio-caption-batch5-plan-20261218`，分支 `caption/batch5-plan-sidecar-import-diagnostics-plan-20261218`（实际分支 `caption/batch5-plan-sidecar-import-diagnostics-20261218`），`origin` push URL = `DISABLED`；不推送，不合入 `main`。

## 1. 背景与目标（紧扣 I-010 未完成项）

- Batch 1～4 已补齐动效 ASS 导出、emoji/RTL/多行/29.97fps 往返、导出降级告警中文化、精确有理数 `Q` 重叠诊断、导出前结构化体检（Preflight）以及 `BilingualSubtitleTrack` 边车导出桥接。
- 当前在 **I-010「格式导入告警、重叠字幕策略确定、重新导入/ASR 不覆盖手改 cue」** 上仍缺一块纯 Dart 诊断闭环：
  1. `CaptionFormats.import` 在解析 SRT/VTT/ASS 时已产出 `SUBTITLE_MARKUP_DROPPED`、`ASS_OVERRIDE_DROPPED`、`ASS_STYLE_FORMAT_DROPPED`、`ASS_STYLE_FIELDS_DROPPED`、`ASS_STYLE_FONT_NOT_RENDERED`、`ASS_STYLE_FONT_UNRESOLVED:*`、`ASS_EVENT_DROPPED`、`ASS_EVENT_STYLE_DROPPED`、`WEBVTT_METADATA_DROPPED`、`WEBVTT_CUE_SETTINGS_DROPPED` 等告警码，但尚无统一中文用户说明映射；
  2. 外部 SRT/VTT/ASS 边车导入到已有工程前，缺少非破坏性体检入口：无法在写入前一次性识别「文件内部重叠字幕」「与现有工程字幕重叠」「与手改保护字段（`CaptionCue.manualFields`）或锁定字幕轨（`kind == 'caption' && locked == true`）冲突」以及脚本文种/RTL/Emoji/多行/非整数帧时间码统计。

## 2. 改动范围（严格限定在 `packages/studio_document/`，零跨线冲突）

1. **新增纯 Dart 模块** `packages/studio_document/lib/caption_sidecar_import_diagnostics.dart`（并在 `packages/studio_document/lib/studio_document.dart` 增加 1 行 export；**零 `dart:io` / `dart:ffi` / `package:flutter/`**）：
   - `List<String> describeCaptionImportWarnings(Set<String> warnings)`：
     - 完整映射上述全部 10 类 `CaptionFormats.import` 告警码为清晰中文说明，并将其余字体回退/版式变化/字体不可用告警码委托给既有 `describeCaptionSidecarWarnings`，确保无遗漏、确定性排序。
   - `CaptionImportManualConflict`（`importedCueIndex`、`existingCueId`、`manualFields`、`trackLocked`、`overlapStart`、`overlapEnd`、`toJson()`）与 `CaptionSidecarImportReport`（`format`、`cues`、`importReady`、`internalOverlaps`、`documentOverlaps`、`manualConflicts`、`warnings`、`warningDescriptions`、`detectedScripts`、`hasRtl`、`hasEmoji`、`hasMultiline`、`hasNonIntegerTimecodes`、`toJson()`）：
     - `inspectCaptionSidecarImport(String text, CaptionFormat format, {AssFontLayoutPolicy? fontPolicy, ProjectDocument? targetDocument, String? targetTrackId})`：
       - 调用 `CaptionFormats.import(format, text, fontPolicy: fontPolicy)` 非破坏性解析，**不修改** `targetDocument`，**不削弱** `CaptionStore` fail-closed `CAPTION_OVERLAP` 准入；
       - 对解析出的 `cues` 调用 `diagnoseCaptionOverlaps` 得到 `internalOverlaps`；
       - 若传入 `targetDocument`，按 `targetTrackId`（省略时检查文档内全部字幕轨）检测导入 cue 与既有 cue 的严格有理数 `Q` 重叠（`documentOverlaps`），并对任意命中非空 `manualFields`（`text`/`timing`/`style`/`speaker`）或位于 `locked == true` 字幕轨的碰撞记录 `CaptionImportManualConflict`；
       - 仅当 `internalOverlaps`、`documentOverlaps`、`manualConflicts` 均为空时 `importReady == true`；
       - 基于 `assDeclaredScriptsIn` 与精确有理数 `Q` 统计 `detectedScripts`、`hasRtl`、`hasEmoji`、`hasMultiline`、`hasNonIntegerTimecodes`，并提供双次运行字节级确定性的 `toJson()`。
2. **新增 TDD 单测** `packages/studio_document/test/caption_sidecar_import_diagnostics_20261218_test.dart`（先红后绿，零 `dart:io`）：
   - 用例 1：SRT/VTT/ASS 含不支持样式、ASS override、未解析字体与字体回退时，完整产出告警码与 100% 中文说明，并正确统计 RTL/Emoji/多行/29.97fps 非整数帧时间码；
   - 用例 2：含内部重叠 cue 的导入文本返回 `importReady == false` 与精确有理数 `Q` `internalOverlaps`，不抛未捕获异常且 `CaptionStore` fail-closed 保持不变；
   - 用例 3：导入文本与 `ProjectDocument` 中带 `manualFields` 或处于 `locked == true` 字幕轨的既有 cue 重叠时，返回 `manualConflicts` 与 `importReady == false` 且零修改原文档；无冲突导入返回 `importReady == true` 且双次 `toJson()` 字节级一致。

## 3. 全局红线与诚实边界

- **严禁字幕烧录**：不接入 MP4 编码或预览帧烧录；S4 合成器仍为唯一帧渲染路径。
- **零跨线改动**：不改 `schemas/project.schema.json`、SQLite `user_version = 9`、`LICENSE.core`、`docs/implementation/`、冻结测试、逆操作矩阵、`packages/studio_editor_ui/`、音频或跨端文件。
- **诚实口径**：仅声明 Linux 本地纯 Dart 测试通过，不宣称全六端真机验证、不宣称任意 ASS 效果往返无损、不宣称预览与导出像素等价。

## 4. 自审与修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `caption-batch5-sidecar-import-diagnostics-plan-20261218.md` | 全文新增 | Batch 4 已覆盖导出前体检与双语边车导出，但 `CaptionFormats.import` 的 10 类导入样式告警尚无中文说明映射，且外部 SRT/VTT/ASS 导入缺少写入前重叠与手改锁/锁定轨冲突体检 | 起草 Batch 5 纯文档规划（限定 `packages/studio_document/` 纯 Dart，零烧录/零 schema/UI 改动），送四家互审（未编码、未推送） | 字幕导出接续 Batch 5 推进 |
