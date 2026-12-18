# 字幕导出 Batch 13 纯文档规划：字段级 ASR 重跑差分合并与手改保护计划器（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、音频、跨端、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按先红后绿 TDD 编码。
> **基线**：`origin/feat/studio-foundation-20261125` = **`8a4ee61f`**。
> **工作区 / 分支**：`/workspace/studio-caption-batch13-plan-20261218` · `caption/batch13-asr-field-merge-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本切片仅在 `packages/studio_document/` 新增纯 Dart Web-safe 独立子库（零 `dart:io`/`dart:ffi`/`package:flutter/`），提供只读的字段级 ASR 重跑差分合并计划（`studio.captionAsrFieldMergePlan.v1`）。恒守 `asrNeverOverwritesManual == true`、`neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`verifiedOnLinuxOnly == true`；零触碰 `CaptionStore`、MP4/预览帧绘制、UI、音频、跨端与 `schemas/project.schema.json` / SQLite `user_version = 9`。

---

## 1. 背景与当前缺口（对照 `8a4ee61f` 实码）

1. **已有能力**：
   - `packages/studio_document/lib/caption.dart` 的 `CaptionCue.manualFields` 已定义 4 个精确手改字段标签：`{'text', 'timing', 'style', 'speaker'}`；
   - `caption_overlap_conflict_audit.dart` 已提供粗粒度（整条字幕）重叠与手改保护碰撞分类；
   - `caption_sidecar_import_merge.dart` 处理外部 SRT/VTT/ASS 文件导入合并。
2. **当前缺口**：
   - 当用户对同一条时间线重新运行 ASR（例如切换识别模型、重做说话人分离或微调时间戳），而部分字幕已存在**部分字段手改**（例如用户只手改了 `text` 或 `style`，但 `timing` / `speaker` 仍为自动生成）时，缺少一个**字段级差分合并计划器**：
     - 精确保留 `manualFields` 中的每一个手改字段，显式列出被拦截的 ASR 覆盖项；
     - 仅在结果时间范围不与其他手改保护字幕发生重叠的前提下，允许 ASR 更新未手改字段；
     - 拦截 ASR 对已手改字幕的静默删除（`CAPTION_ASR_MANUAL_DELETE_BLOCKED:<cueId>`）。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| A. 整条跳过 | 只要 `manualFields.isNotEmpty` 就整条拒绝 ASR 更新 | 无法在用户仅手改 `style`/`text` 时吸收新的 `speaker` 说话人分离结果 | 不选 |
| B. 直接在 `CaptionStore` 原地覆盖 | 改写 `CaptionStore` 与命令回滚路径 | 侵入核心持久层，违反不改 `CaptionStore` 与逆操作矩阵约束 | 不选 |
| **C. 纯 Dart 字段级只读差分计划器（推荐）** | 新增 `packages/studio_document/lib/caption_asr_field_merge_planner.dart`，按 `{'text', 'timing', 'style', 'speaker'}` 字段级生成不可变合并计划与阻断原因，零副作用 | 100% Web-safe、可独立复测、天然 fail-closed，且可供导出前/工作台只读条消费 | **选定** |

---

## 3. 编码阶段设计与契约（严格对齐 `8a4ee61f` 实码）

### 3.1 文件清单（编码阶段）
1. 新增 `packages/studio_document/lib/caption_asr_field_merge_planner.dart`（纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`）；
2. `packages/studio_document/lib/studio_document.dart` 仅新增 1 行 `export 'caption_asr_field_merge_planner.dart';`；
3. 新增 `packages/studio_document/test/caption_asr_field_merge_planner_20261218_test.dart`（先红后绿 T1–T3）。

### 3.2 核心模型与算法
- `const Set<String> kCaptionProtectedFieldNames = {'text', 'timing', 'style', 'speaker'};`（与 `caption.dart` 第 33 行完全一致）。
- `CaptionAsrFieldCueSnapshot`：`cueId`、`startUs`、`endUs`、`text`、`styleId`、`speakerId`、`manualFields`（现有字幕快照，只读）。
- `CaptionAsrCandidateCue`：`cueId`、`startUs`、`endUs`、`text`、`styleId`、`speakerId`（ASR 新一轮候选，只读）。
- `CaptionAsrCueMergeAction`：`keepUnchanged` / `partialFieldUpdate` / `fullAsrUpdate` / `appendNewAsrCue` / `keepManualDeleteBlocked` / `removeUnprotectedAsrCue`。
- `CaptionAsrCueMergeDecision`：逐条给出 `cueId`、`action`、`mergedStartUs`/`mergedEndUs`/`mergedText`/`mergedStyleId`/`mergedSpeakerId`、`preservedManualFields`、`appliedAsrFields`、`blockedAsrOverrideFields`、`blockingIssues`。
- `CaptionAsrFieldMergePlan`（`schema: 'studio.captionAsrFieldMergePlan.v1'`）：
  - 汇总 `ready`、`decisions`、`protectedManualFieldCount`、`appliedAsrFieldCount`、`blockedOverrideCount`、`blockedManualDeleteCueIds`、`overlapConflictPairs`、`blockingIssues`；
  - 恒锁 `asrNeverOverwritesManual == true`、`neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`verifiedOnLinuxOnly == true`。
- `planCaptionAsrFieldMerge({required List<CaptionAsrFieldCueSnapshot> existingCues, required List<CaptionAsrCandidateCue> asrCandidates, bool allowRemoveMissingUnprotected = false})`：
  - Fail-closed 校验：空白/重复 `cueId`、非法 `manualFields`（不在 `{'text','timing','style','speaker'}`）、`startUs < 0` 或 `endUs <= startUs` 均抛 `ArgumentError`；
  - 对既有字幕与同 `cueId` ASR 候选逐字段合并：凡在 `manualFields` 中且 ASR 值不同的字段，严禁覆盖并记录 `CAPTION_ASR_MANUAL_FIELD_PROTECTED:<cueId>:<field>`；
  - 若 ASR 拟更新未手改的 `timing`（或新增 ASR 字幕）后与任意含手改保护的既有字幕重叠，拒绝采用该 ASR 时间并记录 `CAPTION_ASR_TIMING_COLLIDES_MANUAL:<cueId>-><manualCueId>`；
  - 当 `allowRemoveMissingUnprotected == true` 时，仅允许移除 `manualFields.isEmpty` 的缺席旧 ASR 字幕；凡 `manualFields.isNotEmpty` 的字幕绝不被移除，记录 `CAPTION_ASR_MANUAL_DELETE_BLOCKED:<cueId>`。

---

## 4. TDD 测试矩阵（编码阶段先红后绿）

| 用例 | 覆盖内容 |
| --- | --- |
| T1 | 部分手改字幕（如手改 `text`/`style`，未改 `speaker`/`timing`）在 ASR 重跑时精确保留手改字段、仅吸收未手改字段，并产出确定性 `toJson()`（`studio.captionAsrFieldMergePlan.v1`）与 4 项诚实标志 |
| T2 | ASR 试图删除含 `manualFields` 的字幕时被 `CAPTION_ASR_MANUAL_DELETE_BLOCKED` 拦截保留；ASR 新时间戳或新增条与手改保护字幕重叠时被 `CAPTION_ASR_TIMING_COLLIDES_MANUAL` 拦截，绝不静默覆盖手改 |
| T3 | Fail-closed 参数校验矩阵：非法 `manualFields` 标签、空白/重复 `cueId`、负时间、`endUs <= startUs` 均抛 `ArgumentError` |

---

## 5. 自审清单
- [x] 纯文档提交，零产品代码、零测试代码；
- [x] 仅限 `packages/studio_document/` 纯 Dart Web-safe 独立子库，零 `dart:io`/`dart:ffi`/`package:flutter/`；
- [x] 严格对齐 `8a4ee61f` 实码 `CaptionCue.manualFields` 四字段集合；
- [x] 恒守 `asrNeverOverwritesManual == true`、`neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`verifiedOnLinuxOnly == true`；
- [x] 零触碰 `CaptionStore`、MP4/预览帧、UI、音频、跨端、`schemas/project.schema.json`、`user_version = 9`、`LICENSE.core` 与冻结测试；
- [x] 独立工作区、独立分支、`push=DISABLED`，未推送、未合入 `main`。

---

## 6. 修改记录
| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-18） | `docs/studio/plan/caption-batch13-asr-field-merge-plan-20261218.md` 全文 | 无 | 初版完成：定义字段级 ASR 重跑差分合并与手改保护计划器（`studio.captionAsrFieldMergePlan.v1`）方案对比、实码对齐、TDD 矩阵与自审清单（基线 `8a4ee61f`） | 初稿送四位队友首轮审核 |
| R2（2026-12-18） | `docs/studio/plan/caption-batch13-asr-field-merge-plan-20261218.md` §3.2 & §6 | 规划基线 `8a4ee61f`，未在注释中强调 `styleId`/`speakerId` 来源 | 四方互审 4/4 通过后基于最新主线 `249f53a1` 完成先红后绿 TDD 编码；按啾啾非阻断提示在源码注释与文档中明确 `styleId`/`speakerId` 为调用方传入的快照字段（不从当前持久化 `CaptionCue.fromProjectJson` 反序列化，不绕过 `CAPTION_RICH_EDIT_NOT_IMPLEMENTED`） | 采纳啾啾非阻断提示并完成 TDD 编码送审 |
