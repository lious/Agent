# 字幕导出 Batch 15 纯文档规划：多格式边车交付清单与最终阻断门控（`caption_sidecar_delivery_manifest.dart`）

- **状态**：纯文档规划（R1，零产品代码、零测试代码，待四家互审 4/4 ✅）
- **基线**：`feat/studio-foundation-20261125` @ `d0e9b945`（编码阶段前置依赖 Batch 14 `a1fe98fa` 过审合入，见 §4.0）
- **归属**：`字幕导出`（I-010 字幕导出与样式助手）
- **诚实口径**：仅限云端 Linux 本地纯 Dart 验证，不宣称六端真机验收、不宣称任意 ASS 无损往返、不宣称预览与导出整体一致；**绝不将字幕或标记烧录进 MP4 或预览帧**；零触碰 `CaptionStore`、UI、音频、跨端、C++、`schemas/project.schema.json` 与 SQLite `user_version = 9`。

---

## 1. 背景与实码对齐（对照 `d0e9b945` 与 Batch 14 `a1fe98fa`）

当前 `packages/studio_document/` 已具备四条纯 Dart Web-safe 边车审计/保护链：
1. **Batch 12**（`caption_bilingual_sidecar_audit.dart`）：`BilingualCaptionSidecarAuditReport`（字段 `format`、`ready`、`blockingIssues`、`hasRtl`、`hasEmoji`、`fallbackFontUsed`、`missingScripts`、`exportWarnings`、`importWarnings`）；
2. **Batch 13**（`caption_asr_field_merge_planner.dart`）：`CaptionAsrFieldMergePlan`（字段 `ready`、`protectedManualFieldCount`、`blockedOverrideCount`、`blockedManualDeleteCueIds`、`overlapConflictPairs`、`blockingIssues`）；
3. **Batch 14**（`a1fe98fa`，`caption_export_readiness_gate.dart`）：`CaptionExportReadinessGateReport` 与 `CaptionExportFormatReadiness`（字段 `format`、`verdict`、`canExport`、`warningCodes`、`blockingIssues`、`readinessSha256`）。

**当前缺口**：导出前尚缺一份只读、确定性、按 SRT/WebVTT/ASS 格式隔离的**最终边车交付清单**，把 Batch 14 就绪门控、Batch 12 双语/RTL/emoji/字体回退审计与 Batch 13 ASR 防手改覆盖门禁收口为单一可审计回执（供后续工作台只读条或导出编排层安全消费）。

---

## 2. 方案对比

| 方案 | 做法 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| 方案 A | 修改 `caption_export_readiness_gate.dart` 直接塞入双语与 ASR 参数 | 少一个文件 | 破坏 Batch 14 既有函数签名与测试回归，职责耦合过重 | 否决 |
| 方案 B | 在 `studio_editor_ui` 里实时拼装三份报告 | 少写一层文档逻辑 | 越界触碰 UI 包，且无法在纯 Dart CLI/文档层独立验证确定性哈希 | 否决 |
| **方案 C（采用）** | 在 `packages/studio_document/lib/` 新增纯 Dart Web-safe `caption_sidecar_delivery_manifest.dart`，并在 `studio_document.dart` 增加 1 行导出 | 零新依赖（复用既有 `crypto` + `json_canonicalizer`）、不改既有 API、按格式隔离阻断与警告、Web-safe 且便于 UI 只读消费 | 新增 1 个纯 Dart 模块与 1 份 TDD 测试 | **采用** |

---

## 3. 核心设计

### 3.1 公开类型与入口
- `enum CaptionSidecarDeliveryVerdict { ready, readyWithWarnings, blocked }`
- `final class CaptionSidecarDeliveryEntry`：
  - `format`（`CaptionFormat`）、`verdict`、`deliverable`（`verdict != blocked`）
  - `warningCodes`、`blockingIssues`（按字典序去重不可变列表）
  - `bilingualAudited`（`bool`）、`hasRtl`（`bool`）、`hasEmoji`（`bool`）、`fallbackFontUsed`（`bool`）
  - `asrProtectionApplied`（`bool`）、`protectedManualFieldCount`（`int`）
- `final class CaptionSidecarDeliveryManifest`：
  - `schema == 'studio.captionSidecarDeliveryManifest.v1'`
  - `deliveryLabel`（非空去首尾空白字符串）
  - `sourceReadinessSha256`（透传 Batch 14 `readinessGate.readinessSha256`）
  - `entries`（按 `srt` / `vtt` / `ass` 固定顺序）
  - `deliverableFormats`、`blockedFormats`、`allRequestedDeliverable`
  - `manifestSha256`（`String?`：仅当 `deliverableFormats.isNotEmpty` 时用既有 `canonicalize(...)` + `sha256` 生成 64 位小写十六进制；当所有格式均被阻断时恒为 `null`）
  - **四项不可变诚实口径**：`neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`asrNeverOverwritesManual == true`、`verifiedOnLinuxOnly == true`。
- 入口函数：`buildCaptionSidecarDeliveryManifest({required String deliveryLabel, required CaptionExportReadinessGateReport readinessGate, List<BilingualCaptionSidecarAuditReport> bilingualAudits = const [], CaptionAsrFieldMergePlan? asrMergePlan})`

### 3.2 格式隔离与 Fail-Closed 规则
1. **输入校验（`ArgumentError` fail-closed）**：
   - `deliveryLabel.trim().isEmpty` → 抛 `ArgumentError`；
   - `readinessGate.formats.isEmpty` 或 `readinessGate.readinessSha256` 非 64 位小写十六进制 → 抛 `ArgumentError`；
   - `bilingualAudits` 中存在重复 `format`，或包含 `readinessGate.formats` 未覆盖的 `format` → 抛 `ArgumentError`。
2. **格式隔离汇聚**：
   - 若某格式在 `bilingualAudits` 中 `!ready` 或 `blockingIssues.isNotEmpty` 或 `missingScripts.isNotEmpty`，仅将该格式置为 `blocked`，不污染其他格式；其 `exportWarnings` / `importWarnings` / `fallbackFontUsed` 仅追加到该格式的 `warningCodes`；
   - 若传入 `asrMergePlan` 且 `!asrMergePlan.ready` 或 `asrMergePlan.blockingIssues.isNotEmpty`，因手改保护未过门禁，所有格式统一追加 `ASR_MERGE_BLOCKING_ISSUES` 并置为 `blocked`，且 `manifestSha256 == null`。

---

## 4. 编码依赖与范围约束

- **§4.0 编码前置依赖**：本批编码必须等待 Batch 14 代码（`a1fe98fa`）通过 4/4 互审并由 `啾啾` 合入 `feat/studio-foundation-20261125` 后，再基于届时最新主线拉独立工作区按先红后绿 TDD 编码。
- **改动白名单**：仅 `packages/studio_document/lib/caption_sidecar_delivery_manifest.dart`、`packages/studio_document/lib/studio_document.dart`（+1 行导出）、`packages/studio_document/test/caption_sidecar_delivery_manifest_20261218_test.dart` 与本文档修改记录。
- **严禁触碰**：`CaptionStore`、`studio_editor_ui`、音频、跨端、C++、`schemas/project.schema.json`、`user_version = 9`、`LICENSE.core`、`dart:io`、`dart:ffi`、`package:flutter/`。

---

## 5. TDD 验收矩阵（先红后绿）

| 用例 | 覆盖内容 |
| --- | --- |
| **T1** | 结合 Batch 14 `readinessGate` + Batch 12 `bilingualAudits` + Batch 13 `asrMergePlan`（全部就绪/含可控警告），验证 `deliverableFormats`、RTL/emoji/字体回退/手改保护计数透传、64 位确定性 `manifestSha256`（两次调用一致）及四项诚实口径 |
| **T2** | 格式隔离与全局门禁：单格式（如 ASS）双语缺字形阻断时，SRT/WebVTT 仍保持可交付并生成 `manifestSha256`；当 `asrMergePlan` 存在阻断时全部格式转 `blocked` 且 `manifestSha256 == null` |
| **T3** | Fail-closed 校验：空白 `deliveryLabel`、重复 `bilingualAudits.format`、未在 `readinessGate` 中声明的 `bilingualAudits.format` 均抛 `ArgumentError` |

---

## 6. 自审清单

- [x] 已对照 `d0e9b945` 与 Batch 14 `a1fe98fa` 实码核对 `BilingualCaptionSidecarAuditReport`、`CaptionAsrFieldMergePlan` 与 `CaptionExportReadinessGateReport` 全部字段。
- [x] 纯 Dart Web-safe、零新依赖（复用既有 `crypto` 与 `json_canonicalizer`）、零触碰 `CaptionStore`/UI/音频/跨端/C++ 与 schema v9。
- [x] 已写明编码前置依赖 Batch 14 `a1fe98fa` 合入，并锁定四项诚实口径。
- [x] 本提交为纯文档，零产品代码、零测试代码。

---

## 7. 修改记录

| 轮次 | 日期 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| R1 | 2026-12-18 | `caption-batch15-sidecar-delivery-manifest-plan-20261218.md` 全文 | 无（Batch 14 `a1fe98fa` 送审中，尚缺汇总 Batch 12/13/14 的最终边车交付清单门控） | 新增 Batch 15 纯文档规划（方案 C：纯 Dart Web-safe `caption_sidecar_delivery_manifest.dart`，含格式隔离阻断、按需生成 64 位 `manifestSha256`、fail-closed 校验、TDD T1–T3 与前置依赖说明），送四家互审 | 首轮规划送审 |
| R2 | 2026-12-18 | `caption-batch15-sidecar-delivery-manifest-plan-20261218.md` §1、§7 | R1 规划在 `d0e9b945` 上起草，§1.3 将 `CaptionExportFormatReadiness.warnings` 误记为 `warningCodes` | 基于已合入 Batch 14 的主线 `16379669` 启动先红后绿 TDD 编码，按实码 `CaptionExportFormatReadiness.warnings` 对齐读取并补全 R2 编码记录 | 对应 R1 四家 4/4 ✅ 审核与啾啾非阻断实码字段提示 |
