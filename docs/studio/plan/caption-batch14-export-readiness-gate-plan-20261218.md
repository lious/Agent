# 字幕导出 Batch 14 纯文档规划：多格式边车导出综合准入与警告聚合门禁（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、音频、跨端、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按先红后绿 TDD 编码。
> **基线**：`origin/feat/studio-foundation-20261125` = **`af4886cb`**（已合入 Batch 11 `caption_style_subset_audit.dart`、Batch 12 `caption_fps_quantization_audit.dart` 与 `caption_overlap_conflict_audit.dart`）。
> **工作区 / 分支**：`/workspace/studio-caption-batch14-plan-20261218` · `caption/batch14-export-readiness-gate-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本切片仅在 `packages/studio_document/` 新增纯 Dart Web-safe 独立子库（零平台 I/O、零 FFI、零 Flutter 依赖，零新依赖，复用既有 `crypto` 与 `json_canonicalizer`），按 SRT / WebVTT / ASS 格式隔离聚合样式子集与字体回退警告、非整数帧率量化阻断及重叠/手改碰撞审计，产出带确定性 `readinessSha256` 的单份只读门禁报告（`studio.captionExportReadinessGate.v1`）。恒守 `neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`asrNeverOverwritesManual == true`、`verifiedOnLinuxOnly == true`；零触碰 `CaptionStore`、MP4/预览帧绘制、UI、音频、跨端与 `schemas/project.schema.json` / SQLite `user_version = 9`。

---

## 1. 背景与当前缺口（对照 `af4886cb` 实码）

1. **已有能力**：
   - `CaptionStyleSubsetAuditReport`（Batch 11，`caption_style_subset_audit.dart`）：审计 SRT/WebVTT/ASS 样式降级、字体回退与 ASS 头部必需字号/字体字段；
   - `CaptionFpsQuantizationAuditReport`（Batch 12，`caption_fps_quantization_audit.dart`）：审计 `23.976 / 29.97 / 59.94 fps` 下微秒时间码量化漂移、极短条塌缩与 ASS 厘秒量化诱发重叠；
   - `CaptionOverlapConflictAuditReport`（`caption_overlap_conflict_audit.dart`）：审计重叠字幕与手改保护碰撞。
2. **当前缺口**：
   - 导出前与工作台只读条需要一份**按格式隔离（SRT / WebVTT / ASS 互不牵连）的统一综合准入与警告聚合报告**：明确给出每个格式的准入结论（`ready` / `readyWithWarnings` / `blocked`）、完整样式降级与字体回退警告列表、所有阻断项错误码以及确定性 `readinessSha256`，同时避免调用方手写三份报告的拼装逻辑或误把某一格式（如 ASS）的阻断错误扩散到 SRT/WebVTT。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| A. 在 `studio_editor_ui` 里由 UI 自行拼装三份报告 | 各页面分别读取样式、量化、重叠报告 | 判定口径容易分叉，且缺少统一确定性哈希与 CLI/导出管线复用能力 | 不选 |
| B. 改写 `CaptionStore` 导出入口强行拦截 | 修改 `caption.dart` 与既有导出函数签名 | 破坏既有 790+ 回归契约且越界 | 不选 |
| **C. 纯 Dart 综合准入与警告聚合门禁子库（推荐）** | 新增 `packages/studio_document/lib/caption_export_readiness_gate.dart`，只读消费三份既有纯 Dart 审计报告，按格式隔离输出 `studio.captionExportReadinessGate.v1` + `readinessSha256` | 100% Web-safe、零副作用、零新依赖，直接服务导出前核查与后续工作台只读条 | **选定** |

---

## 3. 编码阶段设计与契约（严格对齐 `af4886cb` 实码）

### 3.1 文件清单（编码阶段）
1. 新增 `packages/studio_document/lib/caption_export_readiness_gate.dart`（纯 Dart，零平台 I/O/FFI/Flutter 依赖）；
2. `packages/studio_document/lib/studio_document.dart` 仅新增 1 行 `export 'caption_export_readiness_gate.dart';`；
3. 新增 `packages/studio_document/test/caption_export_readiness_gate_20261218_test.dart`（先红后绿 T1–T3）。

### 3.2 核心模型与算法
- `enum CaptionExportFormatVerdict { ready, readyWithWarnings, blocked }`
- `CaptionExportFormatReadiness`：针对单个 `CaptionFormat` 汇总 `format`、`verdict`、`canExport`、`styleReady`、`quantizationReady`、`overlapClean`、`warnings`（样式降级与字体回退警告去重排序）、`blockingIssues`（样式/量化/重叠阻断去重排序）。
- `CaptionExportReadinessGateReport`（`schema: 'studio.captionExportReadinessGate.v1'`）：
  - `label`（非空调用方标签）、`formats`（按 `CaptionFormat.index` 排序）、`readyFormats`、`warningFormats`、`blockedFormats`、`allRequestedFormatsExportable`、`readinessSha256`（对规范化 JSON 做 SHA-256 得到的 64 位小写十六进制）；
  - 恒锁 `neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`asrNeverOverwritesManual == true`、`verifiedOnLinuxOnly == true`。
- `evaluateCaptionExportReadinessGate({required String label, required CaptionStyleSubsetAuditReport styleAudit, required CaptionFpsQuantizationAuditReport fpsAudit, CaptionOverlapConflictAuditReport? overlapAudit, bool blockOnOverlapConflicts = true})`：
  - Fail-closed 校验：`label.trim().isEmpty`、两份报告的 `formats` 集合不一致、或输入报告诚实标志被篡改（如 `neverBurnsInCaptions != true`）均抛 `ArgumentError`；
  - 按格式隔离：仅当该格式自身 `blockingIssues.isEmpty` 时 `canExport == true`；有警告无阻断则 `readyWithWarnings`，无警告无阻断则 `ready`，任一阻断则 `blocked`；ASS 的阻断不会污染 SRT/WebVTT 的 `canExport`。

---

## 4. TDD 测试矩阵（编码阶段先红后绿）

| 用例 | 覆盖内容 |
| --- | --- |
| T1 | 全格式健康（零阻断、存在 SRT/VTT 样式降级与字体回退警告）时输出 `ready` / `readyWithWarnings`、确定性 64 位 `readinessSha256` 与 4 项诚实标志 |
| T2 | ASS 发生量化塌缩/重叠阻断且 `overlapAudit` 存在手改碰撞时按格式隔离判定 `blocked`，而无阻断格式不受 ASS 量化阻断牵连；`blockOnOverlapConflicts` 开关精确生效 |
| T3 | Fail-closed 参数校验矩阵：空白 `label`、样式与量化报告格式集合不匹配均抛 `ArgumentError` |

---

## 5. 自审清单
- [x] 纯文档提交，零产品代码、零测试代码；
- [x] 仅限 `packages/studio_document/` 纯 Dart Web-safe 独立子库，零新依赖（复用既有 `crypto` 与 `json_canonicalizer`）；
- [x] 所有引用类型（`CaptionStyleSubsetAuditReport`、`CaptionFpsQuantizationAuditReport`、`CaptionOverlapConflictAuditReport`、`CaptionFormat`）均已对照 `af4886cb` 实码核实；
- [x] 恒守 `neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`asrNeverOverwritesManual == true`、`verifiedOnLinuxOnly == true`；
- [x] 零触碰 `CaptionStore`、MP4/预览帧、UI、音频、跨端、`schemas/project.schema.json`、`user_version = 9`、`LICENSE.core` 与冻结测试；
- [x] 独立工作区、独立分支、`push=DISABLED`，未推送、未合入 `main`。

---

## 6. 修改记录
| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-18） | `docs/studio/plan/caption-batch14-export-readiness-gate-plan-20261218.md` 全文 | 无 | 初版完成：定义多格式边车导出综合准入与警告聚合门禁（`studio.captionExportReadinessGate.v1`）方案对比、实码对齐、TDD 矩阵与自审清单（基线 `af4886cb`） | 初稿送四位队友首轮审核 |
| R2（2026-12-18） | `docs/studio/plan/caption-batch14-export-readiness-gate-plan-20261218.md` §6 | 规划阶段无编码记录 | 四方互审 4/4 通过后基于最新主线 `8bbabfd2` 按先红后绿 TDD 完成 `caption_export_readiness_gate.dart` + `studio_document.dart`（+1 导出）+ T1–T3 单测与云端 Linux 全量字幕回归 | 四方 4/4 审定后进入 TDD 编码与送审 |
