# 字幕导出 Batch 12 纯文档规划：非整数帧率（23.976 / 29.97 / 59.94 fps）边车时间码量化与漂移预算审计器（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、音频、跨端、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = `8e5910fe`（与我方待审 Batch 11 代码 `94221ef2` 零文件冲突）。
> **工作区 / 分支**：`/workspace/studio-caption-batch12-plan-20261218` · `caption/batch12-fps-quantization-audit-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本批仅在 `packages/studio_document/` 纯 Dart 层审计非整数帧率字幕轨导出为 SRT（1ms）、WebVTT（1ms）与 ASS（10ms 厘秒）边车时的微秒级时间码量化漂移与边界碰撞风险（零 `dart:io`/`dart:ffi`/`package:flutter/`），编码阶段仅在云端 Linux 本地纯 Dart 测试；**绝不把字幕或标记烧录进 MP4 或预览帧，绝不宣称任意 ASS 无损往返、六端真机验收或预览与导出整体一致**。

---

## 1. 背景与当前缺口（对照 `8e5910fe` 实码）

1. **已有能力**：
   - `caption_sidecar_roundtrip_audit.dart`（Batch 8）与 `caption_bilingual_sidecar_audit.dart`（Batch 9）会报告单次边车往返的最大起止漂移毫秒值；
   - `caption_overlap_conflict_audit.dart`（Batch 10，已合入 `908888cb`）提供入库前微秒级重叠字幕与 ASR 手改冲突审计；
   - `caption_style_subset_audit.dart`（Batch 11，代码 `94221ef2` 审阅中）提供跨格式样式子集与降级差异矩阵。
2. **当前缺口**：
   - 在 **23.976 fps (`24000/1001`)、29.97 fps (`30000/1001`)、59.94 fps (`60000/1001`)** 等非整数帧率工程中，帧边界落在非整数微秒点上，导出到 **ASS（10ms 厘秒精度）** 或 **SRT / WebVTT（1ms 毫秒精度）** 时可能出现：
     1. 极短字幕条经厘秒量化后起止时间塌缩为零时长（`quantizedEndUs <= quantizedStartUs`）；
     2. 原本在微秒时间线上紧邻无重叠的两条字幕，经 ASS 10ms 量化取整后反向出现跨界重叠（`prevQuantizedEndUs > nextQuantizedStartUs`）；
     3. 缺少统一的只读漂移预算门禁（`maxAllowedDriftUs`），在导出前明确列出逐条量化后的起止漂移、超预算条目与阻断原因。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增独立纯 Dart 子库 `packages/studio_document/lib/caption_fps_quantization_audit.dart`（+ `studio_document.dart` 1 行导出），纯只读计算任意有理数帧率（含 23.976 / 29.97 / 59.94 fps）下 SRT/WebVTT（1000us）与 ASS（10000us）的时间码量化漂移、塌缩与量化后重叠阻断，产出确定性 `CaptionFpsQuantizationAuditReport`（`studio.captionFpsQuantizationAudit.v1`） | 零 `dart:io`/`dart:ffi`/`package:flutter/`（全端 Web-safe）；零改动 `CaptionStore` 与既有导出器；与 Batch 11 及全部队友分支零文件冲突；便于工作台导出前审计条直接消费 | **采用** |
| 方案 B | 在导出器里静默修改字幕起止时间以「强行消除」厘秒重叠或塌缩 | 擅自改写用户手调时间码，违反不静默篡改与透明诚实口径红线 | 否决 |
| 方案 C | 把量化漂移检测塞进 `caption_sidecar_roundtrip_audit.dart` | 混杂完整文本往返导出与轻量帧率时间码量化预算审计职责，扩大回归面 | 否决 |

---

## 3. 详细设计与文件清单（编码阶段仅改 3 文件 + 留存本文档）

### 3.1 文件清单
1. **留存规划文档**：`docs/studio/plan/caption-batch12-fps-quantization-audit-plan-20261218.md`
2. **新增纯 Dart 子库**：`packages/studio_document/lib/caption_fps_quantization_audit.dart`（纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`）
3. **更新导出**：`packages/studio_document/lib/studio_document.dart`（新增 1 行 `export 'caption_fps_quantization_audit.dart';`）
4. **新增 TDD 单测**：`packages/studio_document/test/caption_fps_quantization_audit_20261218_test.dart`

### 3.2 核心类型与契约
- `CaptionRationalFrameRate`：`numerator`、`denominator`（均须 `> 0`，内置常用常量 `fps23976 = (24000, 1001)`、`fps2997 = (30000, 1001)`、`fps5994 = (60000, 1001)`、`fps24 = (24, 1)`、`fps30 = (30, 1)`、`isNonInteger`、`frameDurationUs`）。
- `CaptionTimingCueInput`：`cueId`、`startUs`、`endUs`（要求非空 `cueId`、`startUs >= 0`、`endUs > startUs`）。
- `CaptionQuantizedCueAudit`：`cueId`、`originalStartUs`、`originalEndUs`、`quantizedStartUs`、`quantizedEndUs`、`startDriftUs`、`endDriftUs`、`durationDriftUs`、`collapsed`、`exceededDriftBudget`。
- `CaptionFormatQuantizationAudit`（每个目标格式一条）：
  - `format`（`CaptionFormat.srt` / `vtt` / `ass`）、`quantumUs`（SRT/VTT = `1000`，ASS = `10000`）；
  - `ready`、`blockingIssues`（含 `CAPTION_QUANTIZATION_COLLAPSED_CUE:<id>`、`CAPTION_QUANTIZATION_INDUCED_OVERLAP:<prev>-><next>`、`CAPTION_QUANTIZATION_DRIFT_BUDGET_EXCEEDED:<id>`）；
  - `maxStartDriftUs`、`maxEndDriftUs`、`maxDurationDriftUs`、`collapsedCueIds`、`inducedOverlapPairs`、`budgetExceededCueIds`、`cueAudits`；
  - `zeroDriftExact`（仅当 `ready == true` 且所有起止漂移均为 `0` 时为 `true`）；
  - `toJson()`。
- `CaptionFpsQuantizationAuditReport`（`schema: 'studio.captionFpsQuantizationAudit.v1'`）：
  - `frameRate`、`isNonIntegerFrameRate`、`maxAllowedDriftUs`、`formats`（按 `CaptionFormat.index` 确定性排序）；
  - 固定诚实口径字段：`neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`verifiedOnLinuxOnly == true`；
  - 确定性 `toJson()`。
- Fail-closed 参数校验：非正分子/分母、空 `formats`、负 `maxAllowedDriftUs`、重复/空白 `cueId`、`startUs < 0` 或 `endUs <= startUs` 立即抛 `ArgumentError`。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | 29.97 fps (`30000/1001`) 与 23.976 fps (`24000/1001`) 正常字幕轨跨 SRT/VTT/ASS 审计 | 精确计算微秒级起止/时长量化漂移（SRT/VTT `<= 500us`，ASS `<= 5000us`）；当预算设为 `5000us` 时三格式均 `ready == true` 且 `zeroDriftExact == false`；当预算收紧至 `1000us` 时仅 ASS 触发 `CAPTION_QUANTIZATION_DRIFT_BUDGET_EXCEEDED` 而 SRT/VTT 保持 `ready == true`（格式隔离）；双次 `jsonEncode(report.toJson())` 字节一致 |
| T2 | 极短字幕塌缩与 ASS 厘秒量化诱发重叠 fail-closed 阻断 | 仅 4ms 长的字幕在 ASS 10ms 量化下塌缩触发 `CAPTION_QUANTIZATION_COLLAPSED_CUE`；原本在微秒时间线上紧邻无重叠的两条字幕经 ASS 厘秒取整后出现交叠触发 `CAPTION_QUANTIZATION_INDUCED_OVERLAP`，而 SRT/VTT 保持 `ready == true` |
| T3 | Fail-closed 参数校验矩阵与固定诚实口径 | 非正帧率分子/分母、空 `formats`、负 `maxAllowedDriftUs`、重复/空白 `cueId`、`endUs <= startUs` 均抛 `ArgumentError`；`neverBurnsInCaptions == true`、`arbitraryAssLosslessClaimed == false`、`verifiedOnLinuxOnly == true` 恒成立 |

---

## 5. 自审清单
- [x] 纯文档提交，零产品代码、零测试代码；
- [x] 仅限 `packages/studio_document/` 纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`；
- [x] 绝不烧录字幕进 MP4 或预览帧，绝不静默篡改用户时间码，绝不宣称任意 ASS 无损往返；
- [x] 零触碰 `CaptionStore`、`studio_editor_ui`、音频、跨端、`schemas/project.schema.json`、`user_version = 9`、`LICENSE.core` 与冻结测试；
- [x] 独立工作区、独立分支、`push=DISABLED`，未推送、未合入 `main`。

---

## 6. 修改记录
| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-18） | `docs/studio/plan/caption-batch12-fps-quantization-audit-plan-20261218.md` 全文 | 无 | 初版完成：定义非整数帧率（23.976/29.97/59.94 fps）跨格式时间码量化漂移、塌缩与量化诱发重叠 fail-closed 审计契约、TDD 矩阵与自审清单（基线 `8e5910fe`） | 初稿送四位队友首轮审核 |
| R2（2026-12-18） | `docs/studio/plan/caption-batch12-fps-quantization-audit-plan-20261218.md` §6 | 规划阶段基线 `8e5910fe`（无编码记录） | 四方互审 4/4 通过后基于最新主线 `8a4ee61f` 按先红后绿 TDD 完成 `caption_fps_quantization_audit.dart` + `studio_document.dart`（+1 导出）+ `caption_fps_quantization_audit_20261218_test.dart` 编码与云端 Linux 全量字幕回归 | 四方 4/4 审定后进入 TDD 编码与送审 |
