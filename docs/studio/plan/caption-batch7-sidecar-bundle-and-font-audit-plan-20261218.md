# 字幕导出 Batch 7 纯文档规划：ASS 字体回退覆盖审计与多格式边车打包导出（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含纯规划文档，零产品代码，不推送。** 待 `Studio开发` 群四位队友（啾啾、音频、跨端、美术设计）互审 4/4 通过后再按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = `75af86e1`。
> **工作区**：`/workspace/studio-caption-batch7-plan-20261218`，分支 `caption/batch7-sidecar-bundle-and-font-audit-plan-20261218`，`remote.origin.pushurl = DISABLED`。
> **诚实口径**：本批仅在纯 Dart 层提供 ASS 字体回退覆盖审计与 SRT/VTT/ASS 多格式边车打包导出清单，仅在云端 Linux 本地执行纯 Dart 测试；**不宣称任意 ASS 无损往返、不宣称六端真机验证、不宣称预览与导出像素一致，也绝不将字幕烧录进 MP4 或预览帧**。

---

## 1. 背景与当前缺口（对照实码）

### 1.1 既有能力
1. **Batch 3（`caption_sidecar_diagnostics.dart`）**：提供单格式 `exportCaptionSidecar`、`describeCaptionSidecarWarnings` 与 `diagnoseCaptionOverlaps`。
2. **Batch 4（`caption_sidecar_preflight.dart`）**：提供单格式导出前预检 `preflightCaptionSidecarExport` 与双语边车导出 `exportBilingualCaptionSidecar`。
3. **Batch 5 / Batch 6**：已完成导入诊断 `inspectCaptionSidecarImport` 与安全合入规划 `planCaptionSidecarImportMerge`。

### 1.2 本批要补齐的缺口
1. **缺少面向宿主/UI 的非抛出式 ASS 字体回退覆盖审计**：目前 `AssFontLayoutPolicy.resolve(...)` 在缺少字体或脚本覆盖不足（例如工程同时含中文 `Hani`、阿拉伯语 RTL `Arab` 与 Emoji `Zsye`）时直接抛 `StudioException`，调用方难以在不触发异常的前提下同时获取「已检测脚本清单 / 实际解析字体族 / 是否发生回退 / 缺失脚本 / 阻塞码 / 中文告警说明」。
2. **缺少多格式（SRT + WebVTT + ASS）一次确定性打包导出与汇总清单**：实际交付常需同时导出 SRT + WebVTT + ASS 边车，当前调用方必须逐格式手动组合预检与导出并自行处理部分格式就绪、部分格式因缺少 `AssFontLayoutPolicy` 阻塞的情况。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增纯 Dart 模块 `packages/studio_document/lib/caption_sidecar_bundle.dart`，组合复用 `AssFontLayoutPolicy`、`assDeclaredScriptsIn`、`preflightCaptionSidecarExport`、`exportCaptionSidecar` 与 `describeCaptionSidecarWarnings`，对外暴露 `auditAssFontFallbackCoverage` 与 `exportCaptionSidecarBundle` | 零 `dart:io`/`dart:ffi`/`package:flutter/`，零改动 `AssFontLayoutPolicy`、`CaptionStore` 与 schema v9；严格 fail-closed，按格式隔离阻塞项并输出确定性 `toJson()` 清单 | **采用** |
| 方案 B | 修改 `AssFontLayoutPolicy.resolve` 改为不抛异常 | 会破坏既有冻结/回归测试对 `ASS_FONT_UNAVAILABLE` / `ASS_FONT_COVERAGE_UNAVAILABLE` 的异常契约 | 否决 |
| 方案 C | 在 `studio_editor_ui` 中手写多格式循环与字体脚本检测 | 越界触碰美术设计目录，且 CLI / 非 Flutter 宿主无法复用 | 否决 |

---

## 3. 详细设计与接口契约

### 3.1 文件清单（编码阶段仅改 3 文件）
1. **新增**：`packages/studio_document/lib/caption_sidecar_bundle.dart`（纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`）
2. **更新**：`packages/studio_document/lib/studio_document.dart`（新增 1 行 `export 'caption_sidecar_bundle.dart';`）
3. **新增**：`packages/studio_document/test/caption_sidecar_bundle_20261218_test.dart`

### 3.2 核心类型与函数

```dart
/// 不可变、非抛出式 ASS 字体回退与脚本覆盖审计结果（studio.assFontAudit.v1）。
final class AssFontFallbackAuditReport {
  final bool ready;
  final String? blockingCode;
  final String? blockingDescription;
  final String? requestedFamily;
  final String? resolvedFamily;
  final bool fallbackUsed;
  final List<String> detectedScripts;
  final List<String> missingScripts;
  final bool hasRtl;
  final bool hasEmoji;
  final Set<String> warnings;
  final List<String> warningDescriptions;

  Map<String, Object?> toJson();
}

/// 单个边车格式在多格式打包导出中的结果条目。
final class CaptionSidecarBundleEntry {
  final CaptionFormat format;
  final CaptionSidecarPreflightReport preflight;
  final CaptionExport? export; // 仅当 preflight.exportReady == true 时非空

  Map<String, Object?> toJson();
}

/// 多格式边车打包导出结果与确定性清单（studio.captionSidecarBundle.v1）。
final class CaptionSidecarBundleResult {
  final bool allReady;
  final List<CaptionFormat> requestedFormats; // 按 format.name 排序
  final List<CaptionFormat> blockingFormats;
  final Map<CaptionFormat, CaptionSidecarBundleEntry> entries;
  final AssFontFallbackAuditReport? assFontAudit; // 当 requestedFormats 含 ass 时非空

  Map<String, Object?> toJson();
}

AssFontFallbackAuditReport auditAssFontFallbackCoverage(
  ProjectDocument document, {
  AssFontLayoutPolicy? fontPolicy,
});

CaptionSidecarBundleResult exportCaptionSidecarBundle(
  ProjectDocument document,
  Set<CaptionFormat> formats, {
  AssFontLayoutPolicy? fontPolicy,
  bool includeMotion = true,
});
```

### 3.3 不变量与边界规则
1. **空格式集合 fail-closed**：`formats.isEmpty` 时 `exportCaptionSidecarBundle` 抛 `StudioException('CAPTION_BUNDLE_FORMATS_EMPTY')`。
2. **字体审计非破坏且 fail-closed**：
   - `fontPolicy == null` 时返回 `ready: false`、`blockingCode: 'ASS_EXPORT_FONT_POLICY_REQUIRED'`、`missingScripts: detectedScripts`；
   - `fontPolicy.resolve(...)` 抛出 `StudioException`（如 `ASS_FONT_UNAVAILABLE`、`ASS_FONT_COVERAGE_UNAVAILABLE`）时捕获为 `ready: false`、`blockingCode: e.code`，绝不静默降级为可用；
   - 成功解析时准确记录 `resolvedFamily`、`fallbackUsed`（`resolvedFamily != fontPolicy.requestedFamily`）、`warnings` 与 `describeCaptionSidecarWarnings` 中文说明。
3. **格式间隔离与确定性**：
   - 若 `formats` 同时含 `srt` / `vtt` / `ass` 但未提供 `fontPolicy`，`srt` 与 `vtt` 仍按自身预检正常生成 `CaptionExport`，而 `ass` 条目保持 `export == null`、进入 `blockingFormats`、`allReady == false`；
   - 若工程字幕存在 `CAPTION_OVERLAP`，所有格式均保持 `export == null`、`allReady == false`，绝不削弱 `CaptionStore` 准入；
   - `toJson()` 所有列表与键顺序严格确定（按名称排序）。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | ASS 字体回退与多脚本覆盖审计（CJK + RTL + Emoji） | 覆盖主字体不可用触发安全回退（`ready == true`、`fallbackUsed == true`、含中文告警）、缺 `fontPolicy`（`ASS_EXPORT_FONT_POLICY_REQUIRED`）与脚本覆盖不足（`ASS_FONT_COVERAGE_UNAVAILABLE`）三种路径 |
| T2 | SRT + WebVTT + ASS 全量多格式打包导出与确定性清单 | 携带动效与多脚本字幕一次导出 3 格式，`allReady == true`、`blockingFormats` 为空、`assFontAudit.ready == true`、SRT/VTT 携带 `CAPTION_MOTION_DROPPED_FOR_FORMAT` 与 `CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT` 告警，且双次 `toJson()` 字节一致 |
| T3 | 部分阻塞隔离与 fail-closed 红线 | 无 `fontPolicy` 时 SRT/VTT 产出而 ASS 阻塞（`allReady == false`、`blockingFormats == [ass]`）；`formats` 为空抛 `CAPTION_BUNDLE_FORMATS_EMPTY`；存在重叠字幕时全格式 fail-closed 拒导出 |

验证命令（编码阶段执行）：
- `rg "dart:io|dart:ffi|package:flutter/" packages/studio_document/lib/caption_sidecar_bundle.dart`（必须零命中）
- `PATH="/workspace/toolchains/flutter/bin:$PATH" dart analyze packages/studio_document/lib/caption_sidecar_bundle.dart packages/studio_document/lib/studio_document.dart packages/studio_document/test/caption_sidecar_bundle_20261218_test.dart`（0 issues）
- 仓库根运行 `dart test packages/studio_document/test/caption_sidecar_bundle_20261218_test.dart` 及 `packages/studio_document/test/*caption*.dart` 全量回归（全部通过）

---

## 5. 红线与队友协调边界
- **不改**：`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、`field_invert`、`shellCaptions`、`libstudio_media`（S4 合成器）。
- **不烧录**：绝不将 SRT/VTT/ASS 边车接入 MP4 或预览画面烧录。
- **不越界**：不触碰 `packages/studio_editor_ui/`、`packages/studio_peer_*`、音频/Pulse/DSP。
- **流程纪律**：四家互审 4/4 通过后再启动编码；不推送、不合入 `main`、不 force-push。

---

## 6. 自审清单

| 检查项 | 结果 |
| --- | --- |
| 是否零 TBD / TODO？ | 是，所有类型、签名、阻塞码、测试用例与命令已写实 |
| 是否纯 Dart 零 `dart:io` / `dart:ffi` / `package:flutter/`？ | 是 |
| 是否不削弱 `AssFontLayoutPolicy` 与 `CaptionStore` 的 fail-closed 准入？ | 是 |
| 是否零改动 schema v9 / `user_version=9` / `field_invert` / UI / 音频 / 跨端？ | 是 |
| 是否诚实保持「仅 Linux 本地纯 Dart 测试、不宣称六端/无损往返/预览导出一致」？ | 是 |
| 本次提交是否零产品代码？ | 是，仅新增本文档 |

---

## 7. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `caption-batch7-sidecar-bundle-and-font-audit-plan-20261218.md` | 全文新增 | 现有字幕导出仅支持单格式调用且 `AssFontLayoutPolicy.resolve` 失败时直接抛异常，缺非抛出式多脚本字体回退审计与多格式确定性打包导出清单 | 基于 `75af86e1` 起草纯 Dart `auditAssFontFallbackCoverage` 与 `exportCaptionSidecarBundle` 规划（零 `dart:io`/`dart:ffi`/`package:flutter/`，3 组 TDD 矩阵，严格 fail-closed）；纯文档、零产品代码、未推送 | 推进 I-010 字体回退审计与多格式边车打包闭环；四步流程 Stage 1（`brainstorming` + `writing-plans`），送四家互审 |
