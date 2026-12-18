# 字幕导出 Batch 6 纯文档规划：SRT/VTT/ASS 边车安全合入规划器（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含纯规划文档，零产品代码，不推送。** 待 `Studio开发` 群四位队友（啾啾、音频、跨端、美术设计）互审全部通过后再按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = `e95fc271`（编码阶段将直接基于合入 Batch 5 `ed75450c` 后的最新 `origin/feat/studio-foundation-20261125`）。
> **工作区**：`/workspace/studio-caption-batch6-plan-20261218`，分支 `caption/batch6-sidecar-import-merge-plan-20261218`，`remote.origin.pushurl = DISABLED`。
> **诚实口径**：本批仅在纯 Dart 层提供非破坏性边车合入规划与 `SetCaptions` 命令构建，仅在云端 Linux 本地执行纯 Dart 测试；**不宣称任意 ASS 无损往返、不宣称六端真机验证、不宣称预览与导出一致，也绝不将字幕烧录进 MP4 或预览帧**。

---

## 1. 背景与当前缺口（对照实码）

### 1.1 既有能力
1. **Batch 3（`caption_sidecar_diagnostics.dart`）**：提供 `exportCaptionSidecar`、`describeCaptionSidecarWarnings` 与 `diagnoseCaptionOverlaps`。
2. **Batch 4（`caption_sidecar_preflight.dart`）**：提供导出前预检 `preflightCaptionSidecarExport` 与双语边车导出 `exportBilingualCaptionSidecar`。
3. **Batch 5（`caption_sidecar_import_diagnostics.dart`，提交 `ed75450c`，已 4/4 通过待合入）**：提供非破坏性导入诊断 `inspectCaptionSidecarImport` 与中文告警本地化 `describeCaptionImportWarnings`，已能精确识别 `internalOverlaps`、`documentOverlaps` 与 `manualConflicts`（`CaptionCue.manualFields` 及锁定字幕轨）。
4. **`CaptionAsrReapplyPlanner`（`packages/studio_document/lib/src/caption_asr_reapply.dart`）**：面向自动 ASR 候选条目提供 `replaceUnlocked` / `appendNonOverlapping` 合并规划。

### 1.2 本批要补齐的缺口
当前工程可以“**诊断**”外部导入的 SRT / WebVTT / ASS 边车，但尚未提供把诊断结果安全转为可撤销 `SetCaptions` 编辑命令的**纯 Dart 边车合入规划器**：
- 当工程中存在锁定字幕轨（`sequences[*].tracks` 中 `kind == 'caption'` 且 `locked == true`）时，导入合并必须在规划层 fail-closed 拒绝（`CAPTION_TRACK_LOCKED`），不生成可执行命令；
- 当输入边车自身存在重叠时间轴（`internalOverlaps.isNotEmpty`）或语法/时间码非法（如 `SUBTITLE_TIMECODE_RANGE`）时，必须 fail-closed 拒绝，严禁削弱 `CaptionStore` 准入；
- 当输入边车与工程中已手工修改的字幕（`CaptionCue.manualFields.isNotEmpty`）发生 ID 或时间范围冲突时，必须支持保护手改（保留手改条目、跳过冲突导入条目）并逐条给出清晰追踪列表，确保自动/导入路径**绝不静默覆盖手改**；
- 保留 `CaptionFormats.decode` 发出的所有样式/标签/时间码降级告警，并通过 `describeCaptionImportWarnings` 输出可读中文说明。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增纯 Dart 模块 `packages/studio_document/lib/caption_sidecar_import_merge.dart`，组合复用 Batch 5 `inspectCaptionSidecarImport` + `CaptionAsrReapplyPlanner` + `CaptionStore`，对外暴露 `planCaptionSidecarImportMerge` 与不可变 `CaptionSidecarImportMergePlan` | 零 `dart:io`/`dart:ffi`/`package:flutter/`，零改动 `CaptionStore`、`field_invert` 与 schema v9；与 Batch 5 诊断报告无缝衔接，输出确定性 `toJson()` 与 fail-closed `toSetCaptions()` | **采用** |
| 方案 B | 直接在 `CaptionAsrReapplyPlanner` 内部解析 SRT/VTT/ASS 字符串 | 混淆 ASR 内部重跑与外部边车导入职责，且需改动既有模块 | 否决 |
| 方案 C | 在 `studio_editor_ui` 中直接拼接 `SetCaptions` | 越界触碰美术设计负责的 UI 包，且不利于非 Flutter 宿主/CLI 复用 | 否决 |

---

## 3. 详细设计与接口契约

### 3.1 文件清单（编码阶段仅改 3 文件）
1. **新增**：`packages/studio_document/lib/caption_sidecar_import_merge.dart`（纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`）
2. **更新**：`packages/studio_document/lib/studio_document.dart`（新增 1 行 `export 'caption_sidecar_import_merge.dart';`）
3. **新增**：`packages/studio_document/test/caption_sidecar_import_merge_20261218_test.dart`

### 3.2 核心类型与函数

```dart
/// 外部 SRT / VTT / ASS 边车合入现有工程字幕轨的策略。
enum CaptionSidecarImportMergeMode {
  /// 保留所有手改字幕（manualFields 非空），替换未手改的旧字幕，跳过与手改字幕重叠或同 ID 的导入条目。
  replaceUnlocked,

  /// 保留全部既有字幕，仅追加与既有字幕无时间重叠且无 ID 冲突的导入条目。
  appendNonOverlapping,

  /// 严格模式：若导入条目与既有字幕存在任何时间重叠或手改冲突，整体 fail-closed 拒绝。
  strictNonOverlapping,
}

/// 不可变、确定性的边车合入规划结果（`studio.captionSidecarImportMerge.v1`）。
final class CaptionSidecarImportMergePlan {
  final bool ok;
  final CaptionFormat format;
  final CaptionSidecarImportMergeMode mode;
  final CaptionSidecarImportReport importReport;
  final List<CaptionSidecarPreflightIssue> blockingIssues;
  final Set<String> warnings;
  final List<String> warningDescriptions;
  final List<String> preservedManualCueIds;
  final List<String> importedCueIds;
  final List<String> skippedCueIds;
  final List<String> droppedUnlockedCueIds;
  final CaptionStore? merged;

  /// 构建可撤销的 `SetCaptions` 命令（`automatic: true` 以受现有手改保护链约束）；
  /// 当 `ok == false` 或 `merged == null` 时 fail-closed 抛 `StudioException('CAPTION_IMPORT_MERGE_REFUSED')`。
  SetCaptions toSetCaptions();

  Map<String, Object?> toJson();
}

/// 非破坏性规划外部 SRT / VTT / ASS 边车合入 [document]。
CaptionSidecarImportMergePlan planCaptionSidecarImportMerge(
  ProjectDocument document,
  CaptionFormat format,
  String sourceText, {
  CaptionSidecarImportMergeMode mode =
      CaptionSidecarImportMergeMode.replaceUnlocked,
  String idPrefix = 'import',
});
```

### 3.3 不变量与边界规则
1. **锁定字幕轨 fail-closed**：若 `document` 中存在任意 `kind == 'caption'` 且 `locked == true` 的轨道，记录阻塞项 `CAPTION_TRACK_LOCKED`，`ok = false`、`merged = null`，`toSetCaptions()` 抛出 `CAPTION_IMPORT_MERGE_REFUSED`。
2. **解析/内部重叠 fail-closed**：调用 `inspectCaptionSidecarImport(document, format, sourceText)`；若 `importReport.importReady == false`（如解析失败或 `internalOverlaps.isNotEmpty`），透传阻塞项并置 `ok = false`、`merged = null`，绝不削弱 `CaptionStore` 的 `CAPTION_OVERLAP` 校验。
3. **手改永不静默覆盖**：
   - `replaceUnlocked` 与 `appendNonOverlapping` 复用 `CaptionAsrReapplyPlanner` 语义，保证所有 `manualFields.isNotEmpty` 的既有条目原样保留进入 `preservedManualCueIds`，冲突的导入条目进入 `skippedCueIds` 而不覆盖手改；
   - `strictNonOverlapping` 下若存在任何 `documentOverlaps` 或 `manualConflicts`，记录阻塞项并置 `ok = false`、`merged = null`；
   - 若导入条目与既有保留条目存在 ID 冲突，采用确定性前缀重命名（如 `<idPrefix>-<index>`）或在冲突时显式记录跳过，绝不静默覆盖既有 ID。
4. **告警透传与诚实口径**：`warnings` 与 `warningDescriptions` 完整保留 `importReport` 中的降级/样式告警（如 ASS 标签剥离、时间码量化、RTL/Emoji/非整数帧提示），并在存在被跳过的冲突条目时附加确定性提示码 `CAPTION_IMPORT_CONFLICTING_CUES_SKIPPED:<count>`。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | `replaceUnlocked` 保护手改条目并替换未锁定旧字幕（含 Emoji / RTL / 换行 / ASS 样式告警） | 含 `manualFields` 的旧字幕原样保留（`preservedManualCueIds`），未手改旧字幕被替换（`droppedUnlockedCueIds`），与手改时间重叠的导入字幕被跳过（`skippedCueIds`），无冲突导入字幕合入（`importedCueIds`），`toSetCaptions()` 可成功经由 `ProjectDocument` 应用且 `toJson()` 字段确定 |
| T2 | `appendNonOverlapping` 与 `strictNonOverlapping` 语义校验 | `appendNonOverlapping` 保留全部既有字幕并仅追加无重叠导入条目；`strictNonOverlapping` 遇到任意重叠或手改冲突时 `ok == false`、`merged == null`、`toSetCaptions()` 抛 `CAPTION_IMPORT_MERGE_REFUSED` |
| T3 | Fail-closed 红线（锁定字幕轨 + 边车内部重叠） | 锁定字幕轨返回 `CAPTION_TRACK_LOCKED` 阻塞项且拒绝生成命令；内部重叠的 SRT/VTT/ASS 边车返回 `CAPTION_OVERLAP` 阻塞项且拒绝生成命令，验证 `CaptionStore` 未被削弱 |

验证命令（编码阶段执行）：
- `rg "dart:io|dart:ffi|package:flutter/" packages/studio_document/lib/caption_sidecar_import_merge.dart`（必须零命中）
- `PATH="/workspace/toolchains/flutter/bin:$PATH" dart analyze packages/studio_document/lib/caption_sidecar_import_merge.dart packages/studio_document/lib/studio_document.dart packages/studio_document/test/caption_sidecar_import_merge_20261218_test.dart`（0 issues）
- 仓库根运行 `PATH="/workspace/toolchains/flutter/bin:$PATH" LD_LIBRARY_PATH="/workspace/toolchains/sqlite-3.54.1:$LD_LIBRARY_PATH" dart test packages/studio_document/test/caption_sidecar_import_merge_20261218_test.dart` 及 `packages/studio_document/test/*caption*.dart` 全套回归（全部通过）

---

## 5. 红线与队友协调边界
- **不改**：`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、`field_invert` / 编辑器命令逆操作矩阵、`shellCaptions`、`libstudio_media`（S4 合成器）。
- **不烧录**：绝不将 SRT/VTT/ASS 边车接入 MP4 或预览画面烧录。
- **不越界**：不触碰 `packages/studio_editor_ui/`（美术设计）、`packages/studio_peer_*`（跨端）、音频/Pulse/DSP（音频）。
- **流程纪律**：四家互审全部通过且 Batch 5（`ed75450c`）合入后再启动编码；不推送、不合入 `main`、不 force-push。

---

## 6. 自审清单

| 检查项 | 结果 |
| --- | --- |
| 是否零 TBD / TODO？ | 是，所有类型、函数签名、模式语义、阻塞码、测试用例与命令已写实 |
| 是否纯 Dart 零 `dart:io` / `dart:ffi` / `package:flutter/`？ | 是 |
| 是否严格保护手改字幕与锁定字幕轨、不削弱 `CaptionStore` `CAPTION_OVERLAP`？ | 是 |
| 是否零改动 schema v9 / `user_version=9` / `field_invert` / UI / 音频 / 跨端？ | 是 |
| 是否诚实保持「仅 Linux 本地纯 Dart 测试、不宣称六端/无损往返/预览导出一致」？ | 是 |
| 本次提交是否零产品代码？ | 是，仅新增本文档 |

---

## 7. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `caption-batch6-sidecar-import-merge-plan-20261218.md` | 全文新增 | 无 | 基于最新基线与 Batch 5（`ed75450c`）导入诊断，规划纯 Dart `planCaptionSidecarImportMerge` 安全合入规划器（`replaceUnlocked` / `appendNonOverlapping` / `strictNonOverlapping`，锁定轨与内部重叠 fail-closed，手改条目永不静默覆盖，告警透传，3 组 TDD 矩阵）；纯文档、零产品代码、未推送 | 推进 I-010 字幕导出与导入手改保护闭环；四步流程 Stage 1（`brainstorming` + `writing-plans`），送四家互审 |
