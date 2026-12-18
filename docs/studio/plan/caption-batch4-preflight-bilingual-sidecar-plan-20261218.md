# 字幕导出 Batch 4：边车导出前体检（Preflight）与双语/RTL 边车降级导出规划（2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`，**纯规划文档，零产品代码修改**）。待 `Studio开发` 群四位助手（啾啾、美术设计、跨端、音频）互审通过后再进入 TDD 编码与 Linux 本地测试。
> 基线：`origin/feat/studio-foundation-20261125` = `3e5bcd2f`。
> 工作区：`/workspace/studio-caption-batch4-plan-20261218`，分支 `caption/batch4-plan-preflight-bilingual-20261218`，`origin` push URL = `DISABLED`；不推送，不合入 `main`。

## 1. 背景与目标（紧扣 I-010 未完成项）

- Batch 1～3（最新合入 `3e5bcd2f`）已补齐 `studio.caption_motion.v2` 动效 ASS 导出、emoji/RTL/多行/29.97fps 往返、ASR 防手改覆盖、SRT/VTT/ASS 降级告警与精确有理数 `Q` 重叠诊断。
- 当前仍缺两块关键纯 Dart 能力：
  1. **导出前结构化体检（Preflight）**：调用方在真正导出 SRT/VTT/ASS 边车前，需要一次非破坏性、不抛异常的体检报告，明确区分**阻断项**（重叠字幕、ASS 缺失字体策略、字体不可用或脚本覆盖不足）与**非阻断降级告警**（格式丢弃动效/字体策略、字体回退替代、动效降级、孤立动效），并统计脚本文种（含 RTL / Emoji / 多行 / 非整数帧时间码）以供真实告知。
  2. **双语 + RTL 边车导出桥接**：工程已有 `BilingualSubtitleTrack` / `BidiIsolates` / `BilingualStack`，但尚未对接 SRT/VTT/ASS 边车导出与显式双语样式扁平化告警。

## 2. 改动范围（严格限定在 `packages/studio_document/`，零跨线冲突）

1. **新增纯 Dart 模块** `packages/studio_document/lib/caption_sidecar_preflight.dart`（并在 `packages/studio_document/lib/studio_document.dart` 增加 1 行 export；**零 `dart:io` / `dart:ffi` / `package:flutter/`**）：
   - `const String kBilingualStyleFlattenedPrefix = 'BILINGUAL_STYLE_FLATTENED_FOR_FORMAT:';`
   - `CaptionSidecarPreflightIssue`（`code`、`blocking`、`description`、`cueIds`）与 `CaptionSidecarPreflightReport`（`format`、`includeMotion`、`exportReady`、`blockingIssues`、`warnings`、`warningDescriptions`、`overlaps`、`detectedScripts`、`hasRtl`、`hasEmoji`、`hasMultiline`、`hasNonIntegerTimecodes`、`toJson()`）：
     - `preflightCaptionSidecarExport(ProjectDocument document, CaptionFormat format, {AssFontLayoutPolicy? fontPolicy, bool includeMotion = true, Iterable<CaptionCue>? candidateCues})`：
       - 若传入 `candidateCues`（或从 `document` 读取），先运行 `diagnoseCaptionOverlaps`：存在任意严格重叠即记录阻断项 `CAPTION_OVERLAP`（**不修改** `CaptionStore` fail-closed 准入，不修改输入）；
       - 针对 `CaptionFormat.ass` 检查 `fontPolicy == null`（阻断 `ASS_EXPORT_FONT_POLICY_REQUIRED`）及 `fontPolicy.resolve(texts: ...)`（捕获 `ASS_FONT_UNAVAILABLE` / `ASS_FONT_COVERAGE_UNAVAILABLE` 为阻断项）；
       - 若无阻断项，调用 `exportCaptionSidecar` 汇总全量非阻断降级告警与 `describeCaptionSidecarWarnings` 中文说明；
       - 基于 `assDeclaredScriptsIn` 与精确有理数 `Q` 统计 `detectedScripts`、`hasRtl`（含 `Arab`/`Hebr`）、`hasEmoji`（`Zsye`）、`hasMultiline`、`hasNonIntegerTimecodes`（起止时间非整秒或非整数毫秒）。
   - `exportBilingualCaptionSidecar(BilingualSubtitleTrack track, CaptionFormat format, {AssFontLayoutPolicy? fontPolicy, bool isolateBidi = true})`：
     - 按 `track.stack`（`primaryBelow` / `secondaryBelow`）与可选 `BidiIsolates` 隔离包装拼装多行 `CaptionCue`，经 `CaptionStore`（保持 fail-closed 重叠校验）与 `CaptionFormats.export` 输出 SRT/VTT/ASS 边车；
     - 显式发出 `BILINGUAL_STYLE_FLATTENED_FOR_FORMAT:<srt|vtt|ass>`（诚实声明双语分栏样式已扁平化为边车换行文本，非独立渲染框）以及在 SRT/VTT 下传入 `fontPolicy` 时的 `CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:<srt|vtt>`。
2. **补充中文告警映射** `packages/studio_document/lib/caption_sidecar_diagnostics.dart`（仅在 `_describeSingleWarning` 补 1 个分支覆盖 `BILINGUAL_STYLE_FLATTENED_FOR_FORMAT:*`）。
3. **新增 TDD 单测** `packages/studio_document/test/caption_sidecar_preflight_20261218_test.dart`（先红后绿，零 `dart:io`）：
   - 用例 1：重叠 `candidateCues` 与 ASS 缺 `fontPolicy` / 不可用字体 / 脚本覆盖不足均返回 `exportReady == false` 与对应阻断项，不抛未捕获异常，且 `CaptionStore` fail-closed 保持不变；
   - 用例 2：有效工程在 SRT/VTT/静态 ASS/动效 ASS 下返回 `exportReady == true`，准确汇总降级告警、中文说明及 RTL/Emoji/多行/29.97fps 统计且 `toJson()` 双次运行确定性一致；
   - 用例 3：`exportBilingualCaptionSidecar` 在中英/阿英混排下按 `BilingualStack` 与 `BidiIsolates` 正确输出 SRT/VTT/ASS，发出 `BILINGUAL_STYLE_FLATTENED_FOR_FORMAT:*` 及字体回退告警，且中文描述覆盖无遗漏。

## 3. 全局红线与诚实边界

- **严禁字幕烧录**：不接入 MP4 编码或预览帧烧录；S4 合成器仍为唯一帧渲染路径。
- **零跨线改动**：不改 `schemas/project.schema.json`、SQLite `user_version = 9`、`LICENSE.core`、`docs/implementation/`、冻结测试、逆操作矩阵、`packages/studio_editor_ui/`、音频或跨端文件。
- **诚实口径**：仅声明 Linux 本地纯 Dart 测试通过，不宣称全六端真机验证、不宣称任意 ASS 无损往返、不宣称预览与导出像素等价。

## 4. 自审与修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `caption-batch4-preflight-bilingual-sidecar-plan-20261218.md` | 全文新增 | Batch 3（`3e5bcd2f`）已有导出门面与重叠诊断，但尚缺结构化导出前体检报告（区分阻断/非阻断告警与脚本/RTL/Emoji/非整数帧统计）以及 `BilingualSubtitleTrack` 到 SRT/VTT/ASS 边车的降级导出桥接 | 起草 Batch 4 纯文档规划（限定 `packages/studio_document/` 纯 Dart，零烧录/零 schema/UI 改动），送四家互审（未编码、未推送） | 字幕导出接续 Batch 4 推进 |
