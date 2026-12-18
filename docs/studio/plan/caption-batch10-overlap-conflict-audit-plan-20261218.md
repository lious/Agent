# 字幕导出 Batch 10 纯文档规划：重叠字幕冲突分类、ASR 手改碰撞与只读修复建议审计器（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、音频、跨端、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = `ae72acae`（与我方待审 Batch 9 代码 `7cde7625` 零文件冲突）。
> **工作区 / 分支**：`/workspace/studio-caption-batch10-plan-20261218` · `caption/batch10-overlap-conflict-audit-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本批仅在 `packages/studio_document/` 纯 Dart 层提供入库前重叠字幕冲突审计与只读建议（零 `dart:io`/`dart:ffi`/`package:flutter/`），编码阶段仅在云端 Linux 本地纯 Dart 测试；**绝不放宽 `CaptionStore` 的 fail-closed `CAPTION_OVERLAP` 准入，绝不把字幕或标记烧录进 MP4 或预览帧，不宣称全端真机验收、任意 ASS 无损往返或预览与导出整体一致**。

---

## 1. 背景与当前缺口（对照 `e1d517cd` 实码）

1. **已有能力**：
   - `CaptionStore` 对同轨时间区间重叠严格 fail-closed 拒绝（`CAPTION_OVERLAP`）；
   - `caption_sidecar_import_diagnostics.dart` 与 `caption_sidecar_import_merge.dart` 处理外部边车导入诊断与 ASR 不覆盖手改（`CaptionOrigin.manual`）合并计划；
   - Batch 8 (`caption_sidecar_roundtrip_audit.dart`) 与 Batch 9 (`caption_bilingual_sidecar_audit.dart`, 待审) 覆盖单轨与双语边车往返保真审计。
2. **当前缺口**：
   - 外部导入的 SRT/VTT/ASS 或 ASR 识别输出中常包含微秒级尾端重叠（如 29.97fps 非整数帧舍入导致的 1–33ms 轻微重叠）、大幅重叠双人对话或与已有手改字幕（`manual`）的区间碰撞；
   - 目前缺少一个独立的、**纯只读非破坏性**的入库前重叠冲突审计器，将冲突精确分类（同轨重叠、ASR/导入与手改碰撞、零/负时长非法条目），并按可配置阈值给出明确、可审计的修复建议（`trimIncomingEnd`、`skipIncomingProtected`、`splitToSecondaryTrack`、`rejectInvalidTiming`），同时保持 `CaptionStore` 的 fail-closed 准入纹丝不动。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增独立纯 Dart 子库 `packages/studio_document/lib/caption_overlap_conflict_audit.dart`（+ `studio_document.dart` 1 行导出），提供纯函数 `auditCaptionOverlapConflicts(...)`，产出确定性 `CaptionOverlapConflictAuditReport`（`studio.captionOverlapConflictAudit.v1`） | 零 `dart:io`/`dart:ffi`/`package:flutter/`（全端 Web-safe）；零改动 `CaptionStore` 准入逻辑（绝不放宽 `CAPTION_OVERLAP`）；与 Batch 9 代码零文件冲突；只读返回冲突明细与非破坏性建议，方便后续 UI 诊断条直接消费 | **采用** |
| 方案 B | 在 `CaptionStore` 内部增加自动裁剪重叠的“宽容模式”开关 | 破坏 fail-closed `CAPTION_OVERLAP` 准入红线，可能静默改写用户字幕时间码 | 否决 |
| 方案 C | 直接修改 `caption_sidecar_import_merge.dart` 塞入多策略重叠修复逻辑 | 混杂导入合并执行与只读冲突分类审计职责，扩大回归面 | 否决 |

---

## 3. 详细设计与文件清单（编码阶段仅改 3 文件）

### 3.1 文件清单
1. **新增**：`packages/studio_document/lib/caption_overlap_conflict_audit.dart`（纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`）
2. **更新**：`packages/studio_document/lib/studio_document.dart`（新增 1 行 `export 'caption_overlap_conflict_audit.dart';`）
3. **新增**：`packages/studio_document/test/caption_overlap_conflict_audit_20261218_test.dart`

### 3.2 核心类型与契约
- `CaptionOverlapConflictKind`：`sameTrackOverlap`、`manualProtectedCollision`、`invalidTiming`（`startUs < 0` 或 `endUs <= startUs`）。
- `CaptionOverlapRemediationAction`：`trimIncomingEnd`（仅限同轨非手改碰撞且 `overlapUs <= maxAutoTrimOverlapUs`）、`splitToSecondaryTrack`（同轨重叠超过 `maxAutoTrimOverlapUs`）、`skipIncomingProtected`（任何与 `existingManualCues` 重叠的 ASR/导入条目，严格守住「ASR 不得覆盖手改」）、`rejectInvalidTiming`。
- `CaptionOverlapConflictItem`：`conflictId`、`kind`、`incomingCueId`、`conflictingCueId`、`overlapStartUs`、`overlapEndUs`、`overlapUs`、`suggestedAction`、`reason`、`toJson()`。
- `CaptionOverlapConflictAuditReport`（`schema: 'studio.captionOverlapConflictAudit.v1'`）：
  - `incomingCueCount`、`existingManualCueCount`、`maxAutoTrimOverlapUs`；
  - `admissibleToCaptionStore`（仅当 `conflicts.isEmpty` 时为 `true`，任何重叠或非法时长均严格 `false`）；
  - `conflicts`（按时间与 ID 确定性排序）、`manualCollisionCount`、`sameTrackOverlapCount`、`invalidTimingCount`；
  - 固定诚实口径字段：`neverWeakensCaptionStoreAdmission == true`、`asrNeverOverwritesManual == true`、`neverBurnsInCaptions == true`、`verifiedOnLinuxOnly == true`；
  - 确定性 `toJson()`。
- Fail-closed 参数校验：`maxAutoTrimOverlapUs < 0` 抛 `ArgumentError`；重复 `cueId` 抛 `ArgumentError`。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | 无冲突（含 CJK + RTL + Emoji + 换行 + 29.97fps 边界首尾相接 `endUs == next.startUs`） | `admissibleToCaptionStore == true`、`conflicts.isEmpty`、所有诚实口径字段固定且双次 `jsonEncode(report.toJson())` 字节一致 |
| T2 | 同轨轻微重叠 vs 大幅重叠 + ASR/导入碰撞手改字幕 | 轻微重叠（`<= maxAutoTrimOverlapUs`）建议 `trimIncomingEnd`；大幅重叠建议 `splitToSecondaryTrack`；任何碰撞 `existingManualCues` 的条目均判 `manualProtectedCollision` 且建议 `skipIncomingProtected`（绝不建议覆盖手改）；`admissibleToCaptionStore == false` |
| T3 | Fail-closed 负向矩阵 | 负 `startUs` 或 `endUs <= startUs` 判 `invalidTiming` + `rejectInvalidTiming`；`maxAutoTrimOverlapUs < 0` 或重复 `cueId` 抛 `ArgumentError`；全程不修改输入列表与 `CaptionStore` |

---

## 5. 自审清单
- [x] 纯文档提交，零产品代码、零测试代码；
- [x] 仅限 `packages/studio_document/` 纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`；
- [x] 严守 fail-closed `CAPTION_OVERLAP` 准入与「ASR 不得覆盖手改」红线，绝不烧录字幕；
- [x] 零触碰 `studio_editor_ui`、音频、跨端、`schemas/project.schema.json`、`user_version = 9`、`LICENSE.core` 与冻结测试；
- [x] 独立工作区、独立分支、`push=DISABLED`，未推送、未合入 `main`。

---

## 6. 修改记录
| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-18） | `docs/studio/plan/caption-batch10-overlap-conflict-audit-plan-20261218.md` 全文 | 无 | 初版完成：定义方案对比、核心只读审计契约、TDD 矩阵与自审清单 | 初稿送四位队友首轮审核 |
| R2（2026-12-18） | `docs/studio/plan/caption-batch10-overlap-conflict-audit-plan-20261218.md` 基线标注 | 基线写作 `e1d517cd` | 按啾啾审核意见校正为实际主线基线 `ae72acae` | 对应啾啾 R1 审核意见 |
